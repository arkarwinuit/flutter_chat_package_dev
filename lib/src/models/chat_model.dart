import 'package:flutter/foundation.dart';
import 'package:flutter_chat_package_dev/src/api/chat_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Chat {
  final String conversationId;
  String name;
  String senderName;
  final String lastMessage;
  final String senderImage;
  final String senderId;
  final String? userId;
  int unreadCount;
  final String? role;
  final DateTime? sendAt;
  final int? status;

  Chat({
    required this.conversationId,
    required this.name,
    required this.senderName,
    required this.lastMessage,
    required this.senderImage,
    required this.senderId,
    required this.unreadCount,
    this.userId,
    this.role,
    this.sendAt,
    this.status,
  });

  static Future<Chat> fromMapAsync(Map<String, dynamic> map) async {
    final syskey = map['syskey'] ?? '';
    int unreadCount = 0;

    if (syskey.isNotEmpty) {
      unreadCount = await _storeConversationIfNotExistsandCheckCount(syskey);
    }

    return Chat(
      conversationId: syskey,
      name: map['name'] ?? 'Unknown',
      senderName: map['sender_name'] ?? 'Unknown',
      lastMessage: map['content'] ?? '',
      senderImage: map['sender_image'] ?? '',
      senderId: map['sender_id'] ?? '',
      role: map['role'],
      userId: map['user_id'],
      status: map['status'],
      sendAt: map['send_at'] != null ? DateTime.parse(map['send_at']) : null,
      unreadCount: unreadCount,
    );
  }

  static Future<int> _storeConversationIfNotExistsandCheckCount(String syskey) async {
    final prefs = await SharedPreferences.getInstance();
    int unreadCount = 0;

    try {
      final response = await ChatApi.getMessagebyChatId(syskey, 1, 30);
      if (response['status'] == 200) {
        final syskeyList = prefs.getStringList('conversation_list') ?? [];
        final data = response['data']['data_list'];

        // ✅ Only add to storage if not already there AND not a group
        if (data['conversation']?['is_group'] == 0 && !syskeyList.contains(syskey)) {
          syskeyList.add(syskey);
          await prefs.setStringList('conversation_list', syskeyList);
        }

        // ✅ Always calculate unread count
        if (data['message'] != null) {
          unreadCount = data['message']
              .where((msg) => msg['read_at'] == null && msg['sender_id'] != prefs.getString('user_id'))
              .length;
        }
      }
    } catch (e) {
      debugPrint('Error checking conversation type: $e');
    }

    return unreadCount;
  }


  Chat copyWith({
    String? conversationId,
    String? name,
    String? senderName,
    String? lastMessage,
    String? profileUrl,
    String? senderId,
    int? unreadCount,
  }) {
    return Chat(
      conversationId: conversationId ?? this.conversationId,
      name: name ?? this.name,
      senderName: senderName ?? this.senderName,
      lastMessage: lastMessage ?? this.lastMessage,
      senderImage: senderImage,
      senderId: senderId ?? this.senderId,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}

enum MessageStatus { sending, sent, failed }

class Message {
  final String messageId;
  final String sender;
  final String content;
  final DateTime timestamp;
  final bool isSending;
  final MessageStatus status;
  final DateTime? readAt;
  final String? conversationId;
  final String? senderName;
  final String? senderImage;
  final String? contentType;
  final int? statusCode;

  Message({
    required this.messageId,
    required this.sender,
    required this.content,
    required this.timestamp,
    this.isSending = false,
    this.status = MessageStatus.sent,
    this.readAt,
    this.conversationId,
    this.senderName,
    this.senderImage,
    this.contentType,
    this.statusCode,
  });

  Message copyWith({
    String? messageId,
    String? sender,
    String? content,
    DateTime? timestamp,
    bool? isSending,
    MessageStatus? status,
    DateTime? readAt,
    String? conversationId,
    String? senderName,
    String? senderImage,
    String? contentType,
    int? statusCode,
  }) {
    return Message(
      messageId: messageId ?? this.messageId,
      sender: sender ?? this.sender,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      isSending: isSending ?? this.isSending,
      status: status ?? this.status,
      readAt: readAt ?? this.readAt,
      conversationId: conversationId ?? this.conversationId,
      senderName: senderName ?? this.senderName,
      senderImage: senderImage ?? this.senderImage,
      contentType: contentType ?? this.contentType,
      statusCode: statusCode ?? this.statusCode,
    );
  }

  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      messageId: map['syskey'] ?? '',
      sender: map['sender_id'] ??  '',
      content: map['content'] ?? '',
      timestamp: DateTime.tryParse(map['send_at'] ?? '') ?? DateTime.now(),
      isSending: false,
      readAt: map['read_at'] != null 
          ? DateTime.tryParse(map['read_at'])
          : null,
      conversationId: map['conversation_id'] ?? '',
      senderName: map['sender_name'] ?? '',
      senderImage: map['sender_image'] ?? '',
      contentType: map['content_type'] ?? '',
      statusCode: map['status'] ?? 0,
    );
  }

  factory Message.fromDbJson(Map<String, dynamic> json) {
    return Message(
        messageId: json['syskey'] ?? '',
        conversationId: json['conversationId'] ?? '',
        sender: json['senderId'] ?? '',
        content: json['content'] ?? '',
        contentType: json['content_type'] ?? '',
        timestamp:
            DateTime.parse(json['timestamp'] ?? DateTime.now().toString()),
        senderName: json["userName"] ?? "",
        senderImage: json["profile"] ?? "",
        status: MessageStatus.values.firstWhere(
          (e) => e.name == (json["status"] ?? 'sent'),
          orElse: () => MessageStatus.sent,
        ));
  }
}