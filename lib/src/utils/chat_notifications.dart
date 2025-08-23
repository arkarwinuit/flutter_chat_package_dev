import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:flutter_chat_package_dev/src/services/local_notification_service.dart';

class ChatNotifications {
  static final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  static bool _initialized = false;

  /// Initialize notification services (call this in main.dart before runApp)
  static Future<void> initializeServices() async {
    if (_initialized) return;
    
    try {
      // Initialize local notifications
      await LocalNotificationService.initialize();
      
      // Request notification permissions
      await _requestPermissions();
      
      // Set up foreground message handler
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (message.notification != null) {
          LocalNotificationService.display(
            message.notification!.title ?? 'New Message',
            message.notification!.body ?? 'You have a new message',
            conversationId: message.data['conversationId'],
          );
        }
      });
      
      _initialized = true;
    } catch (e) {
      debugPrint('Error initializing notification services: $e');
      rethrow;
    }
  }

  /// Set up notification handling with context (call this in your app's first screen)
  static void init(BuildContext context) {
    if (!_initialized) {
      debugPrint('Warning: Notification services not initialized. Call initializeServices() first.');
      return;
    }
    
    try {
      // Set up the notification service with context
      LocalNotificationService.setup(context);
    } catch (e) {
      debugPrint('Error initializing notification context: $e');
    }
  }

  static Future<void> _requestPermissions() async {
    try {
      await _firebaseMessaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );      
      // Subscribe to topic for all users
      await _firebaseMessaging.subscribeToTopic('all');
    } catch (e) {
      debugPrint('Error requesting notification permissions: $e');
      rethrow;
    }
  }

  /// Handle a message (main app can forward here)
  static void handleMessage(RemoteMessage message) {
    final title = message.notification?.title;
    final body = message.notification?.body;

    if (title != null && body != null) {
      LocalNotificationService.display(title, body, conversationId: message.data['conversation_id']);
    }
  }
}
