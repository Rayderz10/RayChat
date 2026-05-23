import 'package:flutter/material.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/services/call_service.dart';

class IncomingCallScreen extends StatelessWidget {
  static const routeName = '/incoming-call';
  final User caller;
  final bool isVideo;

  const IncomingCallScreen({super.key, required this.caller, required this.isVideo});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo[900],
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Column(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white24,
                  child: Text(
                    caller.username.characters.take(1).toString().toUpperCase(),
                    style: const TextStyle(fontSize: 40, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  caller.username,
                  style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  isVideo ? "Panggilan Video Masuk..." : "Panggilan Suara Masuk...",
                  style: const TextStyle(fontSize: 16, color: Colors.white70),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FloatingActionButton(
                  onPressed: () => Navigator.pop(context),
                  backgroundColor: Colors.red,
                  heroTag: 'decline',
                  child: const Icon(Icons.call_end, color: Colors.white),
                ),
                FloatingActionButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    if (ApiService.instance.currentUser != null) {
                      // Kirim sinyal balik ke pemanggil
                      await ApiService.instance.sendAcceptSignal(caller.id);

                      CallService.instance.joinRoom(
                        otherUser: caller,
                        currentUser: ApiService.instance.currentUser!,
                        isVideo: isVideo,
                      );
                    }
                  },
                  backgroundColor: Colors.green,
                  heroTag: 'accept',
                  child: const Icon(Icons.call, color: Colors.white),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
