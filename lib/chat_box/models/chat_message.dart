import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageStatus { sending, sent, delivered, read }

class ChatMessage {
  final String id;
  final String text;
  final String senderId;
  final String senderName;
  final DateTime timestamp;
  final bool isMe;
  final MessageStatus status;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.senderId,
    required this.senderName,
    required this.timestamp,
    required this.isMe,
    this.status = MessageStatus.sent,
  });

  ChatMessage copyWith({
    String? id,
    String? text,
    String? senderId,
    String? senderName,
    DateTime? timestamp,
    bool? isMe,
    MessageStatus? status,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      timestamp: timestamp ?? this.timestamp,
      isMe: isMe ?? this.isMe,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'message': text,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': 'employee',
      'timestamp': Timestamp.fromDate(timestamp),
      'status': status.name,
    };
  }

  factory ChatMessage.fromMap(
    Map<String, dynamic> map,
    String documentId,
    String currentUserId,
  ) {
    final sender = map['senderId']?.toString() ?? '';
    final dynamic rawTs = map['timestamp'] ?? map['createdAt'];
    DateTime time = DateTime.now();
    if (rawTs is Timestamp) {
      time = rawTs.toDate();
    } else if (rawTs is DateTime) {
      time = rawTs;
    } else if (rawTs is int) {
      time = DateTime.fromMillisecondsSinceEpoch(rawTs);
    } else if (rawTs is String) {
      time = DateTime.tryParse(rawTs) ?? DateTime.now();
    }

    MessageStatus status = MessageStatus.sent;
    final statusStr = map['status']?.toString().toLowerCase();
    if (statusStr != null) {
      if (statusStr.contains('read')) {
        status = MessageStatus.read;
      } else if (statusStr.contains('delivered')) {
        status = MessageStatus.delivered;
      } else {
        status = MessageStatus.sent;
      }
    }

    final String textVal = (map['text'] ?? map['message'] ?? '').toString();
    final String senderNameVal =
        map['senderName']?.toString() ??
        (sender.toLowerCase() == 'admin' ? 'DotShot Admin' : 'Team Member');

    return ChatMessage(
      id: documentId,
      text: textVal,
      senderId: sender,
      senderName: senderNameVal,
      timestamp: time,
      isMe: sender == currentUserId,
      status: status,
    );
  }
}
