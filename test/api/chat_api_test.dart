import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

import 'chat_api_test.mocks.dart';
import 'package:flutter_chat_package_dev/src/api/chat_api.dart';
import 'package:flutter_chat_package_dev/src/api/chat_api_client.dart';
import 'package:flutter_chat_package_dev/src/models/chat_request_model.dart';

/// Generate a mock for ChatApiClient
@GenerateMocks([ChatApiClient])
void main() {
  late MockChatApiClient mockClient;
  late ChatRequestModel mockModel;

  setUp(() {
    mockClient = MockChatApiClient();
    ChatApiClient.instance = mockClient; // inject mock
    mockModel = ChatRequestModel(); // ⚠️ adjust to your model constructor
  });

  test('createConversation returns response', () async {
    when(mockClient.chatRequest(
      'POST',
      'create',
      body: mockModel.toJson(),
    )).thenAnswer((_) async => {'status': 'success'});

    final result = await ChatApi.createConversation(mockModel);

    expect(result, equals({'status': 'success'}));
    verify(mockClient.chatRequest('POST', 'create', body: mockModel.toJson()))
        .called(1);
  });

  test('addParticipant returns response', () async {
    when(mockClient.chatRequest(
      'POST',
      'add/participants',
      body: mockModel.toJson(),
    )).thenAnswer((_) async => {'added': true});

    final result = await ChatApi.addParticipant(mockModel);

    expect(result, equals({'added': true}));
  });

  test('sendMessage returns response', () async {
    when(mockClient.chatRequest(
      'POST',
      'messages',
      body: mockModel.toJson(),
    )).thenAnswer((_) async => {'messageId': '123'});

    final result = await ChatApi.sendMessage(mockModel);

    expect(result['messageId'], '123');
  });

  test('getChatList returns response', () async {
    when(mockClient.chatRequest(
      'POST',
      'list?curPage=1&pageSize=100',
      body: mockModel.toJson(),
    )).thenAnswer((_) async => {'chats': []});

    final result = await ChatApi.getChatList(mockModel);

    expect(result['chats'], isA<List>());
  });

  test('getMessagebyChatId returns response', () async {
    when(mockClient.chatRequest(
      'POST',
      'listbyID?curPage=1&pageSize=50',
      body: {'conversation_id': 'abc'},
    )).thenAnswer((_) async => {'messages': []});

    final result = await ChatApi.getMessagebyChatId('abc', 1, 50);

    expect(result['messages'], isA<List>());
  });

  test('readMessagebyUser returns response', () async {
    when(mockClient.chatRequest(
      'POST',
      'read-message',
      body: mockModel.toJson(),
    )).thenAnswer((_) async => {'read': true});

    final result = await ChatApi.readMessagebyUser(mockModel);

    expect(result['read'], isTrue);
  });
}
