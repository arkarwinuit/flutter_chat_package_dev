class ChatRequestModel {
  final String? appId;
  final String? subAppId;
  final String? name;
  final String? isGroup;
  final String? type;
  final String? userId;
  final String? role;
  final String? conversationId;
  final String? senderId;
  final String? content;
  final String? contentType;
  final String? messageId;
  final String? domainId;

  ChatRequestModel({
    this.appId,
    this.subAppId,
    this.name,
    this.isGroup,
    this.type,
    this.userId,
    this.role,
    this.conversationId,
    this.senderId,
    this.content,
    this.contentType,
    this.messageId,
    this.domainId,
  });

  Map<String, dynamic> toJson() {
    return {
      'appid': appId,
      'sub_appid': subAppId,
      'name': name,
      'is_group': isGroup,
      'type': type,
      'userid': userId,
      'role': role,
      'conversation_id': conversationId,
      'sender_id': senderId,
      'content': content,
      'content_type': contentType,
      'message_id': messageId,
      'domainid': domainId
    }..removeWhere((key, value) => value == null); // Clean nulls
  }

  factory ChatRequestModel.fromJson(Map<String, dynamic> json) {
    return ChatRequestModel(
      appId: json['appid'],
      subAppId: json['sub_appid'],
      name: json['name'],
      isGroup: json['is_group'],
      type: json['type'],
      userId: json['userid'],
      role: json['role'],
      conversationId: json['conversation_id'],
      senderId: json['sender_id'],
      content: json['content'],
      contentType: json['content_type'],
      messageId: json['message_id'],
      domainId: json['domainid'],
    );
  }
}
