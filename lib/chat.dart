part of 'ledger.dart';

class ChatMessage {
  final String id, senderId, text, createdAt;
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.createdAt,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'senderId': senderId,
    'text': text,
    'createdAt': createdAt,
  };
  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    senderId: json['senderId'] as String,
    text: json['text'] as String,
    createdAt: json['createdAt'] as String,
  );
}

extension GroupChat on BillGroup {
  void sendMessage({
    required String id,
    required String actor,
    required String text,
  }) {
    require(hasMember(actor), 'Bạn không thuộc nhóm này.');
    require(
      members.firstWhere((m) => m.id == actor).accountId != null,
      'Liên kết tài khoản để gửi tin nhắn.',
    );
    final body = text.trim();
    require(
      body.isNotEmpty && body.length <= 2000,
      'Tin nhắn cần từ 1 đến 2.000 ký tự.',
    );
    require(id.isNotEmpty, 'Thiếu mã tin nhắn.');
    final existing = messages.where((m) => m.id == id).firstOrNull;
    if (existing != null) {
      require(
        existing.senderId == actor && existing.text == body,
        'Mã tin nhắn đã được dùng cho nội dung khác.',
      );
      return;
    }
    messages.add(
      ChatMessage(
        id: id,
        senderId: actor,
        text: body,
        createdAt: DateTime.now().toIso8601String(),
      ),
    );
  }
}
