import 'package:flutter/material.dart';
import 'package:frontend/screens/chats_screen.dart';
import 'package:frontend/screens/contacts_screen.dart';
import 'package:frontend/screens/settings_screen.dart';
import 'package:frontend/screens/incoming_call_screen.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/services/notification_service.dart';
import 'package:frontend/services/call_service.dart';
import 'package:frontend/models/user.dart';
import 'dart:async';

class HomeScreen extends StatefulWidget {
  static const routeName = '/home';
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  Timer? _notificationTimer;
  final Set<String> _notifiedMessageIds = {};

  @override
  void initState() {
    super.initState();
    _startNotificationPolling();
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    super.dispose();
  }

  void _startNotificationPolling() {
    _notificationTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      try {
        final recentMessages = await ApiService.instance.fetchRecentMessages();
        for (var msg in recentMessages) {
          if (!_notifiedMessageIds.contains(msg.id)) {
            _notifiedMessageIds.add(msg.id);

            if (msg.messageType == 'call_request') {
              final caller = await ApiService.instance.fetchUserById(msg.senderId);
              if (mounted) {
                Navigator.pushNamed(
                  context,
                  IncomingCallScreen.routeName,
                  arguments: {'caller': caller, 'isVideo': msg.content == 'video'},
                );
              }
            } else if (msg.messageType == 'call_accepted') {
              // Jika pemanggil mendeteksi sinyal ini, berarti penerima sudah menekan "Terima"
              final otherUser = await ApiService.instance.fetchUserById(msg.senderId);
              if (mounted && ApiService.instance.currentUser != null) {
                // Tutup dialog/layar "Memanggil" jika ada
                if (Navigator.canPop(context)) Navigator.pop(context);
                
                CallService.instance.joinRoom(
                  otherUser: otherUser,
                  currentUser: ApiService.instance.currentUser!,
                  isVideo: true, // Default video atau sesuaikan
                );
              }
            } else {
              // Notifikasi pesan teks/suara biasa
              NotificationService.instance.showNotification(
                id: msg.id.hashCode,
                title: "Pesan Baru",
                body: msg.messageType == 'text' ? msg.content : "Mengirim Voice Note",
              );
            }
          }
        }
      } catch (e) {
        debugPrint("Polling error: $e");
      }
    });
  }

  static const List<Widget> _pages = <Widget>[
    ChatsScreen(),
    ContactsScreen(),
    SettingsScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('RayChat')),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'Chats'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Contacts'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
