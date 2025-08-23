import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:provider/provider.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';

enum EntryPage { chatList, conversation, newChat }
/// ChatEntry widget initializes ChatApiClient and provides the chat UI.
class ChatEntry extends StatefulWidget {
  final String baseUrl;
  final String socketUrl;
  final String accessToken;
  final String user;
  final String appId;
  final String subAppId;
  final Future<String> Function() onTokenRefresh;
  final EntryPage initialPage;
  final ConversationModel? conversation;

  const ChatEntry({
    super.key,
    required this.baseUrl,
    required this.socketUrl,
    required this.accessToken,
    required this.user,
    required this.appId,
    required this.subAppId,
    required this.onTokenRefresh,
    this.initialPage = EntryPage.chatList,
    this.conversation,
  });

  @override
  State<ChatEntry> createState() => _ChatEntryState();
}

class _ChatEntryState extends State<ChatEntry> {
  late final ChatSocketService _socketService;
  EntryPage initialPage = EntryPage.chatList;
  ConversationModel conversation = ConversationModel(chatName: '', conversationId: '');
  bool _isConnecting = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  @override
  void initState() {
    super.initState();
    
    // Initialize the API client with the provided credentials/config
    ChatApiClient.init(
      baseUrl: widget.baseUrl,
      accessToken: widget.accessToken,
      appId: widget.appId,
      subAppId: widget.subAppId,
    );
    initialPage = widget.initialPage;
    conversation = widget.conversation!;
    
    // Initialize WebSocket service
    _socketService = ChatSocketService();
    
    // Initial attempt only if internet is available
    _connectIfOnline();
    
    // Listen for connectivity changes to connect when internet returns
    _connectivitySub = Connectivity().onConnectivityChanged.listen((result) async {
      final hasInternet = await InternetConnectionChecker.instance.hasConnection;
      if (hasInternet) {
        _connectIfOnline();
      }
    });
  }
  
  Future<void> _connectIfOnline() async {
    if (_isConnecting) return;
    final hasInternet = await InternetConnectionChecker.instance.hasConnection;
    if (!hasInternet) {
      debugPrint('[ChatEntry] Offline: skip WebSocket connect');
      return;
    }
    await _connectWebSocket();
  }
  
  Future<void> _connectWebSocket() async {
    if (_isConnecting) return;
    _isConnecting = true;
    try {
      debugPrint('Connecting to chat WebSocket...');
      _socketService.connect(
        widget.socketUrl,
        widget.user,
        widget.appId,
        widget.subAppId,
      );
      
      // Listen for connection events
      _socketService.events.listen((event) {
        debugPrint('Chat WebSocket event: $event');
      }, onError: (error) {
        debugPrint('Chat WebSocket error: $error');
      });
    } catch (e) {
      debugPrint('Failed to connect to chat WebSocket: $e');
    } finally {
      _isConnecting = false;
    }
  }

  @override
  void dispose() {
    // Clean up WebSocket connection when the widget is disposed
    _connectivitySub?.cancel();
    _connectivitySub = null;
    _socketService.disconnect();
    _socketService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Return the entry page wrapped with providers
    return MultiProvider(
      providers: [
        // ChangeNotifierProvider(create: (_) => ChatListProvider()),
        // ChangeNotifierProvider(create: (_) => ConversationProvider()),
        // ChangeNotifierProvider(create: (_) => NewChatProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        // Provide the ConnectionStatusProvider from the socket service
        ChangeNotifierProvider<ConnectionStatusProvider>.value(
          key: const ValueKey('connection_status_provider'),
          value: _socketService.connectionStatusProvider,
        ),
      ],
      // child: ChatNavigator(
      //     initialPage: initialPage.name, // or 'conversation' / 'newchat'
      //     conversation: null,  // pass conversation if initial page is conversation
      //   ),
      child: _buildInitialPage(),
    );
  }

  Widget _buildInitialPage() {
    switch (initialPage) {
      case EntryPage.conversation:
        if (conversation.conversationId.isNotEmpty) {
          return ConversationPage(conversation: conversation);
        }
        return const ChatListPage();
      case EntryPage.newChat:
        return const NewChatPage();
      case EntryPage.chatList:
        return const ChatListPage();
    }
  }
}
