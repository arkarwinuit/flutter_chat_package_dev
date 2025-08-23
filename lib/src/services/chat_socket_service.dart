import 'dart:async';
import 'dart:convert';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter/foundation.dart';

class ChatSocketService {
  static final ChatSocketService _instance = ChatSocketService._internal();
  factory ChatSocketService() => _instance;
  ChatProvider? _chatProvider;

  // Connection state
  WebSocketChannel? _channel;
  Timer? _pingTimer;
  Timer? _pongTimer;
  late final ConnectionStatusProvider _connectionStatusProvider;

  // Connection parameters
  String? _currentWsUrl;
  String? _currentUser;
  String? _currentApp;
  String? _currentDomain;
  DateTime? _lastPongTime;

  // StreamController to broadcast events
  late StreamController<Map<String, dynamic>> _eventController;
  StreamSubscription? _webSocketSubscription;

  void initialize(ChatProvider? chatProvider) {
    _chatProvider = chatProvider;
  }
  // Private constructor
  ChatSocketService._internal() {
    _connectionStatusProvider = ConnectionStatusProvider();
    _initEventController();
  }
  
  void _initEventController() {
    _eventController = StreamController<Map<String, dynamic>>.broadcast(
      onListen: () => debugPrint('Event stream has listeners'),
      onCancel: () => debugPrint('Event stream has no listeners'),
    );
  }
  
  Stream<Map<String, dynamic>> get events => _eventController.stream;
  
  // Getter for the connection status provider
  ConnectionStatusProvider get connectionStatusProvider => _connectionStatusProvider;

  void connect(String wsUrl, String user, String app, String domain) {
    // Clean up existing connection if any
    _cleanupConnection(keepEventController: true);
    
    _connectionStatusProvider.setConnecting();
    
    // Reinitialize event controller if it's closed
    if (_eventController.isClosed) {
      _initEventController();
    }

    try {
      // Store connection parameters
      _currentWsUrl = wsUrl;
      _currentUser = user;
      _currentApp = app;
      _currentDomain = domain;
      
      // Ensure the URL is properly formatted
      final uri = Uri.parse(wsUrl);
      final queryParams = {
        'user': user,
        'app': app,
        'domain': domain,
      };
      
      final wsUri = uri.replace(
        scheme: uri.scheme.isEmpty ? 'wss' : uri.scheme,
        queryParameters: queryParams,
      );
      
      debugPrint('Connecting to WebSocket: $wsUri');

      _channel = WebSocketChannel.connect(wsUri);
      
      sendMessage({"action": "ping"});
      connectionStatusProvider.setConnected();
      _lastPongTime = DateTime.now();
      
      // Cancel any existing subscription
      _webSocketSubscription?.cancel();
      
      _webSocketSubscription = _channel!.stream.listen(
        _handleIncomingMessage,
        onDone: () {
          debugPrint("WebSocket closed");
          _connectionStatusProvider.setDisconnected();
          _reconnect(wsUrl, user, app, domain);
        },
        onError: (error) {
          debugPrint("WebSocket error: $error");
          _connectionStatusProvider.setDisconnected();
          _reconnect(wsUrl, user, app, domain);
        },
        cancelOnError: true,
      );

      _startPing();
    } catch (e) {
      debugPrint('Error connecting to WebSocket: $e');
      _reconnect(wsUrl, user, app, domain);
    }
  }

  void _handleIncomingMessage(dynamic message) {
    try {
      final data = jsonDecode(message);      // Handle pong response
      if (data['action'] == 'pong') {
        _connectionStatusProvider.setConnected();
        _lastPongTime = DateTime.now();
        _pongTimer?.cancel(); // Cancel any pending pong timeout
        return; // Don't forward pong messages to listeners
      } else if (data.containsKey('conversation_id')) {
        final conversationId = data['conversation_id'].toString();
        
        // Only fetch new messages if this is the currently viewed conversation
        if (_chatProvider!.isViewingConversation(conversationId)) {
          _chatProvider!.fetchNewMessages(conversationId);
        }
        
        // Always update the last message in the chat list
        _chatProvider!.updateChatLastMessage(conversationId, data['content']);
      }
      if (data.containsKey('content')) {
        if (data.containsKey('username')) {
          LocalNotificationService.display(
            data['username'].toString(),
            data['content'].toString(),
            conversationId: data['conversation_id'].toString(),
          );
        } else if (data.containsKey('sender_id')) {
          LocalNotificationService.display(
            data['sender_id'].toString(),
            data['content'].toString(),
            conversationId: data['conversation_id'].toString(),
          );
        }
      }
      
      _eventController.add(data); // push event to listeners
    } catch (e) {
      debugPrint('Error processing WebSocket message: $e');
    }
  }

  void sendMessage(Map<String, dynamic> payload) {
    if (_channel != null) {
      try {
        _channel!.sink.add(jsonEncode(payload));
      } catch (e) {
        debugPrint('Error sending WebSocket message: $e');
      }
    }
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pongTimer?.cancel(); // Clear any existing pong timer
    _pingTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (_channel != null) {
        debugPrint('Sending ping...');
        sendMessage({"action": "ping"});
        _checkPongResponse();
      } else {
        timer.cancel(); // Stop the timer if channel is closed
      }
    });
    debugPrint('Ping timer started');
  }

  void _checkPongResponse() {
    // Set a timer to check if we got a pong response within the expected time
    _pongTimer?.cancel();
    _pongTimer = Timer(const Duration(seconds: 35), () {
      final now = DateTime.now();
      final lastPongTime = _lastPongTime ?? DateTime(0);
      final timeSinceLastPong = now.difference(lastPongTime);
      
      debugPrint('Checking pong response. Last pong: $timeSinceLastPong ago');
      
      if (timeSinceLastPong > const Duration(seconds: 35)) {
        debugPrint('No pong received within timeout, reconnecting...');
        if (_currentWsUrl != null && 
            _currentUser != null && 
            _currentApp != null && 
            _currentDomain != null) {
          _reconnect(_currentWsUrl!, _currentUser!, _currentApp!, _currentDomain!);
        }
      }
    });
  }

  Future<void> _reconnect(String wsUrl, String user, String app, String domain) async {
    _connectionStatusProvider.setReconnecting();
    try {
      _cleanupConnection();
      await Future.delayed(const Duration(seconds: 3));
      connect(wsUrl, user, app, domain);
    } finally {
      _connectionStatusProvider.setConnected();
    }
  }

  void _cleanupConnection({bool keepEventController = false}) {
    _pingTimer?.cancel();
    _pongTimer?.cancel();
    _pingTimer = null;
    _pongTimer = null;
    
    try {
      _webSocketSubscription?.cancel();
      _channel?.sink.close();
    } catch (e) {
      debugPrint('Error closing WebSocket connection: $e');
    }
    
    _webSocketSubscription = null;
    _channel = null;
    
    if (!keepEventController && !_eventController.isClosed) {
      _eventController.close();
    }
    
    _connectionStatusProvider.setDisconnected();
  }

  void disconnect() {
    try {
      _pingTimer?.cancel();
      _pingTimer = null;
      
      _pongTimer?.cancel();
      _pongTimer = null;
      
      _cleanupConnection();
      
      _lastPongTime = null;
      _currentWsUrl = null;
      _currentUser = null;
      _currentApp = null;
      _currentDomain = null;
      
      debugPrint('WebSocket disconnected and resources cleaned up.');
    } catch (e) {
      debugPrint('Error during WebSocket disconnect: $e');
    }
  }
  
  // Clean up all resources when the service is no longer needed
  void dispose() {
    _cleanupConnection(keepEventController: false);
    if (!_eventController.isClosed) {
      _eventController.close();
    }
  }
}
