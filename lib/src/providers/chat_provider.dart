import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:flutter_chat_package_dev/src/api/chat_api.dart';
import 'package:flutter_chat_package_dev/src/models/chat_request_model.dart';
import 'package:flutter_chat_package_dev/src/utils/random_number.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:shared_preferences/shared_preferences.dart';
class ChatProvider with ChangeNotifier {

  // General
  StreamSubscription<Map<String, dynamic>>? _eventSubscription;
  // For Chat List Page
  List<Chat> get chats => List.unmodifiable(_chats);
  bool _isChatListLoading = false;
  bool get isChatListLoading => _isChatListLoading;
  // For Conversation Page
  String? _currentConversationId; // check user is viewing which conversation that can control for unread count in list if user view this conservation no need to add unread count.

  /// Returns whether the specified conversation ID matches the currently viewed conversation
  bool isViewingConversation(String conversationId) => _currentConversationId == conversationId;

  // For Create Chat Page

  List<Chat> _chats = [];
  bool _isDisposed = false;
  bool _isLoading = false;


  // ================== 🌕 SECTION: Chat General ==================
  /*  
    Chat General Methods
  */
  // ===========================================================


  @override
  void dispose() {
    if (_isDisposed) return;
    debugPrint('[ChatProvider] Disposing chat list provider');
    _isDisposed = true;
    _isChatListLoading = false;
    _eventSubscription?.cancel();
    _eventSubscription = null;
    cleanupWebService();
    super.dispose();
  }
  // ================== 🟤 SECTION: Chat List Methods ==================
  /*  
    Chat List Methods
  */
  // ===========================================================
  int currentChatListPage = 1;
  bool hasMoreChatList = true;

  Future<void> initChatList() async {
    if (_isChatListLoading) return;
    
    try {
      _isChatListLoading = true;
      // Schedule the state update for after the current build phase
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_isDisposed) {
          notifyListeners();
        }
      });
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('conversation_list');
      debugPrint('[ChatProvider.init] Cleared conversation_list from SharedPreferences');
      
      // Cancel any existing subscription
      await _eventSubscription?.cancel();

      final connectivityResults = await Connectivity().checkConnectivity();
      final hasInternet = await InternetConnectionChecker.instance.hasConnection;

      if (connectivityResults.isEmpty || connectivityResults.contains(ConnectivityResult.none) || !hasInternet) {
        _isChatListLoading = false;
        notifyListeners();
        return;
      } else {
        // Listen for WebSocket events
        _eventSubscription = ChatSocketService().events.listen(
          _handleIncomingEvent,
          onError: _handleWebSocketError,
          cancelOnError: true,
        );

        ChatSocketService().initialize(this);
      }
    } catch (e) {
      debugPrint('[ChatListProvider.init] Error initializing: $e');
      rethrow;
    }
  }

   /// Get chat by conversation ID if it exists
  Chat? getChatListById(String conversationId) {
    try {
      return _chats.firstWhere(
        (chat) => chat.conversationId == conversationId
      );
    } catch (e) {
      debugPrint('[ChatProvider.getChatById] Error: $e');
      return null;
    }
  }
  
  /// Updates the unread count for a specific conversation
  /// If count is null, it will be set to 0
  Future<void> updateUnreadCount(String conversationId, [int? count]) async {
    try {
      final index = _chats.indexWhere((chat) => chat.conversationId == conversationId);
      if (index != -1) {
        final chat = _chats[index];
        final newCount = count ?? 0;
        
        if (chat.unreadCount != newCount) {
          // Update in memory
          _chats[index] = chat.copyWith(unreadCount: newCount);
          
          // Update in database
          await ChatDatabase().updateChat(
            conversationId,
            {'unreadCount': newCount},
          );
          
          notifyListeners();
          debugPrint('[ChatProvider] Updated unread count for $conversationId to $newCount');
        }
      }
    } catch (e) {
      debugPrint('[ChatProvider.updateUnreadCount] Error: $e');
      rethrow;
    }
  }
  
  Future<void> refreshChatsListSilently() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('user_id') ?? '';

    try {
      var response = await ChatApi.getChatList(
        ChatRequestModel(
          userId: userId,
          appId: ChatApiClient.appId,
          subAppId: ChatApiClient.subAppId,
        ),
      );

      if (response['status'] != 200) return;
      if (response['data'] == null || response['data'].isEmpty) return;

      final rawList = response['data']['data_list'] as List<dynamic>;

      // Convert to Chat objects
      final newChats = await Future.wait(
        rawList.map((chat) => Chat.fromMapAsync(chat as Map<String, dynamic>)),
      );

      // Update only missing senderName
      for (var chat in newChats) {
        if (chat.senderName.isEmpty || chat.senderName == "Unknown") {
          final getEmailResponse = await ChatApi.getMessagebyChatId(
            chat.conversationId,
            1,
            20,
          );
          if (getEmailResponse['status'] == 200) {
            final roles = getEmailResponse['data']['data_list']['role'] as List<dynamic>;
            final other = roles.firstWhere(
              (item) => item['sender_id'] != userId,
              orElse: () => null,
            );
            chat.senderName = other != null ? other['sender_id'] : 'Unknown';
          } else {
            chat.senderName = 'Unknown';
          }
        }
      }

      _chats = newChats;
      notifyListeners();
    } catch (e) {
      debugPrint('[ChatListProvider.refreshChatsSilently] Error: $e');
    }
  }

  /// Updates a specific chat by its conversationId with new data
  /// If the chat doesn't exist, creates a new one and adds it to the list
  /// Returns true if the chat was updated or created, false otherwise
  bool updateChatListByConversationId(String conversationId, Map<String, dynamic> updateData) {
    final index = _chats.indexWhere((chat) => chat.conversationId == conversationId);
    
    if (index != -1) {
      // Update existing chat
      final chat = _chats[index];
      final updatedChat = Chat(
        conversationId: conversationId,
        name: updateData['name'] ?? chat.name,
        senderName: updateData['senderName'] ?? chat.senderName,
        lastMessage: updateData['lastMessage'] ?? chat.lastMessage,
        senderImage: updateData['senderImage'] ?? chat.senderImage,
        senderId: updateData['senderId'] ?? chat.senderId,
        unreadCount: updateData['unreadCount'] ?? chat.unreadCount,
      );
      
      _chats[index] = updatedChat;
      notifyListeners();
      return true;
    } else if (updateData['lastMessage'] != null) {
      // Create a new chat if we have enough information
      final newChat = Chat(
        conversationId: conversationId,
        name: updateData['name'] ?? 'New Chat',
        senderName: updateData['senderName'] ?? 'Unknown',
        lastMessage: updateData['lastMessage'],
        senderImage: updateData['senderImage'] ?? '',
        senderId: updateData['senderId'] ?? '',
        unreadCount: updateData['unreadCount'] ?? 0,
      );
      
      _chats.insert(0, newChat); // Add new chat to the top of the list
      notifyListeners();
      return true;
    }
    
    return false;
  }

  Future<void> updateChatLastMessage(String conversationId, String lastMessage) async {
    final index = _chats.indexWhere((c) => c.conversationId == conversationId);
    if (index != -1) {
      _chats[index] = _chats[index].copyWith(
        lastMessage: lastMessage,
        // Update timestamp if needed
      );
      notifyListeners();
    }
  }

  Future<void> fetchChatList({
    int pageSize = 10,
    bool refresh = false,
  }) async {
    _isChatListLoading = true;
    debugPrint('[ChatListProvider.fetchChats] Loading started');
    notifyListeners();

    try {
      if (refresh || currentChatListPage == 1) {
        currentChatListPage = 1;
        hasMoreChatList = true;
        _chats.clear();
        notifyListeners();
      }

      // Step 1: Always load from local DB first
      final localChats = await ChatDatabase().getChatsFromDb();
      if (localChats.isNotEmpty) {
        _chats = _removeDuplicateConversation(localChats);

        notifyListeners();
      } else {
        _chats.clear();
        currentChatListPage = 1;
        hasMoreChatList = true;
        notifyListeners();
      }
      
      final connectivityResults = await Connectivity().checkConnectivity();
      final hasInternet = await InternetConnectionChecker.instance.hasConnection;
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id') ?? '';
      
      if (connectivityResults.isEmpty || connectivityResults.contains(ConnectivityResult.none) || !hasInternet) {
        _isChatListLoading = false;
        notifyListeners();
        return;
      } else if (
          hasInternet &&
          hasMoreChatList) {
        var response = await ChatApi.getChatList(ChatRequestModel(
          appId: ChatApiClient.appId,
          userId: userId,
          subAppId: ChatApiClient.subAppId
        ));
        debugPrint('[ChatListProvider.fetchChats] API response: $response');
        await Future.delayed(const Duration(seconds: 1));
        if (response['status'] == 200) {
          if (response['data'] != null && response['data'].length > 0) {
            // Save user_syskey if not already set
            if (response['data']['data_list'] != null && 
                response['data']['data_list'].isNotEmpty &&
                response['data']['data_list'][0]['user_id'] != null) {
              final userSyskey = response['data']['data_list'][0]['user_id'].toString();
              if (userSyskey.isNotEmpty) {
                await prefs.setString('user_syskey', userSyskey);
                debugPrint('[ChatListProvider] Saved user_syskey: $userSyskey');
              }
            }
            
            final rawChats = response['data']['data_list'] as List<dynamic>;
            // Run all Chat.fromMapAsync calls in parallel
            _chats = await Future.wait(
              rawChats.map((chat) => Chat.fromMapAsync(chat as Map<String, dynamic>)),
            );
            // After parsing
            for (var chat in chats) {
              if (chat.senderName.isEmpty || chat.senderName == "Unknown") {
                final getEmailResponse = await ChatApi.getMessagebyChatId(chat.conversationId, 1, 150); // Your async API
                debugPrint('[ChatListProvider.getMessagebyChatId] API response: $getEmailResponse');
                if (getEmailResponse['status'] == 200) {
                  final roles = getEmailResponse['data']['data_list']['role'] as List<dynamic>;

                  // Find first user_id not equal to current email
                  final other = roles.firstWhere(
                    (item) => item['sender_id'] != userId,
                    orElse: () => null,
                  );

                  chat.senderName = other != null ? other['sender_id'] : 'Unknown';
                } else {
                  chat.senderName = 'Unknown';
                }
              }
            }
            await ChatDatabase().saveChatsToDb(_chats); 
          } else {
            _chats = [];
          }
        } else {
          _chats = [];
        }
      }
    } catch (e, stack) {
      debugPrint('[ChatListProvider.fetchChats] Error: $e\nStack: $stack');
    } finally {
      _isChatListLoading = false;
      debugPrint('[ChatListProvider.fetchChats] Loading ended');
      notifyListeners();
    }
  }

    List<Chat> _removeDuplicateConversation(List<Chat> chats) {
      final Set<String?> seenConversation = {};
      final List<Chat> filtered = [];

      for (var chat in chats) {
        if (!seenConversation.contains(chat.conversationId)) {
          seenConversation.add(chat.conversationId);
          filtered.add(chat);
        }
      }

      return filtered;
    }


  // ================== 🟢 SECTION: Conversation Methods ==================
  /*  
    Conversation Methods
  */
  // ===========================================================
  final List<Message> _messages = [];
  final int _pageSize = 20;
  int localPage = 1;  // Track local pagination
  int serverPage = 1; // Track server pagination

  bool _hasMore = true;
  bool _isLoadingMore = false;
  bool _isSending = false;
  Message? _sendingMessage;
  List<Message> get messages => List<Message>.from(_messages);
  bool get hasMore => _hasMore;
  void hasMoreSet(bool value) {
    _hasMore = value;
    notifyListeners();
  }
  bool get isSending => _isSending;
  bool get isLoadingMore => _isLoadingMore;
  Message? get sendingMessage => _sendingMessage;
  
  bool get mounted => !_isDisposed;

  String? get currentConversationId => _currentConversationId;
  
  void setCurrentConversation(String? conversationId) async {
    _currentConversationId = conversationId;
    // Reset unread count when user views the conversation
    if (conversationId != null) {
      final index = _chats.indexWhere((c) => c.conversationId == conversationId);
      if (index != -1 && _chats[index].unreadCount > 0) {
        _chats[index] = _chats[index].copyWith(unreadCount: 0);
        notifyListeners();
      }
    }
  }

  /// Initialize the provider with a new conversation
  /// Returns true if messages need to be loaded, false if already loading
  bool initializeConversation(ConversationModel conversation) {
    if (_isDisposed) return false;
    
    final String newConversationId = conversation.conversationId;
    
    // If already loading the same conversation, don't start another load
    if (_isLoading && _currentConversationId == newConversationId) {
      return false;
    }
    
    debugPrint('Initializing conversation: $newConversationId (previous: $_currentConversationId)');
    
    // Update current conversation first
    final wasLoading = _isLoading;
    _currentConversationId = newConversationId;
    
    // Clear existing messages and reset pagination
    _messages.clear();
    localPage = 1;
    serverPage = 1;
    _hasMore = true;
    _isSending = false;
    _sendingMessage = null;
    _isLoadingMore = false;
    _isLoading = true;
    
    // Only notify if we weren't already loading (to prevent UI flicker)
    if (!wasLoading) {
      notifyListeners();
    }
    
    return true;
  }
  
  /// Adds a new message to the conversation
  void addMessage(Message message) {
    if (_isDisposed) return;
    _messages.add(message);
    // Sort messages by timestamp in ascending order (oldest first)
    _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    notifyListeners();
  }
  
  /// Updates an existing message in the conversation
  void updateMessage(String messageId, Message updatedMessage) {
    if (_isDisposed) return;
    final index = _messages.indexWhere((m) => m.messageId == messageId);
    if (index != -1) {
      _messages[index] = updatedMessage;
      // Sort messages by timestamp in ascending order (oldest first)
      _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      notifyListeners();
    }
  }

  void clearMessages() {
    _messages.clear();
    notifyListeners();
  }

  Future<void> markMessagesAsRead(String conversationId, List<Message> messages) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id') ?? '';
      final appId = ChatApiClient.appId;
      final domainId = ChatApiClient.subAppId;
      
      // Filter out messages that are already read or sent by the current user
      final unreadMessages = messages.where(
        (msg) => msg.readAt == null && msg.sender != userId
      ).toList();

      if (unreadMessages.isNotEmpty) {
        // Update local messages to mark them as read first for better UX
        final now = DateTime.now();
        bool hasUnreadMessages = false;
        
        // Mark messages as read locally first
        for (var msg in unreadMessages) {
          final index = _messages.indexWhere((m) => m.messageId == msg.messageId);
          if (index != -1) {
            _messages[index] = _messages[index].copyWith(readAt: now);
            hasUnreadMessages = true;
          }
        }
        
        // Notify listeners about the read status update
        if (hasUnreadMessages) {
          notifyListeners();
        }
        
        // Call the API to mark each message as read individually
        for (var msg in unreadMessages) {
          try {
            await ChatApi.readMessagebyUser(ChatRequestModel(
              conversationId: conversationId,
              messageId: msg.messageId,
              userId: prefs.getString('user_syskey') ?? '',
              appId: appId,
              domainId: domainId,
            ));
          } catch (e) {
            debugPrint('Error marking message ${msg.messageId} as read: $e');
            // Continue with other messages even if one fails
          }
        }
        updateUnreadCount(conversationId, 0);
      }
    } catch (e) {
      debugPrint('Error marking messages as read: $e');
    }
  }

  Future<void> _processMessages(String conversationId, List<Message> newMessages, int totalCount) async {
    // Skip if disposed
    if (_isDisposed) {
      debugPrint('Skipping messages - provider disposed');
      return;
    }
    
    // If we've switched to a different conversation, only process if these are the first messages for it
    if (_currentConversationId != conversationId) {
      // If we already have messages for this conversation, don't process old messages
      if (_messages.isNotEmpty) {
        debugPrint('Skipping messages for previous conversation $conversationId');
        return;
      }
      // If these are the first messages for a new conversation, update the current conversation ID
      _currentConversationId = conversationId;
    }

    try {
      // Create a map of existing message IDs for quick lookup
      final existingMessageIds = <String, bool>{};
      for (final msg in _messages) {
        existingMessageIds[msg.messageId] = true;
      }
      
      // Filter out any messages that already exist in our list
      final uniqueNewMessages = newMessages.where((msg) => !existingMessageIds.containsKey(msg.messageId)).toList();
      
      if (uniqueNewMessages.isNotEmpty) {
        debugPrint('Adding ${uniqueNewMessages.length} new messages to conversation $conversationId');
        _messages.addAll(uniqueNewMessages);
        
        // Sort messages by timestamp to maintain correct order (newest first)
        _messages.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        
        _hasMore = _messages.length < totalCount;
        
        // Mark messages as read if there are any unread messages
        final prefs = await SharedPreferences.getInstance();
        final userId = prefs.getString('user_id') ?? '';
        
        // Check if there are any unread messages in this batch
        final hasUnread = uniqueNewMessages.any((msg) => msg.readAt == null && msg.sender != userId);
        
        if (hasUnread) {
          debugPrint('Marking ${uniqueNewMessages.length} messages as read');
          await markMessagesAsRead(conversationId, uniqueNewMessages);
        }
      } else {
        debugPrint('No new messages to add for conversation $conversationId');
      }
      
      // Update pagination
      _hasMore = _messages.length < totalCount;
      
    } finally {
      // Always reset loading state and notify listeners if we're still in the same conversation
      if (!_isDisposed && _currentConversationId == conversationId) {
        _isLoading = false;
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMessages(String conversationId, BuildContext context, {bool reset = false}) async {
    // Skip if disposed
    if (_isDisposed) return;
    
    // If we're already loading messages for a different conversation,
    // cancel the previous load by updating the current conversation ID
    if (_isLoading && _currentConversationId != conversationId) {
      debugPrint('Switching from conversation $_currentConversationId to $conversationId');
      _currentConversationId = conversationId;
      _messages.clear();
      notifyListeners();
    }
    
    // Initialize loading state
    _isLoading = true;
    _currentConversationId = conversationId;
    
    if (reset) {
      localPage = 1;
      serverPage = 1;
      _hasMore = true;
      _messages.clear();
      notifyListeners(); // Update UI to show loading state
    }

    if (!_hasMore || _isLoadingMore) return;

    if (localPage > 1 || serverPage > 1) {
      _isLoadingMore = true;
    }
      if (localPage == 1) {
        _isLoadingMore = false;
      // Load from local database first for instant UI response
      try {
        final localMessages = await ChatDatabase().getMessagesFromDbConversationId(conversationId);
        if (localMessages.isNotEmpty) {
          _messages.clear();
          _messages.addAll(localMessages);
          
          // If this is the first load and we're viewing this conversation, mark messages as read
          if (conversationId == _currentConversationId) {
            final connectivityResults = await Connectivity().checkConnectivity();
            final hasInternet = await InternetConnectionChecker.instance.hasConnection;
            if (connectivityResults.isNotEmpty && !(connectivityResults.contains(ConnectivityResult.none)) && hasInternet) {
              await updateUnreadCount(conversationId, 0);
            }
          }
          
          _hasMore = localMessages.length >= _pageSize; // Assume there might be more if we have a full page
          localPage++;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('Error loading messages from local DB: $e');
      }
    }
    
    // Only fetch from API if we have internet
    final connectivityResults = await Connectivity().checkConnectivity();
    final hasInternet = await InternetConnectionChecker.instance.hasConnection;
    if (connectivityResults.isNotEmpty && !(connectivityResults.contains(ConnectivityResult.none)) && hasInternet) {
      try {
        final response = await ChatApi.getMessagebyChatId(
          conversationId,
          serverPage,
          _pageSize,
        );

        if (response['status'] == 200) {
          final messages = (response['data']['data_list']['message'] as List<dynamic>)
              .map<Message>((chat) => Message.fromMap(chat as Map<String, dynamic>))
              .toList();

          // Use total count from API to determine if more messages exist
          final int totalCount = response['data']['count'] ?? 0;
          debugPrint('Fetched ${messages.length} messages for conversation $conversationId (server page $serverPage)');
          
          // Save messages to local database
          if (messages.isNotEmpty) {
            await ChatDatabase().saveMessagesToDb(messages, conversationId);
          }

          if (messages.length >= _pageSize) {
            serverPage++;
          } else {
            _hasMore = false;
          }
          
          await _processMessages(conversationId, messages, totalCount);
        }
      } catch (e) {
        debugPrint('Error loading messages from API: $e');
        // If we failed to load from API but have local messages, keep showing them
        if (_messages.isEmpty) {
          rethrow; // Only rethrow if we don't have any local messages to show
        }
      }
    } else if ( serverPage == 1 && _messages.isEmpty) {
      // If no internet and no local messages, show error
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No internet connection. Showing cached messages if available.')),
        );
      }
    }
    
    _isLoadingMore = false;
    if (mounted) {
      notifyListeners();
    }
  }

  Future<void> fetchNewMessages(String conversationId) async {
    try {
      final response = await ChatApi.getMessagebyChatId(conversationId, 1, _pageSize);
      
      if (response['status'] == 200 && response['data']?['data_list']?['message'] != null) {
        final messageList = response['data']['data_list']['message'] as List<dynamic>;
        
        // Convert and reverse the list to get chronological order (oldest first)
        final fetched = (messageList.reversed)
            .map<Message>((chat) => Message.fromMap(chat as Map<String, dynamic>))
            .toList();
            
        if (fetched.isEmpty) {
          return;
        }

        // Get set of existing message IDs
        final existingMessageIds = _messages.map((m) => m.messageId).toSet();
        
        // Add only new messages
        final newMessages = fetched.where((m) => !existingMessageIds.contains(m.messageId)).toList();
        
        if (newMessages.isNotEmpty) {
          _sendingMessage = null;
          _messages.insertAll(0, newMessages);
          // Save to local database
          await ChatDatabase().saveMessagesToDb(newMessages, conversationId);

          // Update chat's last message using existing method
          final lastMessage = newMessages.last.content;
          await ChatDatabase().updateChat(
            conversationId,
            {
              'content': lastMessage,
            },
          );
          // Also update in memory
          // No need to sort since we already have the correct order from the reversed list
          if (!_isDisposed) {
            notifyListeners();
          }
        } else {
        }
      }
    } catch (e) {
      debugPrint('Error in fetchNewMessages: $e');
    }
  }

  // ================== 🔵 SECTION: Create Chat Methods ==================
  /*  
    Create Chat Methods
  */
  // ===========================================================

  bool isGroupMode = false;

  // List of all user contacts for one-to-one chat (userid, profile)
  List<Map<String, dynamic>> userContacts = [];

  // List of teams with members: [{teamId, teamName, members: [{userid, profile, ...}]}]
  List<Map<String, dynamic>> teamsWithMembers = [];

  final List<String> selectedParticipants = [];

  /// Fetch user contacts and teams with members from DB
  Future<void> fetchContactsAndTeams() async {
    try {
      // Get current user ID from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final currentUserId = prefs.getString('userId');
      
      if (currentUserId == null) {
        debugPrint('Current user ID not found in SharedPreferences');
        return;
      }

      // Fetch users, teams, and team members using the database helper
      final users = await ChatDatabase.getContacts(currentUserId);
      debugPrint('Fetched ${users.length} contacts (excluding current user)');
      
      if (!listEquals(userContacts, users)) {
        userContacts = users;
        notifyListeners();
      }
      
      final teams = await ChatDatabase.getTeams();
      debugPrint('Fetched ${teams.length} teams');
      
      final members = await ChatDatabase.getTeamMembers(currentUserId);
      debugPrint('Fetched ${members.length} team members (excluding current user)');

      // Build team-member structure
      for (final team in teams) {
        final teamId = team['teamId'] as String;
        final teamName = team['teamName'] as String;

        final teamMembers = members
            .where((m) => m['teamId']?.toString() == teamId)
            .toList();

        teamsWithMembers.add({
          'teamName': teamName,
          'members': teamMembers,
        });
      }
    } catch (e) {
      debugPrint('Error fetching contacts and teams: $e');
    }
  }

  void toggleGroupMode() {
    isGroupMode = !isGroupMode;
    selectedParticipants.clear();
    notifyListeners();
  }

  void toggleParticipant(String email) {
    if (selectedParticipants.contains(email)) {
      selectedParticipants.remove(email);
    } else {
      selectedParticipants.add(email);
    }
    notifyListeners();
  }

  Future<ConversationModel> createGroupConversation(String name, List<String> participantIds, BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('user_id') ?? '';
    List<String> participants = [];
    if (participantIds.isEmpty) {
      participants = selectedParticipants;
    } else {
      participants = participantIds;
    }
    debugPrint('Creating group "$name" with: $participants');

    // 1. Create the group conversation
    final response = await createConversation(userId, name, "1", returnRaw: true);

    if (response['status'] == 200) {
      final conversationId = response['data']['conversation_id'];

      // 2. Add each participant (except creator)
      bool allSucceeded = true;
      for (final email in participants) {
        if (email != userId) {
          final addMemberResp = await addMember(conversationId, email);
          if (addMemberResp['status'] != 200) {
            allSucceeded = false;
            break;
          }
        }
      }

      if (allSucceeded) {
        // Create a new instance of ConversationModel
        final conversation = ConversationModel(
          chatName: name,
          conversationId: conversationId,
        );
        
        // Navigate to the conversation page with proper provider hierarchy
        if (!context.mounted) return ConversationModel(chatName: name, conversationId: conversationId);
        
        return conversation;

      } else {
        return ConversationModel(chatName: name, conversationId: '');
      }
    } else {
      debugPrint('Failed to create group conversation');
      return ConversationModel(chatName: name, conversationId: '');
    }
  }

  Future<ConversationModel> startOrOpenSingleConversation(String email, BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('user_id') ?? '';
    try {
      // 1. Check if conversation already exists APIs don't support chat list clicked user email so need to fetch by clicked user email
      final listResponse = await ChatApi.getChatList(ChatRequestModel(
        userId: email,
        appId: ChatApiClient.appId,
        subAppId: ChatApiClient.subAppId,
      )); // Implement this API
      if (listResponse['status'] == 200 && listResponse['data'].length > 0) {
        final receiverChatList = listResponse['data']['data_list'] as List;
        // Step 1: Extract syskey values to a Set for fast lookup
        final Set<String> syskeys = receiverChatList
            .map((map) => map['syskey'] as String)
            .toSet();
        final prefs = await SharedPreferences.getInstance();
        final List<String> storedList = prefs.getStringList('conversation_list') ?? [];
        // Convert stored list to a Set for faster matching
        final Set<String> storedSet = storedList.toSet();
        // Intersection: found in both
        final Set<String> matched = syskeys.intersection(storedSet);

        if (matched.isNotEmpty) {
          final conversationId = matched.first;
          return ConversationModel(
            chatName: email,
            conversationId: conversationId,
          );
        } else {
          // Create New One
          var resp = await createConversation(userId, email, "0");
          return ConversationModel(
            chatName: email,
            conversationId: resp['data']['conversation_id'],
          );
        }
      } else {
        // Create New One
        var resp = await createConversation(userId, email, "0");
        return ConversationModel(
          chatName: email,
          conversationId: resp['data']['conversation_id'],
        );
      }
    } catch (e, stack) {
      debugPrint('Failed to fetch chat list: $e');
      debugPrint(stack.toString());
      // Optionally show a dialog or snackbar
      return ConversationModel(
        chatName: email,
        conversationId: '',
      );
    }
  }
 
  Future<Map<String, dynamic>> createConversation(String userId, String email, String group, {bool returnRaw = false}) async {
    // Call your API here with `name` and `selectedParticipants`
    debugPrint('Creating group "$email" with: $userId');
    final response = await ChatApi.createConversation(ChatRequestModel(
        appId: ChatApiClient.appId,
        subAppId: ChatApiClient.subAppId,
        isGroup: group,
        userId: userId,
        name: group == "1" ? email : "DM${userId[0].toUpperCase()}${email[0].toUpperCase()}${generateRandomNumberString(4)}",
        type: 'normal',
        role: "member",
      ));
      if (returnRaw) {
        return response;
      }
      if (response['status'] == 200) {
        // Add participant
        final addMemberResponse = await addMember(response['data']['conversation_id'], email);
        if (addMemberResponse['status'] == 200) {
          return response;
        } else {
          return addMemberResponse;
        }
      } else {
        return response;
      }
  }

  Future<Map<String, dynamic>> addMember(String conversationId, String email) async {
    // Call your API here with `conversationId` and `email`
    debugPrint('Adding participant "$email" to conversation "$conversationId"');
    final response = await ChatApi.addParticipant(ChatRequestModel(
          appId: ChatApiClient.appId,
          subAppId: ChatApiClient.subAppId,
          conversationId: conversationId,
          userId: email,
        ));
    return response;
  }

  // ================== 🌍 SECTION: WebSocket Methods ==================
  /*  
    WebSocket Methods
  */
  // ===========================================================
  void cleanupWebService() {
    debugPrint('[ChatProvider] Cleaning up WebSocket connection');
    _eventSubscription?.cancel();
    _eventSubscription = null;
    ChatSocketService().disconnect();
    ChatSocketService().initialize(null); // Clear the reference
  }

  void _handleIncomingEvent(Map<String, dynamic> event) {
    debugPrint('[ChatProvider] Received WebSocket event: $event');
    
    final conversationId = event['conversation_id']?.toString();
    if (conversationId == null) return;
    final conversationExists = _chats.any((chat) => chat.conversationId == conversationId);
    if (conversationExists) {
      _updateChatListFromEvent(event);
    } else {
      _handleNewListMessage(event);
    }
    
    notifyListeners();
  }

  /// Handle WebSocket errors
  void _handleWebSocketError(dynamic error) {
    debugPrint('[ChatListProvider] WebSocket error: $error');
  }
  
  /// Handle a new message event from WebSocket
  void _handleNewListMessage(Map<String, dynamic> event) {
    try {
      final conversationId = event['conversation_id']?.toString();
      if (conversationId == null) return;
      
      // Check if this is a valid chat event
      if (event['content'] == null) return;
      
      final chat = Chat(
        conversationId: conversationId,
        name: event['name']?.toString() ?? 'New Chat',
        senderName: event['sender_name']?.toString() ?? event['sender_id'],
        lastMessage: event['content']?.toString() ?? '',
        senderImage: event['sender_image']?.toString() ?? '',
        senderId: event['sender_id']?.toString() ?? '',
        unreadCount: 1,
      );
      
      _chats.insert(0, chat);
      debugPrint('[ChatListProvider] Added new chat: ${chat.conversationId}');
    } catch (e) {
      debugPrint('[ChatListProvider._handleNewMessage] Error: $e');
    }
  }
  
  /// Update an existing chat from a WebSocket event
  void _updateChatListFromEvent(Map<String, dynamic> event) async {
    try {
      final conversationId = event['conversation_id']?.toString();
      if (conversationId == null) return;
      final index = _chats.indexWhere((chat) => chat.conversationId == conversationId);
      if (index == -1) return;

      final existingChat = _chats[index];
      final isViewingThisConversation = _currentConversationId == conversationId;
      final prefs = await SharedPreferences.getInstance();
      final currentUserId = prefs.getString('user_id') ?? '';
      final senderId = event['sender_id']?.toString() ?? existingChat.senderId;
      
      // Only increment unread count if:
      // 1. Not viewing this conversation AND
      // 2. The message is not from the current user
      final shouldIncrementUnread = !isViewingThisConversation && 
                                 senderId != currentUserId;
      
      final updatedChat = Chat(
        conversationId: conversationId,
        name: event['name']?.toString() ?? existingChat.name,
        senderName: event['sender_name']?.toString() ?? existingChat.senderName,
        lastMessage: event['content']?.toString() ?? existingChat.lastMessage,
        senderImage: event['sender_image']?.toString() ?? existingChat.senderImage,
        senderId: senderId,
        unreadCount: isViewingThisConversation 
            ? 0 
            : shouldIncrementUnread 
                ? existingChat.unreadCount + 1 
                : existingChat.unreadCount,
      );

      _chats.removeAt(index);
      _chats.insert(0, updatedChat);
      notifyListeners();
      
      debugPrint('[ChatListProvider] Updated chat: $conversationId');
    } catch (e) {
      debugPrint('[ChatListProvider._updateChatFromEvent] Error: $e');
    }
  }
}