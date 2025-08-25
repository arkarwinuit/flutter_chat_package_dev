import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_chat_package_dev/src/services/local_notification_service.dart';

// Generate mocks
@GenerateMocks([FlutterLocalNotificationsPlugin])
import 'local_notification_service_test.mocks.dart';

class MockBuildContext extends Mock implements BuildContext {}

void main() {
  late MockFlutterLocalNotificationsPlugin mockNotificationsPlugin;
  late LocalNotificationService notificationService;
  late BuildContext testContext;

  setUp(() {
    // Reset the singleton instance before each test
    LocalNotificationService.resetForTesting();
    
    mockNotificationsPlugin = MockFlutterLocalNotificationsPlugin();
    // Replace the static instance with our mock
    LocalNotificationService.flutterLocalNotificationsPlugin = mockNotificationsPlugin;
    
    testContext = MockBuildContext();
    notificationService = LocalNotificationService();
  });

  group('LocalNotificationService', () {
    test('initialize() calls platform initialization', () async {
      // Arrange
      when(mockNotificationsPlugin.initialize(
        any,
        onDidReceiveNotificationResponse: anyNamed('onDidReceiveNotificationResponse'),
      )).thenAnswer((_) async => true);

      // Act
      await LocalNotificationService.initialize();

      // Assert
      verify(mockNotificationsPlugin.initialize(
        any,
        onDidReceiveNotificationResponse: anyNamed('onDidReceiveNotificationResponse'),
      )).called(1);
    });
    // ... rest of your tests
  });
}