import 'package:flutter/material.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/screens/chat_screen.dart';
import 'package:frontend/services/api_service.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  List<User> _friends = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFriends();
  }

  Future<void> _loadFriends() async {
    try {
      final friends = await ApiService.instance.fetchUsers();
      setState(() {
        _friends = friends;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _showSearchDialog() {
    showDialog(
      context: context,
      builder: (context) => const SearchUserDialog(),
    ).then((_) => _loadFriends());
  }

  Future<void> _removeFriend(User user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Teman'),
        content: Text('Apakah Anda yakin ingin menghapus ${user.username} dari kontak?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ApiService.instance.removeFriend(user.id);
        _loadFriends();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teman berhasil dihapus')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menghapus teman')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _friends.isEmpty
              ? const Center(child: Text('Belum ada teman. Klik tombol + untuk mencari.'))
              : ListView.separated(
                  itemCount: _friends.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final user = _friends[index];
                    return ListTile(
                      title: Text(user.username),
                      subtitle: Text(user.email),
                      leading: CircleAvatar(child: Text(user.username.characters.take(1).toString().toUpperCase())),
                      trailing: IconButton(
                        icon: const Icon(Icons.person_remove, color: Colors.redAccent),
                        onPressed: () => _removeFriend(user),
                      ),
                      onTap: () {
                        Navigator.pushNamed(context, ChatScreen.routeName, arguments: user);
                      },
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showSearchDialog,
        child: const Icon(Icons.person_add),
      ),
    );
  }
}

class SearchUserDialog extends StatefulWidget {
  const SearchUserDialog({super.key});

  @override
  State<SearchUserDialog> createState() => _SearchUserDialogState();
}

class _SearchUserDialogState extends State<SearchUserDialog> {
  final _searchController = TextEditingController();
  List<User> _results = [];
  bool _isSearching = false;

  Future<void> _search() async {
    final q = _searchController.text.trim();
    if (q.isEmpty) return;
    setState(() => _isSearching = true);
    try {
      final res = await ApiService.instance.searchUsers(q);
      setState(() {
        _results = res;
        _isSearching = false;
      });
    } catch (e) {
      setState(() => _isSearching = false);
    }
  }

  Future<void> _addFriend(User user) async {
    try {
      await ApiService.instance.addFriend(user.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${user.username} ditambahkan sebagai teman')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menambahkan teman')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cari Teman'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Masukkan email atau username',
                suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _search),
              ),
              onSubmitted: (_) => _search(),
            ),
            const SizedBox(height: 10),
            if (_isSearching) const CircularProgressIndicator(),
            if (!_isSearching && _results.isEmpty && _searchController.text.isNotEmpty) const Text('User tidak ditemukan'),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (context, index) {
                  final user = _results[index];
                  return ListTile(
                    title: Text(user.username),
                    subtitle: Text(user.email),
                    trailing: IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => _addFriend(user),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
