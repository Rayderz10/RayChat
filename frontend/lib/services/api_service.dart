import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:frontend/models/conversation_summary.dart';
import 'package:frontend/models/message.dart';
import 'package:frontend/models/user.dart';

class ApiService {
  ApiService._privateConstructor();
  static final ApiService instance = ApiService._privateConstructor();

  static const String _backendBaseUrl = 'http://10.209.135.195:8080/api';
  static const String _tokenKey = 'raychat_access_token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _accessToken;
  User? currentUser; // Tambahkan cache user

  bool get isAuthenticated => _accessToken != null;

  Future<void> loadToken() async {
    _accessToken = await _storage.read(key: _tokenKey);
    if (_accessToken != null) {
      try {
        currentUser = await fetchProfile();
      } catch (e) {
        _accessToken = null;
      }
    }
  }

  Future<void> saveToken(String token) async {
    _accessToken = token;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    _accessToken = null;
    await _storage.delete(key: _tokenKey);
  }

  Future<Map<String, String>> _defaultHeaders() async {
    final headers = {'Content-Type': 'application/json'};
    if (_accessToken != null) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  Uri _endpoint(String path) {
    return Uri.parse('$_backendBaseUrl$path');
  }

  Future<User> register({required String email, required String username, required String password}) async {
    final response = await http.post(_endpoint('/auth/register'),
        headers: await _defaultHeaders(),
        body: jsonEncode({'email': email, 'username': username, 'password': password}));
    return _parseAuthResponse(response);
  }

  Future<User> login({required String email, required String password}) async {
    final response = await http.post(_endpoint('/auth/login'),
        headers: await _defaultHeaders(),
        body: jsonEncode({'email': email, 'password': password}));
    return _parseAuthResponse(response);
  }

  Future<User> _parseAuthResponse(http.Response response) async {
    final json = jsonDecode(response.body);
    if (response.statusCode != 200) {
      throw Exception(json['error'] ?? 'Authentication failed');
    }

    final token = json['access_token'] as String;
    await saveToken(token);
    return User.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<User> fetchProfile() async {
    final response = await http.get(_endpoint('/auth/me'), headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('Unable to load profile');
    }
    return User.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<User>> fetchUsers() async {
    final response = await http.get(_endpoint('/users'), headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('Unable to fetch users');
    }
    return (jsonDecode(response.body) as List<dynamic>).map((item) => User.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<User> fetchUserById(String userId) async {
    final response = await http.get(_endpoint('/users/$userId'), headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('User not found');
    }
    return User.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<List<User>> searchUsers(String query) async {
    final response = await http.get(_endpoint('/users/search?q=$query'), headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('Search failed');
    }
    return (jsonDecode(response.body) as List<dynamic>).map((item) => User.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<void> addFriend(String friendId) async {
    final response = await http.post(_endpoint('/users/add-friend'),
        headers: await _defaultHeaders(),
        body: jsonEncode({'friend_id': friendId}));
    if (response.statusCode != 200) {
      throw Exception('Failed to add friend');
    }
  }

  Future<void> removeFriend(String friendId) async {
    final response = await http.post(_endpoint('/users/remove-friend'),
        headers: await _defaultHeaders(),
        body: jsonEncode({'friend_id': friendId}));
    if (response.statusCode != 200) {
      throw Exception('Failed to remove friend');
    }
  }

  Future<List<ConversationSummary>> fetchConversations() async {
    final response = await http.get(_endpoint('/conversations'), headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('Unable to fetch conversations');
    }
    return (jsonDecode(response.body) as List<dynamic>)
        .map((item) => ConversationSummary.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteConversation(String otherUserId) async {
    final response = await http.delete(_endpoint('/conversations/$otherUserId'),
        headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('Failed to delete conversation');
    }
  }

  Future<List<Message>> fetchMessages(String otherUserId) async {
    final response = await http.get(_endpoint('/messages/$otherUserId'), headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('Unable to fetch messages');
    }
    return (jsonDecode(response.body) as List<dynamic>).map((item) => Message.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<List<Message>> fetchRecentMessages() async {
    final response = await http.get(_endpoint('/messages/recent'), headers: await _defaultHeaders());
    if (response.statusCode != 200) {
      throw Exception('Unable to fetch recent messages');
    }
    return (jsonDecode(response.body) as List<dynamic>).map((item) => Message.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<Message> sendMessage(String receiverId, String content) async {
    final response = await http.post(_endpoint('/messages'),
        headers: await _defaultHeaders(),
        body: jsonEncode({'receiver_id': receiverId, 'message_type': 'text', 'content': content}));
    if (response.statusCode != 200) {
      throw Exception('Unable to send message');
    }
    return Message.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Message> sendVoiceNote(String receiverId, String base64Content) async {
    final response = await http.post(_endpoint('/messages'),
        headers: await _defaultHeaders(),
        body: jsonEncode({
          'receiver_id': receiverId,
          'message_type': 'voice',
          'content': base64Content
        }));
    if (response.statusCode != 200) {
      throw Exception('Unable to send voice note');
    }
    return Message.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> sendCallSignal(String receiverId, bool isVideo) async {
    await http.post(_endpoint('/messages'),
        headers: await _defaultHeaders(),
        body: jsonEncode({
          'receiver_id': receiverId,
          'message_type': 'call_request',
          'content': isVideo ? 'video' : 'voice'
        }));
  }

  Future<void> sendAcceptSignal(String callerId) async {
    await http.post(_endpoint('/messages'),
        headers: await _defaultHeaders(),
        body: jsonEncode({
          'receiver_id': callerId,
          'message_type': 'call_accepted',
          'content': 'accepted'
        }));
  }

  Future<void> logout() async {
    await clearToken();
  }
}
