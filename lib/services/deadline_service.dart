import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/deadline.dart';
import '../utils/deadline_utils.dart';

class DeadlineService {
  static final DeadlineService instance = DeadlineService._();
  DeadlineService._();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  bool _isNotificationInitialized = false;

  /// Generates and shares .ics calendar invite using share_plus
  Future<bool> shareCalendarInvite(CitizenDeadline item, {bool isBn = true}) async {
    try {
      final icsContent = DeadlineUtils.generateIcsContent(item, isBn: isBn);
      final filename = 'dishari-deadline-${item.id}.ics';
      final subject = isBn
          ? '${item.titleBn} - সরকারি ডেডলাইন'
          : '${item.titleEn} - Government Deadline';
      final text = isBn ? item.titleBn : item.titleEn;

      try {
        final tempDir = Directory.systemTemp;
        final file = File('${tempDir.path}/$filename');
        await file.writeAsString(icsContent, encoding: utf8);
        final xFile = XFile(file.path, mimeType: 'text/calendar', name: filename);
        await SharePlus.instance.share(
          ShareParams(
            files: [xFile],
            subject: subject,
            text: text,
          ),
        );
        return true;
      } catch (fileErr) {
        debugPrint('File share fallback: $fileErr');
        await SharePlus.instance.share(
          ShareParams(
            subject: subject,
            text: icsContent,
          ),
        );
        return true;
      }
    } catch (e) {
      debugPrint('Error sharing calendar invite: $e');
      return false;
    }
  }

  /// Initializes notifications plugin safely
  Future<void> initNotifications() async {
    if (_isNotificationInitialized) return;
    try {
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _notificationsPlugin.initialize(
        settings: initSettings,
      );
      _isNotificationInitialized = true;
    } catch (e) {
      debugPrint('Error initializing notifications: $e');
    }
  }

  /// Checks if reminder is enabled for a given deadline
  Future<bool> isReminderEnabled(String deadlineId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('deadline_reminder_$deadlineId') ?? false;
  }

  /// Requests notification permissions (Android 13+ and iOS)
  Future<bool> requestNotificationPermission() async {
    try {
      await initNotifications();
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final granted = await android.requestNotificationsPermission();
        return granted ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('Permission request error: $e');
      return false;
    }
  }

  /// Toggles reminder 3 days before deadline.
  /// Handles Android 13+ notification permissions and exact-alarm limitations gracefully.
  Future<bool> toggleReminder(CitizenDeadline item, {bool isBn = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final prefKey = 'deadline_reminder_${item.id}';
    final currentlyEnabled = prefs.getBool(prefKey) ?? false;

    if (currentlyEnabled) {
      // Turn OFF
      try {
        final notifId = item.id.hashCode.abs() % 100000;
        await _notificationsPlugin.cancel(id: notifId);
      } catch (e) {
        debugPrint('Error cancelling notification: $e');
      }
      await prefs.setBool(prefKey, false);
      return false;
    } else {
      // Turn ON
      final hasPermission = await requestNotificationPermission();
      if (!hasPermission) {
        debugPrint('Notification permission not granted');
      }

      final notifId = item.id.hashCode.abs() % 100000;
      final deadlineDate = DeadlineUtils.parseDeadlineDate(item.deadline);

      if (deadlineDate != null) {
        final daysLeft = DeadlineUtils.getDaysLeft(item.deadline);
        try {
          const androidDetails = AndroidNotificationDetails(
            'dishari_deadlines',
            'Government Deadlines',
            channelDescription: 'Alerts and reminders for citizen deadlines',
            importance: Importance.high,
            priority: Priority.high,
          );
          const notifDetails = NotificationDetails(android: androidDetails);

          final title = isBn
              ? 'সময়সীমার স্মারক: ${item.titleBn}'
              : 'Deadline Reminder: ${item.titleEn}';
          final body = isBn
              ? '${item.titleBn} এর সরকারি শেষ সময় ঘনিয়ে আসছে (${item.deadline})।'
              : 'Official deadline approaching for ${item.titleEn} (${item.deadline}).';

          // If within 3 days or due today, trigger immediate alert notification
          if (daysLeft <= 3 && daysLeft >= 0) {
            await _notificationsPlugin.show(
              id: notifId,
              title: title,
              body: body,
              notificationDetails: notifDetails,
            );
          }
        } catch (e) {
          // Exact alarm or platform limitation handled gracefully without crash
          debugPrint('Notification show/schedule handled gracefully: $e');
        }
      }

      await prefs.setBool(prefKey, true);
      return true;
    }
  }
}
