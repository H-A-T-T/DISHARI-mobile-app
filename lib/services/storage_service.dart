import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../models/document.dart';
import '../models/application.dart';

class StorageService {
  static const String keyUser = 'dishari_user';
  static const String keyAuthToken = 'dishari_auth_token';
  static const String keyLoggedIn = 'dishari_logged_in';
  static const String keyLanguage = 'dishari_language';
  static const String keyCachedDocs = 'dishari_cached_docs';
  static const String keyCachedApps = 'dishari_cached_apps';
  static const String keyReadNotifs = 'dishari_read_notifs';
  static const String keyChatMessages = 'dishari_chat_messages';
  static const String keyDocMetaOverrides = 'dishari_doc_meta_overrides';
  static const String keyNidAccounts = 'dishari_nid_accounts';

  static Future<void> saveAuthToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyAuthToken, token);
  }

  static Future<String?> getAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(keyAuthToken);
  }

  static Future<void> clearAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyAuthToken);
  }

  static Future<void> saveChatMessages(List<Map<String, dynamic>> messages) async {
    final prefs = await SharedPreferences.getInstance();
    final toSave = messages.length > 50 ? messages.sublist(messages.length - 50) : messages;
    await prefs.setString(keyChatMessages, jsonEncode(toSave));
  }

  static Future<List<Map<String, dynamic>>> getChatMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyChatMessages);
    if (raw != null) {
      try {
        final List decoded = jsonDecode(raw);
        return decoded.map((e) => Map<String, dynamic>.from(e)).toList();
      } catch (_) {
        return [];
      }
    }
    return [];
  }

  static Future<void> clearChatMessages() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyChatMessages);
  }

  static Future<void> saveUser(UserProfile user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyUser, jsonEncode(user.toJson()));
    await prefs.setBool(keyLoggedIn, true);
  }

  static Future<UserProfile?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyUser);
    final loggedIn = prefs.getBool(keyLoggedIn) ?? false;
    if (raw != null && loggedIn) {
      try {
        return UserProfile.fromJson(jsonDecode(raw));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static Future<void> clearUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyUser);
    await prefs.remove(keyAuthToken);
    await prefs.setBool(keyLoggedIn, false);
    await prefs.remove(keyCachedDocs);
    await prefs.remove(keyCachedApps);
    await prefs.remove(keyChatMessages);
    await prefs.remove(keyDocMetaOverrides);
  }

  static Future<void> saveLanguage(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyLanguage, lang);
  }

  static Future<String> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(keyLanguage) ?? 'bn';
  }

  static Future<void> saveDocuments(List<CitizenDocument> docs) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = docs.map((d) => d.toJson()).toList();
    await prefs.setString(keyCachedDocs, jsonEncode(jsonList));
  }

  static Future<List<CitizenDocument>> getDocuments() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyCachedDocs);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        return list.map((item) => CitizenDocument.fromJson(Map<String, dynamic>.from(item))).toList();
      } catch (_) {
        return [];
      }
    }
    return [];
  }

  static Future<void> saveApplications(List<CitizenApplication> apps) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = apps.map((a) => a.toJson()).toList();
    await prefs.setString(keyCachedApps, jsonEncode(jsonList));
  }

  static Future<List<CitizenApplication>> getApplications() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyCachedApps);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        return list.map((item) => CitizenApplication.fromJson(Map<String, dynamic>.from(item))).toList();
      } catch (_) {
        return [];
      }
    }
    return [];
  }

  static Future<List<String>> getReadNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(keyReadNotifs) ?? [];
  }

  static Future<void> markNotificationRead(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getStringList(keyReadNotifs) ?? [];
    if (!current.contains(id)) {
      current.add(id);
      await prefs.setStringList(keyReadNotifs, current);
    }
  }

  static Future<void> saveDocumentOverride(
    int docId, {
    required String caption,
    String? docType,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final overrides = await getDocumentOverrides();
    overrides[docId] = {
      'caption': caption,
      if (docType != null && docType.isNotEmpty) 'doc_type': docType,
    };
    final encoded = overrides.map((k, v) => MapEntry(k.toString(), v));
    await prefs.setString(keyDocMetaOverrides, jsonEncode(encoded));
  }

  static Future<Map<int, Map<String, dynamic>>> getDocumentOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyDocMetaOverrides);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <int, Map<String, dynamic>>{};
      decoded.forEach((key, value) {
        final id = int.tryParse(key);
        if (id != null && value is Map) {
          result[id] = Map<String, dynamic>.from(value);
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  static String normalizeNidKey(String rawNid) {
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    var out = rawNid.trim();
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(bn[i], i.toString());
    }
    return out.replaceAll(RegExp(r'\D'), '');
  }

  /// Persists a NID -> UserProfile mapping across logouts on this device.
  static Future<void> saveNidAccount(String nid, UserProfile user) async {
    final key = normalizeNidKey(nid);
    if (key.length < 10) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyNidAccounts);
    final Map<String, dynamic> map =
        raw != null && raw.isNotEmpty ? Map<String, dynamic>.from(jsonDecode(raw)) : {};
    map[key] = user.toJson();
    await prefs.setString(keyNidAccounts, jsonEncode(map));
  }

  /// Looks up a previously logged-in / registered UserProfile by NID.
  static Future<UserProfile?> getNidAccount(String nid) async {
    final key = normalizeNidKey(nid);
    if (key.length < 10) return null;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyNidAccounts);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded[key] is Map) {
        return UserProfile.fromJson(Map<String, dynamic>.from(decoded[key]));
      }
    } catch (_) {}
    return null;
  }
}

