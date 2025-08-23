import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:flutter_chat_package_dev/src/widgets/connection_status_indicator.dart';
import 'package:provider/provider.dart';

class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key});
  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {

  final List<Color> _avatarColors = [
    const Color(0xFF29B6F6), // Light Blue
    const Color(0xFFAB47BC), // Purple
    const Color(0xFF66BB6A), // Green
    const Color(0xFFFF7043), // Orange
    const Color(0xFFEC407A), // Pink
    const Color(0xFFFFCA28), // Yellow
    const Color(0xFF8D6E63), // Brown
    const Color(0xFF5C6BC0), // Indigo
    const Color(0xFF26A69A), // Teal
    const Color(0xFFD4E157), // Lime
  ];
  // Timer? _timer;

  Color _getRandomColor(int index) {
    return _avatarColors[index % _avatarColors.length];
  }


  @override
  void initState() {
    super.initState();
    // Initialize chat provider
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    // Initialize and fetch chat list
    WidgetsBinding.instance.addPostFrameCallback((_) {
      chatProvider.initChatList().then((_) {
      chatProvider.fetchChatList();
    });
    });
  }

  @override
  Widget build(BuildContext context) {
    final chatProvider = Provider.of<ChatProvider>(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        // Handle back navigation
        // debugPrint('Back navigation invoked');
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child:Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.07),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Color.fromARGB(255, 29, 87, 126)),
              onPressed: () { 
                Navigator.pop(context, false);
              },
            ),
            title: const Text(
              'Chats',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
              textAlign: TextAlign.center,
            ),
            actions: [
              // Add connection status indicator to the app bar
              const Padding(
                padding: EdgeInsets.only(right: 8.0),
                child: ConnectionStatusIndicator(),
              ),
            ],
          ),
        ),
      ),
      body: chatProvider.isChatListLoading
          ? const Center(child: CircularProgressIndicator())
          : chatProvider.chats.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      'There are no conversations yet.\nPlease create a new conversation by clicking the + button.',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: chatProvider.chats.length,
                  itemBuilder: (context, index) {
                final chat = chatProvider.chats[index];
                return ListTile(
                  leading: Stack(
                    children: [
                      CircleAvatar(
                        backgroundColor: _getRandomColor(index),
                        child: Text(
                          chat.name.isNotEmpty ? chat.name[0].toUpperCase() : '',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          chat.name.startsWith('DM')
                              ? (chat.senderName.isNotEmpty ? chat.senderName : 'Unknown')
                              : "${chat.name} (${chat.senderName.isNotEmpty ? chat.senderName : 'Unknown'})",
                          style: TextStyle(
                            fontWeight: chat.unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                            fontSize: 16,
                            color: chat.unreadCount > 0 ? Colors.black : null,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (chat.unreadCount > 0)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Theme.of(context).primaryColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            chat.unreadCount > 99 ? '99+' : chat.unreadCount.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    chat.lastMessage,
                    style: TextStyle(
                      fontWeight: chat.unreadCount > 0 ? FontWeight.w500 : FontWeight.normal,
                      fontSize: 14,
                      color: chat.unreadCount > 0 ? Colors.black87 : Colors.grey,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () {
                    // Get the chat list provider before navigation
                    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                            
                            ChangeNotifierProvider.value(
                              value: chatProvider,
                              child: ConversationPage(
                                conversation: ConversationModel(
                                  chatName: chat.name.startsWith('DM')
                                    ? (chat.senderName.isNotEmpty ? chat.senderName : 'Unknown')
                                    : "${chat.name} (${chat.senderName.isNotEmpty ? chat.senderName : 'Unknown'})",
                                  conversationId: chat.conversationId
                                ),
                              ),
                            )
                          ),
                        );
                      }
                    });
                  },
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => 
                ChangeNotifierProvider.value(
                  value: chatProvider,
                  child: const NewChatPage(),
                ),
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
    ));
  }

  // Handle back button press
  Future<bool> _onWillPop() async {
    // Clean up resources before navigating back
    if (mounted) {
      final provider = Provider.of<ChatProvider>(context, listen: false);
      provider.dispose();
    }
    return true; // Allow back navigation
  }
}