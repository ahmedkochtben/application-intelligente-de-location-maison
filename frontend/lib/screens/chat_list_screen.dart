import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import 'chat_room_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => Provider.of<ChatProvider>(context, listen: false)
        .fetchConversations(
            Provider.of<AuthProvider>(context, listen: false).token!));
  }

  @override
  Widget build(BuildContext context) {
    final chat = Provider.of<ChatProvider>(context);
    final auth = Provider.of<AuthProvider>(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Discussions')),
      body: chat.conversations.isEmpty
          ? const Center(child: Text('No conversations yet.'))
          : ListView.builder(
              itemCount: chat.conversations.length,
              itemBuilder: (ctx, i) {
                final user = chat.conversations[i];

                // defensive: skip conversation entries that reference the current user
                final auth = Provider.of<AuthProvider>(context, listen: false);
                if (user['_id'] == auth.user?.id)
                  return const SizedBox.shrink();

                final unreadCount = user['unreadCount'] ?? 0;
                return ListTile(
                  leading: Stack(
                    children: [
                      CircleAvatar(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primary
                            .withOpacity(0.1),
                        child: Text(user['firstname'][0].toUpperCase()),
                      ),
                      if (unreadCount > 0)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                                color: Colors.red, shape: BoxShape.circle),
                            constraints: const BoxConstraints(
                                minWidth: 16, minHeight: 16),
                            child: Text(
                              '$unreadCount',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                  title: Text(
                    '${user['firstname']} ${user['lastname']}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  subtitle: Text(
                    user['lastMessage'] ?? user['role'] ?? 'User',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF94A3B8)),
                  ),
                  trailing: user['timestamp'] != null
                      ? Text(_formatDate(user['timestamp']),
                          style:
                              const TextStyle(fontSize: 12, color: Colors.grey))
                      : null,
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (ctx) => ChatRoomScreen(
                        receiverId: user['_id'],
                        receiverName:
                            '${user['firstname']} ${user['lastname']}',
                      ),
                    ));
                  },
                );
              },
            ),
    );
  }

  String _formatDate(String isoString) {
    final date = DateTime.parse(isoString);
    return '${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
