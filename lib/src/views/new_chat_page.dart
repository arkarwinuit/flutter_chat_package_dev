import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:flutter_chat_package_dev/src/widgets/team_section.dart';
import 'package:provider/provider.dart';


class NewChatPage extends StatefulWidget {
  const NewChatPage({super.key});

  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<NewChatPage> {
  bool _isLoading = true;
  bool isGroupMode = false;
  final TextEditingController _groupNameController = TextEditingController();
  bool _groupNameError = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    
    try {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      await chatProvider.fetchContactsAndTeams();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load data: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _groupNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(
      builder: (context, chatProvider, _) {
        if (_isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final peopleList = chatProvider.userContacts;
        final teamsList = chatProvider.teamsWithMembers;
        return Scaffold(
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
                  onPressed: () => Navigator.pop(context),
                ),
                title: const Text(
                  'New Chat',
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                  textAlign: TextAlign.center,
                ),
                actions: isGroupMode
                    ? [
                        TextButton(
                          onPressed: () async {
                            if (_groupNameController.text.trim().isEmpty) {
                              setState(() {
                                _groupNameError = true;
                              });
                              return;
                            }
                        if (chatProvider.selectedParticipants.length > 1) {
                          final conversation = await chatProvider.createGroupConversation(
                            _groupNameController.text.trim(),
                            [],
                            context
                          );
                          if (context.mounted) {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChangeNotifierProvider.value(
                                  value: chatProvider,
                                  child: ConversationPage(
                                    conversation: conversation
                                  ),
                                ),
                              ),
                            );
                          }
                        } else if (chatProvider.selectedParticipants.length == 1) {
                          showDialog(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Direct Message'),
                              content: const Text('If you select only one participant it will open conversation as Direct Message'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(dialogContext).pop(),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    Navigator.of(dialogContext).pop();
                                    final conversation = await chatProvider.startOrOpenSingleConversation(
                                      chatProvider.selectedParticipants.first, 
                                      context
                                    );
                                    if (context.mounted) {
                                      Navigator.pushReplacement(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ChangeNotifierProvider.value(
                                            value: chatProvider,
                                            child: ConversationPage(
                                              conversation: conversation,
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                    //   }
                                    // });
                                  },
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please select at least one participant.')),
                          );
                        }
                      },
                      child: const Text(
                        'Create',
                        style: TextStyle(color: Colors.blue),
                      ),
                    )
                  ]
                : null,
            ),
          ),
        ),
            body: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isGroupMode)
                    GestureDetector(
                      onTap: () => setState(() => isGroupMode = true),
                      child: const Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            child: Icon(Icons.group),
                          ),
                          SizedBox(width: 10),
                          Text(
                            "New Group",
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                          )
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  // Teams section
                  if (teamsList.isNotEmpty)
                    TeamSection(teams: teamsList),
                  
                  const SizedBox(height: 16),
                  const Text("People", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  if (isGroupMode)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _groupNameController,
                          maxLength: 40,
                          decoration: InputDecoration(
                            labelText: 'Group Name',
                            errorText: _groupNameError ? 'Please add group name' : null,
                            border: const OutlineInputBorder(),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: _groupNameError ? Colors.red : Colors.blue),
                            ),
                          ),
                          onChanged: (value) {
                            setState(() {
                              _groupNameError = false;
                            });
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
              Expanded(
                child: ListView.builder(
                  itemCount: peopleList.length,
                  itemBuilder: (context, index) {
                    final person = peopleList[index];
                    final isSelected = chatProvider.selectedParticipants.contains(person['userid']);

                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text('${person['userName']} - ${person['userid']}'),
                      trailing: isGroupMode
                          ? Checkbox(
                              value: isSelected,
                              onChanged: (_) {
                                chatProvider.toggleParticipant(person['userid']);
                              },
                            )
                          : null,
                      onTap: () async {
                        if (isGroupMode) {
                          chatProvider.toggleParticipant(person['userid']);
                        } else {
                          final conversation = await chatProvider.startOrOpenSingleConversation(
                            person['userid'], 
                            context
                          );
                          if (context.mounted) {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChangeNotifierProvider.value(
                                  value: chatProvider,
                                  child: ConversationPage(
                                    conversation: conversation,
                                  ),
                                ),
                              ),
                            );
                          }
                        }
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
