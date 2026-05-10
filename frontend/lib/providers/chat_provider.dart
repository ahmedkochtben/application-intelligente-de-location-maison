import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:http/http.dart' as http;

import '../utils/url_utils.dart';
class ChatProvider with ChangeNotifier {
  io.Socket? _socket;

  // On ne garde plus une URL fixe ici
  // final String baseUrl = kIsWeb
  //     ? 'http://localhost:5000'
  //     : 'http://10.0.2.2:5000';

  List<Map<String, dynamic>> _messages = [];
  List<dynamic> _conversations = [];
  bool _isConnected = false;
  String? _currentRoomId;

  List<Map<String, dynamic>> get messages => _messages;
  List<dynamic> get conversations => _conversations;
  bool get isConnected => _isConnected;

  int get totalUnreadCount {
    int count = 0;
    for (var conv in _conversations) {
      count += (conv['unreadCount'] as int? ?? 0);
    }
    return count;
  }

  void setCurrentRoom(String? roomId) {
    _currentRoomId = roomId;
    notifyListeners();
  }

  /// Init socket avec JWT
  void initSocket(String userId, String token) {
    if (_socket != null && _socket!.connected) {
      debugPrint('Re-initializing socket to ensure correct user session');
      _socket!.disconnect();
    }

    final String baseUrl = getBaseUrl();
    debugPrint('Init socket for userId=$userId, baseUrl=$baseUrl');

    _socket = io.io(
      baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableForceNew()
          .disableAutoConnect()
          .setAuth({'token': token})
          .build(),
    );

    _socket!.onConnect((_) {
      debugPrint('Socket connected - ID: ${_socket!.id}');
      _isConnected = true;
      debugPrint('Emitting join for userId: $userId');
      _socket!.emit('join', userId);
      notifyListeners();
    });

    _socket!.onConnectError((data) {
      debugPrint('Socket connect error: $data');
    });

    _socket!.onReconnect((_) {
      debugPrint('Socket reconnected - re-joining room');
      _socket!.emit('join', userId);
    });

    _socket!.onDisconnect((data) {
      debugPrint('Socket disconnected: $data');
      _isConnected = false;
      notifyListeners();
    });

    _socket!.onError((data) {
      debugPrint('Socket error event: $data');
    });

    _socket!.on('receive_message', (data) {
      debugPrint('receive_message: $data');
      final msg = Map<String, dynamic>.from(data);
      _messages.add(msg);

      final senderId = msg['senderId'];
      final convIndex = _conversations.indexWhere((c) => c['_id'] == senderId);
      if (convIndex != -1) {
        _conversations[convIndex]['lastMessage'] = msg['content'];
        _conversations[convIndex]['timestamp'] = msg['timestamp'];
        if (_currentRoomId != senderId) {
          _conversations[convIndex]['unreadCount'] =
              (_conversations[convIndex]['unreadCount'] ?? 0) + 1;
        }
      } else {
        fetchConversations(token);
      }

      notifyListeners();
    });

    _socket!.on('message_sent', (data) {
      debugPrint('message_sent: $data');
      final msg = Map<String, dynamic>.from(data);
      _messages.add(msg);

      final receiverId = msg['receiverId'];
      final convIndex =
      _conversations.indexWhere((c) => c['_id'] == receiverId);
      if (convIndex != -1) {
        _conversations[convIndex]['lastMessage'] = msg['content'];
        _conversations[convIndex]['timestamp'] = msg['timestamp'];
      }

      notifyListeners();
    });

    _socket!.on('error', (data) {
      debugPrint('Socket error event: $data');
      if (data is Map && data.containsKey('message')) {
        _lastErrorMessage = data['message'];
        notifyListeners();
      }
    });

    _socket!.connect();
  }

  String? _lastErrorMessage;
  String? get lastErrorMessage => _lastErrorMessage;

  void clearError() {
    _lastErrorMessage = null;
    notifyListeners();
  }

  Future<void> fetchHistory(String otherUserId, String token) async {
    final String baseUrl = getBaseUrl();

    final response = await http.get(
      Uri.parse('$baseUrl/api/messages/$otherUserId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      _messages = data.map((m) => Map<String, dynamic>.from(m)).toList();
      notifyListeners();
    } else {
      debugPrint(
          'fetchHistory failed: ${response.statusCode} - ${response.body}');
    }
  }

  Future<void> fetchConversations(String token) async {
    final String baseUrl = getBaseUrl();

    final response = await http.get(
      Uri.parse('$baseUrl/api/messages/conversations/all'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      _conversations = jsonDecode(response.body);
      _conversations.sort((a, b) {
        final ta = a['timestamp'];
        final tb = b['timestamp'];
        if (ta == null && tb == null) return 0;
        if (ta == null) return 1;
        if (tb == null) return -1;
        return DateTime.parse(tb).compareTo(DateTime.parse(ta));
      });
      notifyListeners();
    } else {
      debugPrint(
          'fetchConversations failed: ${response.statusCode} - ${response.body}');
    }
  }

  Future<void> markAsRead(String otherUserId, String token) async {
    final String baseUrl = getBaseUrl();

    await http.patch(
      Uri.parse('$baseUrl/api/messages/read/$otherUserId'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final convIndex =
    _conversations.indexWhere((c) => c['_id'] == otherUserId);
    if (convIndex != -1) {
      _conversations[convIndex]['unreadCount'] = 0;
      notifyListeners();
    }
  }

  void sendMessage(String senderId, String receiverId, String content) {
    if (senderId == receiverId) {
      debugPrint('sendMessage prevented: senderId == receiverId ($senderId)');
      return;
    }

    if (_socket != null && _isConnected) {
      debugPrint(
          'emit send_message: senderId=$senderId, receiverId=$receiverId, content=$content');
      _socket!.emit('send_message', {
        'senderId': senderId,
        'receiverId': receiverId,
        'content': content,
      });
    } else {
      debugPrint('Socket not connected — cannot send message');
    }
  }

  void disconnect() {
    _socket?.disconnect();
    _socket = null;
    _isConnected = false;
  }

  void clearMessages() {
    _messages = [];
    notifyListeners();
  }
}