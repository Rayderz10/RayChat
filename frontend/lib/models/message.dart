class Message {
  final String id;
  final String senderId;
  final String receiverId;
  final String messageType;
  final String content;
  final String? transcriptText;
  final DateTime createdAt;

  Message({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.messageType,
    required this.content,
    this.transcriptText,
    required this.createdAt,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'] as String,
      senderId: json['sender_id'] as String,
      receiverId: json['receiver_id'] as String,
      messageType: json['message_type'] as String,
      content: json['content'] as String,
      transcriptText: json['transcript_text'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
