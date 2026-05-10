import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';

class ChatRoomScreen extends StatefulWidget {
  final String receiverId;
  final String receiverName;

  const ChatRoomScreen({
    super.key,
    required this.receiverId,
    required this.receiverName,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _initialScrollDone = false;
  bool _isNearBottom = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      final max = _scrollController.position.maxScrollExtent;
      final current = _scrollController.position.pixels;
      _isNearBottom = (max - current) <= 100.0;
    });
    Future.microtask(() => _setupChat());
  }

  Future<void> _setupChat() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final chat = Provider.of<ChatProvider>(context, listen: false);

    chat.setCurrentRoom(widget.receiverId);

    // IMPORTANT : on passe maintenant aussi le token
    chat.initSocket(auth.user!.id, auth.token!);

    chat.clearMessages();
    await chat.fetchHistory(widget.receiverId, auth.token!);

    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scrollToBottom(animate: false));

    await chat.markAsRead(widget.receiverId, auth.token!);
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position.maxScrollExtent;
    try {
      if (animate) {
        _scrollController.animateTo(
          pos,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(pos);
      }
    } catch (_) {}
    _initialScrollDone = true;
  }

  void _sendMessage() {
    if (_messageController.text.isEmpty) return;

    final auth = Provider.of<AuthProvider>(context, listen: false);

    if (widget.receiverId == auth.user!.id) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Impossible d\'envoyer un message à vous‑même'),
      ));
      return;
    }

    final chat = Provider.of<ChatProvider>(context, listen: false);
    chat.sendMessage(
      auth.user!.id,
      widget.receiverId,
      _messageController.text,
    );
    _messageController.clear();

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final chat = Provider.of<ChatProvider>(context);

    final roomMessages = chat.messages
        .where((m) =>
    (m['senderId'] == auth.user!.id &&
        m['receiverId'] == widget.receiverId) ||
        (m['senderId'] == widget.receiverId &&
            m['receiverId'] == auth.user!.id))
        .toList();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_initialScrollDone || _isNearBottom) _scrollToBottom();
      
      if (chat.lastErrorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(chat.lastErrorMessage!),
            backgroundColor: Colors.redAccent,
          ),
        );
        chat.clearError();
      }
    });

    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          Provider.of<ChatProvider>(context, listen: false)
              .setCurrentRoom(null);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(widget.receiverName)),
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              children: [
                Expanded(
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    interactive: true,
                    thickness: 8,
                    radius: const Radius.circular(12),
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: roomMessages.length,
                      itemBuilder: (ctx, i) {
                        final msg = roomMessages[i];
                        final isMe = msg['senderId'] == auth.user!.id;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Align(
                            alignment: isMe
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: isMe
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(20),
                                  topRight: const Radius.circular(20),
                                  bottomLeft: Radius.circular(isMe ? 20 : 4),
                                  bottomRight: Radius.circular(isMe ? 4 : 20),
                                ),
                              ),
                              child: Text(
                                msg['content'],
                                style: TextStyle(
                                  color: isMe
                                      ? Colors.white
                                      : const Color(0xFFE2E8F0),
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.background,
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withOpacity(0.05),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          style: const TextStyle(color: Colors.white),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            hintText: 'Type a message...',
                            hintStyle:
                            const TextStyle(color: Color(0xFF64748B)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            filled: true,
                            fillColor: BeachVibes.surface,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FloatingActionButton.small(
                        onPressed: _sendMessage,
                        elevation: 0,
                        child: const Icon(Icons.send),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}