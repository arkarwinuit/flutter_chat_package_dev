import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:flutter_chat_package_dev/src/providers/chat_provider.dart';
import 'package:flutter_chat_package_dev/src/models/chat_model.dart';

// Mock classes
class MockChatApi extends Mock {}
class MockChatDatabase extends Mock {}
class MockChatSocketService extends Mock {}

void main() {
  late ChatProvider chatProvider;
  
  // Sample test data with required fields
  final testChats = [
    Chat(
      conversationId: '1', 
      name: 'Chat A',
      senderName: 'User1',
      lastMessage: 'Hello',
      senderImage: 'image1.jpg',
      senderId: 'user1',
      unreadCount: 1,
    ),
    Chat(
      conversationId: '2', 
      name: 'Chat B',
      senderName: 'User2',
      lastMessage: 'Hi there',
      senderImage: 'image2.jpg',
      senderId: 'user2',
      unreadCount: 0,
    ),
  ];

  setUp(() {
    chatProvider = ChatProvider();
  });

  group('ChatProvider', () {
    test('isViewingConversation returns false by default', () {
      expect(chatProvider.isViewingConversation('123'), isFalse);
    });

    test('chats returns unmodifiable list', () {
      expect(() => chatProvider.chats.add(testChats[0]), throwsUnsupportedError);
    });

    test('getChatListById returns null for non-existent chat', () {
      final chat = chatProvider.getChatListById('non-existent');
      expect(chat, isNull);
    });

    test('dispose can be called without errors', () {
      expect(() => chatProvider.dispose(), returnsNormally);
    });

    test('isChatListLoading has correct default value', () {
      expect(chatProvider.isChatListLoading, isFalse);
    });
  });
}
