import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class NotificationModel {
  final int? id;
  final int? journalEntryId; // Yeni alan
  final String title;
  final String body;
  final DateTime timestamp;
  final bool isRead;

  NotificationModel({
    this.id,
    this.journalEntryId,
    required this.title,
    required this.body,
    required this.timestamp,
    this.isRead = false,
  });

  factory NotificationModel.fromMap(Map<String, dynamic> map) {
    return NotificationModel(
      id: map['id'],
      journalEntryId: map['journal_entry_id'], // Map'ten oku
      title: map['title'],
      body: map['body'],
      timestamp: DateTime.parse(map['timestamp']),
      isRead: map['is_read'] == 1,
    );
  }
}

class NotificationProvider with ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper();
  List<NotificationModel> _notifications = [];
  bool _isLoading = false;

  List<NotificationModel> get notifications => _notifications;
  bool get isLoading => _isLoading;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> loadNotifications() async {
    _isLoading = true;
    notifyListeners();

    final data = await _db.getNotifications();
    _notifications = data.map((m) => NotificationModel.fromMap(m)).toList();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addNotification(String title, String body) async {
    await _db.insertNotification(title, body);
    await loadNotifications();
  }

  Future<void> markAsRead(int id) async {
    await _db.markAsRead(id);
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      _notifications[index] = NotificationModel(
        id: _notifications[index].id,
        title: _notifications[index].title,
        body: _notifications[index].body,
        timestamp: _notifications[index].timestamp,
        isRead: true,
      );
      notifyListeners();
    }
  }

  Future<void> clearAll() async {
    await _db.clearAllNotifications();
    _notifications = [];
    notifyListeners();
  }
}
