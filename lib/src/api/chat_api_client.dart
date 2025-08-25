import 'dart:convert';
import 'package:http/http.dart' as http;

/// Logger callback for main app
typedef ApiLogger = void Function(
  Uri uri,
  int statusCode,
  bool success,
  String message,
  String rawResponse,
);

/// Token refresh callback for main app
typedef TokenRefreshHandler = Future<String> Function();

class ChatApiClient {
  static String? _baseUrl;
  static String? _accessToken;
  static String? _appId;
  static String? _subAppId;
  static ApiLogger? _logger;
  static TokenRefreshHandler? _onTokenRefresh;
  static String get appId => _appId ?? '';
  static String get subAppId => _subAppId ?? '';
  static ChatApiClient instance = ChatApiClient();

  /// Initialize once at app start
  static void init({
    required String baseUrl,
    required String accessToken,
    required String appId,
    required String subAppId,
    ApiLogger? logger,
    TokenRefreshHandler? onTokenRefresh,
  }) {
    _baseUrl = baseUrl;
    _accessToken = accessToken;
    _appId = appId;
    _subAppId = subAppId;
    _logger = logger;
    _onTokenRefresh = onTokenRefresh;
  }

  /// Public method to call API
  Future<Map<String, dynamic>> chatRequest(
    String method,
    String endpoint, {
    dynamic body,
  }) async {
    if (_baseUrl == null || _accessToken == null || _baseUrl == '' || _accessToken == '') {
      throw Exception("ChatClient not initialized. Call ChatClient.init() first.");
    }

    final uri = Uri.parse("$_baseUrl/$endpoint");
    http.Response? response;

    try {
      response = await _sendRequest(method, uri, _accessToken!, body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        _logger?.call(
          uri,
          response.statusCode,
          true,
          jsonDecode(response.body)['message'] ?? 'No Message',
          response.body,
        );
        return jsonDecode(response.body);
      } else if (response.statusCode == 401 && _onTokenRefresh != null) {
        _logger?.call(uri, 401, false, 'Token expired, refreshing...', response.body);
        final newToken = await _onTokenRefresh!();
        _accessToken = newToken;
        return await chatRequest(method, endpoint, body: body);
      } else {
        _logger?.call(uri, response.statusCode, false, 'API Error', response.body);
        throw Exception('API Error: ${response.statusCode}');
      }
    } catch (e) {
      _logger?.call(uri, 0, false, e.toString(), '');
      rethrow;
    }
  }

  /// Internal send method
  static Future<http.Response> _sendRequest(
    String method,
    Uri uri,
    String token,
    dynamic body,
  ) async {
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token'
    };

    switch (method.toUpperCase()) {
      case 'POST':
        return await http.post(uri, headers: headers, body: jsonEncode(body));
      case 'PUT':
        return await http.put(uri, headers: headers, body: jsonEncode(body));
      case 'DELETE':
        return await http.delete(uri, headers: headers);
      default:
        return await http.get(uri, headers: headers);
    }
  }
}
