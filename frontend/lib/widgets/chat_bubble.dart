import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:frontend/models/message.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

class ChatBubble extends StatefulWidget {
  final Message message;
  final bool isMine;

  const ChatBubble({super.key, required this.message, required this.isMine});

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _playVoiceNote() async {
    if (_isPlaying) {
      await _audioPlayer.stop();
      setState(() => _isPlaying = false);
      return;
    }

    try {
      final bytes = base64Decode(widget.message.content);
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/${widget.message.id}.m4a');
      await tempFile.writeAsBytes(bytes);

      await _audioPlayer.play(DeviceFileSource(tempFile.path));
      setState(() => _isPlaying = true);

      _audioPlayer.onPlayerComplete.listen((event) {
        if (mounted) setState(() => _isPlaying = false);
      });
    } catch (e) {
      debugPrint("Error playing audio: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    // Failsafe: Jika messageType bukan voice tapi isinya terlihat seperti Base64 yang sangat panjang
    final bool isVoiceNote = widget.message.messageType == 'voice' || 
                             (widget.message.content.length > 1000 && !widget.message.content.contains(' '));

    return Align(
      alignment: widget.isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        decoration: BoxDecoration(
          color: widget.isMine ? Colors.indigo : Colors.grey[300],
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: widget.isMine ? const Radius.circular(12) : Radius.zero,
            bottomRight: widget.isMine ? Radius.zero : const Radius.circular(12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isVoiceNote)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(_isPlaying ? Icons.stop : Icons.play_arrow),
                        color: widget.isMine ? Colors.white : Colors.black87,
                        onPressed: _playVoiceNote,
                      ),
                      Text(
                        "Voice Note",
                        style: TextStyle(color: widget.isMine ? Colors.white : Colors.black87),
                      ),
                    ],
                  ),
                  if (widget.message.transcriptText != null && widget.message.transcriptText!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: widget.isMine ? Colors.indigoAccent.withOpacity(0.5) : Colors.black12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          widget.message.transcriptText!,
                          style: TextStyle(
                            color: widget.isMine ? Colors.white : Colors.black87,
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ),
                ],
              )
            else
              Text(
                widget.message.content,
                style: TextStyle(
                  color: widget.isMine ? Colors.white : Colors.black87,
                  fontSize: 16,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              "${widget.message.createdAt.hour}:${widget.message.createdAt.minute.toString().padLeft(2, '0')}",
              style: TextStyle(
                color: widget.isMine ? Colors.white70 : Colors.black54,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
