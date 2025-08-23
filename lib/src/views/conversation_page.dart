import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_chat_package_dev/src/models/chat_request_model.dart';
import 'package:flutter_chat_package_dev/src/api/chat_api.dart';
import 'package:flutter_chat_package_dev/src/widgets/message_bubble.dart';

class ConversationPage extends StatefulWidget {
  final ConversationModel conversation;
  final bool initialLoad;
  
  const ConversationPage({
    super.key,
    required this.conversation,
    this.initialLoad = true,
  });

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  final TextEditingController _messageController = TextEditingController();
  late final ScrollController _scrollController;
  String _userId = '';
  bool _isLoading = false;
  bool _hasInitialLoad = false;
  DateTime? _lastLoadMoreTime;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    _loadUserId();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = Provider.of<ChatProvider>(context, listen: false);
      provider.initializeConversation(widget.conversation);
      if (!_hasInitialLoad) {
        try {
          provider.loadMessages(widget.conversation.conversationId, context);
          if (mounted) {
            setState(() {
              _hasInitialLoad = true;
            });
          }
        } catch (e) {
          if (mounted) {
            setState(() {
              _hasInitialLoad = true; // Still set to true to prevent retries
            });
          }
        }
      }
    });
    // _currentConversationId = widget.conversation.conversationId;
  }

  @override
  void didUpdateWidget(ConversationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversation.conversationId != widget.conversation.conversationId) {
      // _currentConversationId = widget.conversation.conversationId;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final provider = Provider.of<ChatProvider>(context, listen: false);
        provider.initializeConversation(widget.conversation);
        if (widget.initialLoad && !_hasInitialLoad) {
          try {
            provider.loadMessages(widget.conversation.conversationId, context);
            if (mounted) {
              setState(() {
                _hasInitialLoad = true;
              });
            }
          } catch (e) {
            if (mounted) {
              setState(() {
                _hasInitialLoad = true; // Still set to true to prevent retries
              });
            }
          }
        }
      });
    }
  }
  
  void _onScroll() {
    if (_isLoading || !_hasInitialLoad) return;
    
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);

    // Calculate the scroll threshold (20% of the viewport height)
    final threshold = position.viewportDimension * 0.2;

    // For reverse: true, the visual "top" corresponds to position.maxScrollExtent.
    // Trigger load more when close to the visual top or at the very edge.
    final nearTop = (position.maxScrollExtent - position.pixels) <= threshold ||
        position.atEdge && position.pixels >= position.maxScrollExtent;

    if (nearTop && chatProvider.hasMore && !chatProvider.isLoadingMore) {
      // Debounce to prevent rapid multiple calls
      final now = DateTime.now();
      if (_lastLoadMoreTime == null ||
          now.difference(_lastLoadMoreTime!) > const Duration(milliseconds: 500)) {
        _lastLoadMoreTime = now;
        _loadMoreMessages();
      }
    }
  }
  
  Future<void> _loadMoreMessages() async {
    if (_isLoading) return;
    
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    // Don't load more if already loading or no more messages
    if (chatProvider.isLoadingMore || !chatProvider.hasMore) {
      return;
    }
    
    // Get current scroll position before loading
    final previousScrollPosition = _scrollController.position.pixels;
    final previousMaxScroll = _scrollController.position.maxScrollExtent;
    
    // Check internet connectivity before attempting to load more
    final connectivityResult = await Connectivity().checkConnectivity();
    final hasInternet = await InternetConnectionChecker.instance.hasConnection;
    
    if ((connectivityResult.isEmpty || connectivityResult.contains(ConnectivityResult.none)) || !hasInternet) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No internet connection. Unable to load more messages.')),
        );
      }
      return;
    }
    
    try {
      setState(() {
      _isLoading = true;
      });
      
      // Store the current number of messages before loading more
      final messageCountBefore = chatProvider.messages.length;
      
      if (mounted) {
        await chatProvider.loadMessages(
          widget.conversation.conversationId, 
          context,
          reset: false,
        );
        
        // Calculate how many new messages were added
        final newMessageCount = chatProvider.messages.length - messageCountBefore;
        
        // Only adjust scroll position if we actually got new messages
        if (newMessageCount > 0) {
          // Wait for the next frame to ensure the new messages are rendered
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_scrollController.hasClients) return;
            
            // Calculate the new scroll position to maintain the user's current view
            final newMaxScroll = _scrollController.position.maxScrollExtent;
            final scrollDifference = newMaxScroll - previousMaxScroll;
            
            if (scrollDifference > 0) {
              // Jump to the new position to maintain the user's current view
              _scrollController.jumpTo(previousScrollPosition + scrollDifference);
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading more messages: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error loading more messages')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadUserId() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userId = prefs.getString('user_id') ?? '';
    });
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final messageText = _messageController.text.trim();
    final userId = _userId;
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    // Clear the input field
    _messageController.clear();
    
    try {
      // Send the message to the server
      final response = await ChatApi.sendMessage(ChatRequestModel(
        conversationId: widget.conversation.conversationId,
        content: messageText,
        senderId: userId,
        contentType: 'text',
      ));

      // Update the message status based on the response
      final success = response['status'] == 200;
      if (mounted) {
        // If successful, load the latest messages to ensure we have the server's version
        if (success) {
          chatProvider.fetchNewMessages(widget.conversation.conversationId);
          chatProvider.updateChatLastMessage(widget.conversation.conversationId, messageText);
        }
      }
    } catch (e) {
      debugPrint('Error sending message: $e');
    }
  }

  @override
  void dispose() {
    // Remove scroll listener and dispose controllers
    if (_hasInitialLoad) {
      _scrollController.removeListener(_onScroll);
    }
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildMessageInput(ChatProvider provider) {
    return Container(
      padding: const EdgeInsets.all(8.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            offset: const Offset(0, -1),
            blurRadius: 1,
            color: Colors.grey.shade300,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                hintText: 'Type a message...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 16.0),
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLines: null,
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          IconButton(
            icon: provider.isSending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            onPressed: provider.isSending ? null : _sendMessage,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(
      builder: (context, chatProvider, _) {
        return PopScope(
          canPop: true,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop) {
              // Clear messages when popped
              try {
                chatProvider.clearMessages();
                chatProvider.localPage = 1;
                chatProvider.serverPage = 1;
                chatProvider.hasMoreSet(true);
                chatProvider.messages.clear();
                chatProvider.setCurrentConversation(null);
              } catch (e) {
                debugPrint('Error cleaning up conversation: $e');
              }
              
              // Let the navigation complete before cleaning up
              await Future.delayed(Duration.zero);
            }
          },
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              centerTitle: false,
              titleSpacing: 0,
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: Color.fromARGB(255, 29, 87, 126),
                  size: 24,
                ),
                onPressed: () => Navigator.pop(context, false),
              ),
              title: Text(
                widget.conversation.chatName,
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            body: Stack(
              children: [
                // Main content area
                if (!_hasInitialLoad)
                  const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.0),
                    ),
                  )
                else if (chatProvider.messages.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'No messages in this conversation',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.grey[600],
                            ),
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.only(top: 32.0, bottom: 80.0, left: 8.0, right: 8.0),
                    itemCount: chatProvider.messages.length,
                    itemBuilder: (context, index) {
                      if (index >= chatProvider.messages.length) {
                        return const SizedBox.shrink();
                      }

                      final message = chatProvider.messages[index];
                      final isMe = message.sender == _userId;
                      return MessageBubble(
                        key: ValueKey('${message.messageId}-${message.timestamp.millisecondsSinceEpoch}'),
                        message: message,
                        isMe: isMe,
                        sender: message.sender,
                      );
                    },
                  ),
                
                // Loading more indicator at the top
                if (chatProvider.isLoadingMore)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(4.0),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12.0),
                            boxShadow: [
                              const BoxShadow(
                                color: Colors.black12,
                                blurRadius: 4.0,
                              ),
                            ],
                          ),
                          child: const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.0),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (chatProvider.sendingMessage != null)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 56.0, left: 16.0, right: 16.0),
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor,
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text('Sending...', style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: _buildMessageInput(chatProvider),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
