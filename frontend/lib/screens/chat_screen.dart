import 'package:flutter/material.dart';
import 'package:frontend/models/message.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/widgets/chat_bubble.dart';
import 'package:record/record.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:path_provider/path_provider.dart';
import 'package:frontend/services/call_service.dart';

class ChatScreen extends StatefulWidget {
  static const routeName = '/chat';
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late User otherUser;
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _audioRecorder = AudioRecorder();
  Timer? _pollingTimer;
  List<Message> _messages = [];
  bool _isLoading = true;
  bool _isRecording = false;
  String? _error;

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _audioRecorder.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    try {
      final messages = await ApiService.instance.fetchMessages(otherUser.id);
      if (mounted && messages.length != _messages.length) {
        setState(() {
          _messages = messages;
          _error = null;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted && _isLoading) setState(() => _isLoading = false);
    }
  }

  void _startPolling() {
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _loadMessages();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final argument = ModalRoute.of(context)?.settings.arguments;
    if (argument is User) {
      otherUser = argument;
      _loadMessages();
      _startPolling();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final directory = await getTemporaryDirectory();
        final path = '${directory.path}/voice_note.m4a';
        await _audioRecorder.start(const RecordConfig(), path: path);
        setState(() => _isRecording = true);
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() => _isRecording = false);
      if (path != null) {
        final bytes = await File(path).readAsBytes();
        final base64Audio = base64Encode(bytes);
        _sendVoiceNote(base64Audio);
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> _sendVoiceNote(String base64Audio) async {
    try {
      final response = await ApiService.instance.sendVoiceNote(otherUser.id, base64Audio);
      setState(() => _messages.add(response));
      _scrollToBottom();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengirim VN: $e')));
    }
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    try {
      final sent = await ApiService.instance.sendMessage(otherUser.id, text);
      setState(() {
        _messages.add(sent);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(otherUser.username),
        actions: [
          IconButton(
            icon: const Icon(Icons.call),
            onPressed: () {
              if (ApiService.instance.currentUser != null) {
                CallService.instance.startCall(
                  otherUser: otherUser,
                  isVideo: false,
                  currentUser: ApiService.instance.currentUser!,
                );
                // Tampilkan loading/dialog menunggu
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) => AlertDialog(
                    title: const Text("Memanggil..."),
                    content: Text("Menunggu ${otherUser.username} menerima panggilan"),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal"))
                    ],
                  ),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.videocam),
            onPressed: () {
              if (ApiService.instance.currentUser != null) {
                CallService.instance.startCall(
                  otherUser: otherUser,
                  isVideo: true,
                  currentUser: ApiService.instance.currentUser!,
                );
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text('Error: $_error'))
                    : ListView.builder(
                        controller: _scrollController,
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final isMine = message.senderId != otherUser.id;
                          return ChatBubble(message: message, isMine: isMine);
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(_isRecording ? Icons.stop : Icons.mic),
                  color: _isRecording ? Colors.red : Colors.indigo,
                  onPressed: _isRecording ? _stopRecording : _startRecording,
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Tulis pesan...',
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.white),
                    onPressed: _sendMessage,
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
