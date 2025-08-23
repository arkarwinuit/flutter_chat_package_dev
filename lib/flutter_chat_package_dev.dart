// Export the root entry
export 'src/utils/chat_entry.dart';
export 'src/utils/chat_notifications.dart';

// Export pages (optional, if you want to allow direct page usage)
export 'src/views/chat_list_page.dart';
export 'src/views/conversation_page.dart';
export 'src/views/new_chat_page.dart';

// Export providers (optional, if you want the main app to access them)
export 'src/providers/chat_provider.dart';
export 'src/providers/connection_status_provider.dart';

// Export API client and models
export 'src/api/chat_api_client.dart';
export 'src/models/chat_model.dart';
export 'src/models/conversation_model.dart';

// Export socket service
export 'src/services/chat_socket_service.dart';
export 'src/services/local_notification_service.dart';

// Export Database
export 'src/helpers/chat_db_helper.dart';