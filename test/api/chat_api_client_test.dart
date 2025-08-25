import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:flutter_chat_package_dev/src/api/chat_api_client.dart';

import 'chat_api_client_test.mocks.dart';

// Generate mocks
@GenerateMocks([http.Client])
void main() {
  group('ChatApiClient', () {
    const baseUrl = 'https://example.com/api';
    const accessToken = 'test_token';
    const appId = 'test_app_id';
    const subAppId = 'test_sub_app_id';
    
    late http.Client mockHttpClient;
    
    setUp(() {
      mockHttpClient = MockClient();
      // Initialize the client before each test
      ChatApiClient.init(
        baseUrl: baseUrl,
        accessToken: accessToken,
        appId: appId,
        subAppId: subAppId,
      );
    });
    
    tearDown(() {
      // Reset static state after each test
      ChatApiClient.init(
        baseUrl: '',
        accessToken: '',
        appId: '',
        subAppId: '',
      );
    });

    test('should initialize with correct values', () {
      expect(ChatApiClient.appId, appId);
      expect(ChatApiClient.subAppId, subAppId);
    });
    
    test('should throw if not initialized before use', () async {
      // Reset the client
      ChatApiClient.init(
        baseUrl: '',
        accessToken: '',
        appId: '',
        subAppId: '',
      );
      
      expect(
        () => ChatApiClient.instance.chatRequest('GET', '/test'),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('not initialized'),
        )),
      );
    });
    
    // TODO: Add more test cases for chatRequest method
  });
}
