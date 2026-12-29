import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pertemuan8/api/api_config.dart';
import 'package:pertemuan8/models/app_notification.dart';
import 'package:pertemuan8/models/chat.dart';
import 'package:pertemuan8/models/user_profile.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();

  static Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw ApiException('Anda belum login', statusCode: 401);
    }

    final idToken = await user.getIdToken();
    return {
      'Authorization': 'Bearer $idToken',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final url = Uri.parse('${ApiConfig.baseUrl}$path');
    final headers = await _headers();
    final encoded = body == null ? null : jsonEncode(body);

    http.Response response;
    try {
      final Future<http.Response> request = switch (method) {
        'GET' => http.get(url, headers: headers),
        'POST' => http.post(url, headers: headers, body: encoded),
        'PUT' => http.put(url, headers: headers, body: encoded),
        'PATCH' => http.patch(url, headers: headers, body: encoded),
        'DELETE' => http.delete(url, headers: headers, body: encoded),
        _ => throw ArgumentError('Method tidak dikenal: $method'),
      };
      response = await request.timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw ApiException('Server tidak merespons. Coba lagi nanti.');
    } on http.ClientException catch (e) {
      throw ApiException(
        'Tidak bisa terhubung ke server (${ApiConfig.baseUrl}).\n${e.message}',
      );
    }

    debugPrint('[API] $method $path ${response.statusCode}');

    Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw ApiException(
        'Respons server bukan JSON (status ${response.statusCode})',
        statusCode: response.statusCode,
      );
    }

    if (json['success'] != true) {
      final errors =
          (json['errors'] as Map?)?.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
          {};
      throw ApiException(
        json['message']?.toString() ?? 'Terjadi kesalahan',
        statusCode: response.statusCode,
        fieldErrors: errors,
      );
    }

    return json;
  }

  static Future<UserProfile> login() async {
    final json = await _send('POST', '/me/login');
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }

  static Future<UserProfile> getProfile() async {
    final json = await _send('GET', '/me');
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }

  static Future<UserProfile> updateProfile({
    required String name,
    required String nim,
    required String prodi,
    int? angkatan,
    String? phone,
  }) async {
    final json = await _send(
      'PUT',
      '/me',
      body: {
        'name': name,
        'nim': nim,
        'prodi': prodi,
        'angkatan': angkatan,
        'phone': phone,
      },
    );
    return UserProfile.fromJson(json['data'] as Map<String, dynamic>);
  }

  static Future<void> registerDevice(String fcmToken) async {
    await _send(
      'POST',
      '/me/devices',
      body: {
        'fcm_token': fcmToken,
        'platform': defaultTargetPlatform.name,
      },
    );
  }

  static Future<void> unregisterDevice(String fcmToken) async {
    await _send('DELETE', '/me/devices/${Uri.encodeComponent(fcmToken)}');
  }

  static Future<NotificationPage> getNotifications({
    bool unreadOnly = false,
  }) async {
    final query = unreadOnly ? '?unread=1' : '';
    final json = await _send('GET', '/me/notifications$query');
    final list = (json['data'] as List)
        .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
        .toList();
    return NotificationPage(
      items: list,
      unreadCount: json['unread_count'] as int,
    );
  }

  static Future<void> markAsRead(int notificationId) async {
    await _send('PATCH', '/me/notifications/$notificationId/read');
  }

  static Future<void> markAllAsRead() async {
    await _send('PATCH', '/me/notifications/read-all');
  }

  static Future<List<ChatUser>> getContacts({String search = ''}) async {
    final query = search.trim().isEmpty
        ? ''
        : '?search=${Uri.encodeQueryComponent(search.trim())}';
    final json = await _send('GET', '/me/contacts$query');
    final list = (json['data'] as List? ?? []);
    return list
        .map((item) => ChatUser.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<Conversation> openPrivateChat(int userId) async {
    final json = await _send(
      'POST',
      '/me/chats',
      body: {'user_id': userId},
    );
    final raw = (json['data'] ?? json['conversation'] ?? json)
        as Map<String, dynamic>;
    return Conversation.fromJson(raw);
  }

  /// POST /api/me/chats — buka chat dengan user lain (dibuat jika belum ada).
  static Future<Conversation> openChat(int userId) async {
    final json = await _send('POST', '/me/chats', body: {'user_id': userId});
    return Conversation.fromJson(json['data'] as Map<String, dynamic>);
  }

  static Future<ChatList> getChats() async {
    final json = await _send('GET', '/me/chats');
    final rawList =
        (json['data'] ?? json['items'] ?? json['chats'] ?? []) as List;
    final items = rawList
        .map((item) => Conversation.fromJson(item as Map<String, dynamic>))
        .toList();
    final totalUnread = json['total_unread'] as int? ??
        items.fold<int>(0, (sum, item) => sum + item.unreadCount);
    return ChatList(items: items, totalUnread: totalUnread);
  }

  static Future<MessagePage> getMessages(
    int conversationId, {
    int limit = 30,
    int? beforeId,
    int? afterId,
  }) async {
    final params = <String, String>{'limit': limit.toString()};
    if (beforeId != null) params['before_id'] = beforeId.toString();
    if (afterId != null) params['after_id'] = afterId.toString();
    final query = Uri(queryParameters: params).query;

    final json = await _send(
      'GET',
      '/me/chats/$conversationId/messages?$query',
    );
    final rawList = (json['data'] ?? json['messages'] ?? []) as List;
    final messages = rawList
        .map((item) => ChatMessage.fromJson(item as Map<String, dynamic>))
        .toList();

    return MessagePage(
      messages: messages,
      deliveredUpTo: json['delivered_up_to'] as int? ?? 0,
      readUpTo: json['read_up_to'] as int? ?? 0,
      hasMore: json['has_more'] as bool? ?? false,
    );
  }

  static Future<ChatMessage> sendMessage(
    int conversationId, {
    required String body,
    required String clientId,
  }) async {
    final json = await _send(
      'POST',
      '/me/chats/$conversationId/messages',
      body: {
        'body': body,
        'client_id': clientId,
      },
    );
    final raw = (json['data'] ?? json['message'] ?? json)
        as Map<String, dynamic>;
    return ChatMessage.fromJson(raw);
  }

  static Future<void> markRead(
    int conversationId, {
    int? lastMessageId,
  }) async {
    final payload = <String, dynamic>{};
    if (lastMessageId != null) payload['last_message_id'] = lastMessageId;
    await _send(
      'PATCH',
      '/me/chats/$conversationId/read',
      body: payload,
    );
  }

  /// PATCH /api/me/chats/{id}/read — semua pesan di chat ini sudah dibaca.
  static Future<void> markChatRead(int chatId) async {
    await _send('PATCH', '/me/chats/$chatId/read');
  }
}
