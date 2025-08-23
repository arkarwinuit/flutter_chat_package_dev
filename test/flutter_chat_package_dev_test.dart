import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';

void main() {
  group('ChatEntry Tests', () {
    testWidgets('ChatEntry initializes properly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChatEntry(
            baseUrl: 'https://example.com',
            socketUrl: 'https://example.com/ws',
            accessToken: 'test-token',
            user: 'test-user',
            appId: '123',
            subAppId: '456',
            onTokenRefresh: () async {
              return 'test-token';
            },
          ),
        ),
      );
      expect(find.byType(ChatListPage), findsOneWidget);
    });
  });

  group('ChatListProvider Tests', () {
    test('ChatListProvider initializes properly', () {
      final provider = ChatProvider();
      expect(provider.chats, isEmpty);
      expect(provider.isChatListLoading, isFalse);
    });

    test('ChatListProvider fetchChats', () async {
      final provider = ChatProvider();
      await provider.fetchChatList();
      expect(provider.chats, isNotEmpty);
      expect(provider.isChatListLoading, isFalse);
    });
  });

  group('NewChatProvider Tests', () {
    test('NewChatProvider initializes properly', () {
      final provider = ChatProvider();
      expect(provider.isGroupMode, isFalse);
      expect(provider.selectedParticipants, isEmpty);
    });

    test('toggleGroupMode works correctly', () {
      final provider = ChatProvider();
      provider.toggleGroupMode();
      expect(provider.isGroupMode, isTrue);
      expect(provider.selectedParticipants, isEmpty);
    });
  });

  group('ChatListPage Tests', () {
    testWidgets('ChatListPage renders properly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider(
            create: (_) => ChatProvider(),
            child: const ChatListPage(),
          ),
        ),
      );
      expect(find.byType(ChatListPage), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsOneWidget);
    });
  });

  group('ConversationPage Tests', () {
    testWidgets('ConversationPage renders properly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider(
            create: (_) => ChatProvider(),
            child: ConversationPage(
              conversation: ConversationModel(
                chatName: 'Test Chat',
                conversationId: '123',
              ),
            ),
          ),
        ),
      );
      expect(find.byType(ConversationPage), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget); // Message input
    });
  });
}
