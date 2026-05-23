import 'package:flutter/material.dart';
import 'package:frontend/models/conversation_summary.dart';
import 'package:frontend/screens/chat_screen.dart';
import 'package:frontend/services/api_service.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  late Future<List<ConversationSummary>> _futureConversations;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  void _loadConversations() {
    setState(() {
      _futureConversations = ApiService.instance.fetchConversations();
    });
  }

  Future<void> _deleteConversation(ConversationSummary conversation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Percakapan'),
        content: Text('Apakah Anda yakin ingin menghapus seluruh riwayat pesan dengan ${conversation.otherUser.username}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ApiService.instance.deleteConversation(conversation.otherUser.id);
        _loadConversations();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Percakapan dihapus')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menghapus percakapan')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ConversationSummary>>(
      future: _futureConversations,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final conversations = snapshot.data ?? [];
        if (conversations.isEmpty) {
          return const Center(child: Text('No conversations yet. Start chatting!'));
        }

        return ListView.separated(
          itemCount: conversations.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final conversation = conversations[index];
            return ListTile(
              title: Text(conversation.otherUser.username),
              subtitle: Text(
                conversation.lastMessage?.messageType == 'voice' 
                    ? 'Voice Note' 
                    : conversation.lastMessage?.content ?? 'No messages yet.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: conversation.unreadCount > 0
                  ? CircleAvatar(radius: 12, backgroundColor: Colors.indigo, child: Text('${conversation.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 12)))
                  : null,
              onTap: () => Navigator.pushNamed(context, ChatScreen.routeName, arguments: conversation.otherUser).then((_) => _loadConversations()),
              onLongPress: () => _deleteConversation(conversation),
            );
          },
        );
      },
    );
  }
}
