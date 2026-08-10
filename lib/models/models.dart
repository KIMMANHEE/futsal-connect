/// 화면 전반에서 공용으로 쓰는 순수 Dart 모델/열거형 모음.

/// 주발.
enum Foot {
  right('오른발'),
  left('왼발'),
  both('양발');

  const Foot(this.label);
  final String label;
}

/// 포지션.
enum Position {
  defender('수비'),
  midfielder('미드필더'),
  forward('공격');

  const Position(this.label);
  final String label;
}

/// 채팅 말풍선(ChatBubble) 표시용 뷰 모델.
class ChatMessage {
  const ChatMessage({
    required this.senderName,
    required this.senderInitials,
    required this.text,
    required this.time,
    required this.isMine,
  });

  final String senderName;
  final String senderInitials;
  final String text;
  final String time;
  final bool isMine;
}
