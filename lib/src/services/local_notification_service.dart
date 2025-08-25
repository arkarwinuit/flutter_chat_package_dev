import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';

class LocalNotificationService {
  static FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static bool _initialized = false;
  static BuildContext? _context;

  /// Resets the service to its initial state for testing purposes
  static void resetForTesting() {
    _initialized = false;
    _context = null;
    flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
  }

  /// Initialize the notification service (call this first in main.dart)
  static Future<void> initialize() async {
    if (_initialized) return;
    
    // Android initialization
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    
    // iOS initialization
    const iosSettings = DarwinInitializationSettings(
      requestSoundPermission: true,
      requestBadgePermission: true,
      requestAlertPermission: true,
    );

    // Initialize settings
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    // Initialize the plugin
    await flutterLocalNotificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint('Notification clicked: ${response.payload}');
        if (response.payload != null) {
          _handleNotificationClick(_context, response.payload!);
        }
      },
    );
    
    _initialized = true;
  }

  /// Set up the notification service with context (call this in your app's first screen)
  static void setup(BuildContext context) async {
    _context = context;
    
    // Make sure we're initialized
    if (!_initialized) {
      initialize();
    }
    
    // Handle notification when the app is opened from terminated state
    // In the setup method, replace the getNotificationAppLaunchDetails block with:
    final launchDetails = await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (context.mounted && launchDetails?.didNotificationLaunchApp == true) {
      final payload = launchDetails?.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) {
        // Use a small delay to ensure the app is fully initialized
        Future.delayed(const Duration(seconds: 1), () {
          if (context.mounted) {
            _handleNotificationClick(context, payload);
          }
        });
      }
    }
  }

  static Future<void> display(String title, String body, {String? conversationId}) async {
    // Use a consistent ID for the notification channel
    const String channelId = 'a365_channel';
    const String channelName = 'A365 Notifications';
    const String channelDescription = 'Notifications for A365 messages';
    
    // Create a unique ID for each notification
    final int id = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    
    // Android specific notification details
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      enableVibration: true,
      playSound: true,
      styleInformation: BigTextStyleInformation('', contentTitle: title, htmlFormatBigText: true, htmlFormatContent: true, htmlFormatContentTitle: true, summaryText: body, htmlFormatSummaryText: true),
    );

    // iOS specific notification details
    final DarwinNotificationDetails iosDetails = const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    // Notification details for both platforms
    final NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await flutterLocalNotificationsPlugin.show(
        id,
        title,
        body,
        platformDetails,
        payload: 'conversation:$conversationId:title:$title',
      );
    } catch (e) {
      debugPrint('Error showing notification: $e');
    }
  }

  static void _handleNotificationClick(BuildContext? context, String payload) async {
    try {
      debugPrint('Notification clicked with payload: $payload');
      
      if (payload.isEmpty) {
        return;
      }

      // Parse the payload
      String? conversationId;
      String? chatName;
      
      try {
        // Extract conversationId and chatName from payload
        // Format: 'conversation:123:title:Chat Name'
        final parts = payload.split(':');
        if (parts.length >= 4 && parts[0] == 'conversation' && parts[2] == 'title') {
          conversationId = parts[1];
          chatName = parts[3];
        } else {
          // Fallback to old format if payload doesn't match expected format
          conversationId = payload;
          chatName = 'Chat';
        }
      } catch (e) {
        debugPrint('Error parsing payload: $e');
        conversationId = payload;
        chatName = 'Chat';
      }

      // Get the navigator context
      final navigatorContext = context ?? _context ?? navigatorKey.currentContext;
      if (navigatorContext == null) {
        debugPrint('No valid context available for navigation');
        return;
      }

      try {
        // Try to get the existing ChatProvider
        ChatProvider? chatProvider;
        try {
          chatProvider = Provider.of<ChatProvider>(navigatorContext, listen: false);
        } catch (e) {
          debugPrint('No ChatProvider found in widget tree, creating a new one');
        }
        
        // Navigate to the conversation if the context is still valid
        if (!navigatorContext.mounted) return;
        
        // Create a new ChatProvider if none was found
        final chatProviderToUse = chatProvider ?? ChatProvider();
        
        await Navigator.of(navigatorContext).push(
          MaterialPageRoute(
            builder: (ctx) => ChangeNotifierProvider.value(
              value: chatProviderToUse,
              child: ConversationPage(
                conversation: ConversationModel(
                  chatName: chatName ?? 'Chat',
                  conversationId: conversationId ?? '',
                ),
              ),
            ),
          ),
        );
      } catch (e) {
        // As a last resort, try to navigate to a simpler version of the chat screen
        if (navigatorContext.mounted) {
          try {
            await Navigator.of(navigatorContext).push(
              MaterialPageRoute(
                builder: (ctx) => ChangeNotifierProvider(
                  create: (_) => ChatProvider(),
                  child: ConversationPage(
                    conversation: ConversationModel(
                      chatName: chatName ?? 'Chat',
                      conversationId: conversationId ?? '',
                    ),
                  ),
                ),
              ),
            );
          } catch (e2) {
            debugPrint('Fallback navigation failed: $e2');
          }
        }
      }
    } catch (e, stackTrace) {
      debugPrint('Error handling notification click: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }
}
