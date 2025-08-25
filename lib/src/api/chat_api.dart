import 'package:flutter/foundation.dart';
import 'package:flutter_chat_package_dev/src/models/chat_request_model.dart';
import 'package:flutter_chat_package_dev/src/api/chat_api_client.dart';

class ChatApi {
  static Future<Map<String, dynamic>> createConversation(
    ChatRequestModel model,
  ) async {
    try {
      final response = await ChatApiClient.instance.chatRequest(
        "POST",
        "create",
        body: model.toJson(),
      );
      debugPrint('[ChatApi.createConversation] Response: $response');
      return response;
    } catch (e) {
      debugPrint('[ChatApi.createConversation] Error: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> addParticipant(
    ChatRequestModel model,
  ) async {
    try {
      final response = await ChatApiClient.instance.chatRequest(
        "POST",
        "add/participants",
        body: model.toJson(),
      );
      debugPrint('[ChatApi.addParticipant] Response: $response');
      return response;
    } catch (e) {
      debugPrint('[ChatApi.addParticipant] Error: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> sendMessage(
    ChatRequestModel model,
  ) async {
    try {
      final response = await ChatApiClient.instance.chatRequest(
        "POST",
        "messages",
        body: model.toJson(),
      );
      debugPrint('[ChatApi.sendMessage] Response: $response');
      return response;
    } catch (e) {
      debugPrint('[ChatApi.sendMessage] Error: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getChatList(
    ChatRequestModel model,
  ) async {
    try {
      final response = await ChatApiClient.instance.chatRequest(
        "POST",
        "list?curPage=1&pageSize=100",
        body: model.toJson(),
      );
      debugPrint('[ChatApi.getChatList] Response: $response');
      return response;
    } catch (e) {
      debugPrint('[ChatApi.getChatList] Error: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getMessagebyChatId(
    String conversationId,
    int page,
    int limit,
  ) async {
    try {
      final response = await ChatApiClient.instance.chatRequest(
        "POST",
        "listbyID?curPage=$page&pageSize=$limit",
        body: {"conversation_id": conversationId},
      );
      debugPrint('[ChatApi.getMessagebyChatId] Response: $response');
      return response;
    } catch (e) {
      debugPrint('[ChatApi.getMessagebyChatId] Error: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> readMessagebyUser(
    ChatRequestModel model,
  ) async {
    try {
      final response = await ChatApiClient.instance.chatRequest(
        "POST",
        "read-message",
        body: model.toJson(),
      );
      debugPrint('[ChatApi.readMessagebyUser] Response: $response');
      return response;
    } catch (e) {
      debugPrint('[ChatApi.readMessagebyUser] Error: $e');
      rethrow;
    }
  }
}
