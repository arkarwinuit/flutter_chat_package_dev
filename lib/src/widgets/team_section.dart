import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';

class TeamSection extends StatelessWidget {
  final List<dynamic> teams;

  const TeamSection({super.key, required this.teams});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Teams',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(
          height: 100, // Reduced height for smaller cards
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            itemCount: teams.length,
            itemBuilder: (context, index) {
              final team = teams[index];
              final members = (team['members'] as List).length;
              final color = _getTeamColor(index); // Get a color based on index

              return Container(
                width: 120, // More compact width
                margin: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
                child: Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  color: color,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12.0),
                    onTap: () async {
                      final chatProvider = Provider.of<ChatProvider>(
                        context,
                        listen: false,
                      );

                      // Get list of participant IDs from team members
                      final participantIds = (team['members'] as List<dynamic>)
                          .map((member) => member['userid'].toString())
                          .toList();

                      try {
                        final conversation = await chatProvider.createGroupConversation(
                          team['teamName'] as String,
                          participantIds,
                          context
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Created group: ${team['teamName']}'),
                              backgroundColor: Colors.green,
                            ),
                          );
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
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to create group: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 5.0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.group,
                              color: Colors.white,
                              size: 28,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              team['teamName'] ?? 'No Name',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: 100, // Adjust this value as needed
                              child: Text(
                                '$members ${members == 1 ? 'member' : 'members'}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            )
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // Generate a color based on index
  Color _getTeamColor(int index) {
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
    ];
    return colors[index % colors.length];
  }
}