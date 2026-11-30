import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/env.dart';
import '../models/service.dart';
import '../models/document.dart';
import '../models/application.dart';
import '../models/deadline.dart';
import '../models/user_profile.dart';
import '../models/exam_result.dart';
import 'storage_service.dart';
import 'seed_data.dart';

class ApiService {
  static String get baseUrl => EnvConfig.apiBaseUrl;

  static bool isOffline = false;

  static const Map<String, String> defaultHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  /// Warms up backend server (GET /api/health) to mitigate cold-start latency.
  static Future<bool> warmUp() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'), headers: defaultHeaders)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        isOffline = false;
        return true;
      }
    } catch (e) {
      isOffline = true;
      debugPrint('ApiService.warmUp notice: $e');
      return false;
    }
    return false;
  }

  // ─── SERVICES ─────────────────────────────────────────────────────────────

  static Future<List<Service>> fetchAllServices(
      {String? category, String? query}) async {
    // Offline / Local seed fallback ready immediately
    var list = SeedData.officialServices;
    if (category != null && category != 'all') {
      list = list.where((s) => s.category == category).toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list
          .where((s) =>
              s.nameBn.toLowerCase().contains(q) ||
              s.nameEn.toLowerCase().contains(q) ||
              s.slug.toLowerCase().contains(q))
          .toList();
    }

    try {
      final uri = Uri.parse('$baseUrl/services').replace(queryParameters: {
        if (category != null && category != 'all') 'category': category,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      });

      final response = await http
          .get(uri, headers: defaultHeaders)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List jsonList = jsonDecode(response.body);
        final services = jsonList
            .map((item) => Service.fromJson(Map<String, dynamic>.from(item)))
            .toList();
        if (services.isNotEmpty) {
          isOffline = false;
          return services;
        }
      }
    } catch (_) {
      isOffline = true;
    }

    return list;
  }

  static Future<Service?> fetchServiceBySlug(String slug) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/services/$slug'), headers: defaultHeaders)
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        return Service.fromJson(jsonDecode(response.body));
      }
    } catch (_) {
      // Fallback below
    }

    // Fallback to seed data
    try {
      return SeedData.officialServices.firstWhere((s) => s.slug == slug);
    } catch (_) {
      return null;
    }
  }

  // ─── AUTHENTICATION ───────────────────────────────────────────────────────

  static Future<({bool success, UserProfile? user, String? error})>
      registerUser({
    required String fullName,
    required String phone,
    String? email,
    String? password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/register'),
            headers: defaultHeaders,
            body: jsonEncode({
              'fullName': fullName,
              'phone': phone,
              'email': email,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));

      final json = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final user = UserProfile.fromJson(json['user']);
        await StorageService.saveUser(user);
        return (success: true, user: user, error: null);
      } else {
        return (
          success: false,
          user: null,
          error: json['error']?.toString() ?? 'নিবন্ধন ব্যর্থ হয়েছে'
        );
      }
    } catch (e) {
      return (
        success: false,
        user: null,
        error:
            'সার্ভারের সাথে সংযোগ স্থাপন করা যায়নি ($e)। অনুগ্রহ করে ইন্টারনেট সংযোগ পরীক্ষা করুন।'
      );
    }
  }

  static Future<({bool success, UserProfile? user, String? error})> loginUser({
    required String identifier,
    String? password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/login'),
            headers: defaultHeaders,
            body: jsonEncode({
              'identifier': identifier,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));

      final json = jsonDecode(response.body);
      if (response.statusCode == 200 && json['success'] == true) {
        final user = UserProfile.fromJson(json['user']);
        await StorageService.saveUser(user);
        return (success: true, user: user, error: null);
      } else {
        return (
          success: false,
          user: null,
          error: json['error']?.toString() ?? 'লগইন ব্যর্থ হয়েছে'
        );
      }
    } catch (e) {
      return (
        success: false,
        user: null,
        error:
            'সার্ভারের সাথে সংযোগ স্থাপন করা যায়নি ($e)। অনুগ্রহ করে ইন্টারনেট সংযোগ পরীক্ষা করুন।'
      );
    }
  }

  // ─── DOCUMENT LOCKER ─────────────────────────────────────────────────────

  static Future<List<CitizenDocument>> fetchDocuments({int? userId}) async {
    try {
      final uri = Uri.parse('$baseUrl/documents').replace(queryParameters: {
        if (userId != null) 'userId': userId.toString(),
      });

      final response = await http
          .get(uri, headers: defaultHeaders)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final List jsonList = jsonDecode(response.body);
        final docs = jsonList
            .map((item) =>
                CitizenDocument.fromJson(Map<String, dynamic>.from(item)))
            .toList();
        await StorageService.saveDocuments(docs);
        return docs;
      }
    } catch (_) {
      // Fallback below
    }

    // Load from local storage for current session
    final local = await StorageService.getDocuments();
    if (local.isNotEmpty) return local;
    return [];
  }

  static Future<({bool success, CitizenDocument? document, String? error})>
      uploadDocument({
    int? userId,
    required String docType,
    required String fileName,
    required int fileSize,
    required String mimeType,
    required String fileData,
    Map<String, dynamic>? extractedMeta,
  }) async {
    final safeUserId = userId != null ? (userId % 2000000000) : 1;
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/documents/upload'),
            headers: defaultHeaders,
            body: jsonEncode({
              'userId': safeUserId,
              'docType': docType,
              'fileName': fileName,
              'fileSize': fileSize,
              'mimeType': mimeType,
              'fileData': fileData,
              'extractedMeta': extractedMeta ?? {},
            }),
          )
          .timeout(const Duration(seconds: 15));

      final json = jsonDecode(response.body);
      if (response.statusCode == 201 && json['success'] == true) {
        final doc = CitizenDocument.fromJson(json['document']);
        final cached = await StorageService.getDocuments();
        cached.insert(0, doc);
        await StorageService.saveDocuments(cached);
        return (success: true, document: doc, error: null);
      }
    } catch (_) {
      // Fallback below
    }

    // Local secure storage fallback if offline
    final mockDoc = CitizenDocument(
      id: (DateTime.now().millisecondsSinceEpoch % 2000000000),
      userId: safeUserId,
      docType: docType,
      fileName: fileName,
      fileSize: fileSize,
      mimeType: mimeType,
      verified: true,
      extractedMeta: extractedMeta ?? {},
      uploadedAt: DateTime.now().toIso8601String(),
      fileData: fileData,
    );
    final cached = await StorageService.getDocuments();
    cached.insert(0, mockDoc);
    await StorageService.saveDocuments(cached);
    return (success: true, document: mockDoc, error: null);
  }

  /// AI OCR Document Scanning Endpoint (Mirrors web scanDocumentOCR and /api/documents/scan-ocr)
  /// Uses the single EnvConfig.apiBaseUrl, warms up the backend, allows a 60s timeout,
  /// retries once on timeout, and notifies via onProgress.
  static Future<
      ({
        bool success,
        Map<String, dynamic> document,
        String? source,
        String? error
      })> scanDocumentOCR({
    required String imageBase64,
    String? mimeType,
    String? docType,
    String? fileName,
    void Function(String message)? onProgress,
  }) async {
    final endpoint = '$baseUrl/documents/scan-ocr';

    // Warm-up ping to trigger host spin-up if cold
    onProgress?.call('সার্ভার প্রস্তুত হচ্ছে…');
    await warmUp();

    Future<http.Response> sendRequest() {
      return http
          .post(
            Uri.parse(endpoint),
            headers: defaultHeaders,
            body: jsonEncode({
              'imageBase64': imageBase64,
              'mimeType': mimeType ?? 'image/jpeg',
              'docType': docType,
              'fileName': fileName ?? 'document.jpg',
            }),
          )
          .timeout(const Duration(seconds: 60));
    }

    http.Response? response;
    try {
      onProgress?.call('নথি বিশ্লেষণ করা হচ্ছে…');
      response = await sendRequest();
    } catch (e) {
      debugPrint(
          'ApiService.scanDocumentOCR initial attempt timed out or failed: $e. Retrying once...');
      onProgress?.call('সার্ভার প্রস্তুত হচ্ছে, পুনরায় চেষ্টা করা হচ্ছে…');
      try {
        response = await sendRequest();
      } catch (retryErr) {
        debugPrint('ApiService.scanDocumentOCR retry failed: $retryErr');
      }
    }

    if (response != null &&
        response.statusCode == 200 &&
        response.body.isNotEmpty) {
      try {
        final json = jsonDecode(response.body);
        if (json is Map<String, dynamic> && json['document'] != null) {
          return (
            success: true,
            document: Map<String, dynamic>.from(json['document']),
            source: json['source']?.toString() ?? 'backend_ocr',
            error: null,
          );
        }
      } catch (e) {
        debugPrint('ApiService.scanDocumentOCR json parse error: $e');
      }
    }

    // 2. Document skeleton fallback (Matching web/src/lib/api.ts scanDocumentOCR behavior)
    final titles = {
      'nid_front': 'গণপ্রজাতন্ত্রী বাংলাদেশ সরকার - জাতীয় পরিচয়পত্র',
      'nid_back': 'জাতীয় পরিচয়পত্র (পেছনের পাতা)',
      'passport': 'গণপ্রজাতন্ত্রী বাংলাদেশ - আন্তর্জাতিক পাসপোর্ট',
      'birth_certificate':
          'জন্ম ও মৃত্যু নিবন্ধন কার্যালয় - জন্ম নিবন্ধন সনদপত্র',
      'tin_certificate': 'জাতীয় রাজস্ব বোর্ড (NBR) - ই-টিআইএন সনদপত্র',
      'trade_license': 'সিটি কর্পোরーション / পৌরসভা - ই-ট্রেড লাইসেন্স',
      'educational_transcript': 'শিক্ষা বোর্ড - প্রবেশপত্র / সনদ',
      'driving_license': 'বাংলাদেশ রোড ট্রান্সপোর্ট অথরিটি - ড্রাইভিং লাইসেন্স',
      'utility_bill': 'বিদ্যুৎ / গ্যাস / পানি ইউটিলিটি বিল',
      'citizenship_certificate': 'ইউনিয়ন পরিষদ / পৌরসভা - নাগরিকত্ব সনদ',
    };

    final fallback = {
      'doc_title': titles[docType] ?? 'ডিজিটাল সংরক্ষিত নাগরিক নথি',
      'file_name': fileName ?? 'document.jpg',
      'scanned_at': DateTime.now().toIso8601String(),
      'status': 'তথ্য পর্যালোচনা ও নিশ্চিতকরণ প্রয়োজন',
      'verified_source':
          'Client Document Skeleton (Backend Server Unavailable)',
    };

    return (
      success: true,
      document: fallback,
      source: 'client_document_skeleton',
      error: null
    );
  }

  static Future<bool> deleteDocument(int id) async {
    try {
      final response = await http
          .delete(Uri.parse('$baseUrl/documents/$id'), headers: defaultHeaders)
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final cached = await StorageService.getDocuments();
        cached.removeWhere((d) => d.id == id);
        await StorageService.saveDocuments(cached);
        return true;
      }
    } catch (_) {
      // Local removal
    }

    final cached = await StorageService.getDocuments();
    cached.removeWhere((d) => d.id == id);
    await StorageService.saveDocuments(cached);
    return true;
  }

  // ─── CITIZEN APPLICATION DOCKETS ─────────────────────────────────────────

  static Future<List<CitizenApplication>> fetchApplications(
      {int? userId}) async {
    final local = await StorageService.getApplications();
    final fallbackList = local.isNotEmpty
        ? local
        : (userId == 1 ? SeedData.demoApplications : <CitizenApplication>[]);

    try {
      final uri = Uri.parse('$baseUrl/applications').replace(queryParameters: {
        if (userId != null) 'userId': userId.toString(),
      });

      final response = await http
          .get(uri, headers: defaultHeaders)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List jsonList = jsonDecode(response.body);
        final apps = jsonList
            .map((item) =>
                CitizenApplication.fromJson(Map<String, dynamic>.from(item)))
            .toList();
        await StorageService.saveApplications(apps);
        isOffline = false;
        return apps;
      }
    } catch (_) {
      isOffline = true;
    }

    return fallbackList;
  }

  static Future<
          ({bool success, CitizenApplication? application, String? error})>
      createApplication({
    int? userId,
    required String serviceSlug,
    required String serviceNameBn,
    required String serviceNameEn,
    required Map<String, dynamic> applicantData,
    required List<String> documentsAttached,
    String? officialPortalUrl,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/applications'),
            headers: defaultHeaders,
            body: jsonEncode({
              'userId': userId ?? 1,
              'serviceSlug': serviceSlug,
              'serviceNameBn': serviceNameBn,
              'serviceNameEn': serviceNameEn,
              'applicantData': applicantData,
              'documentsAttached': documentsAttached,
              'officialPortalUrl': officialPortalUrl,
            }),
          )
          .timeout(const Duration(seconds: 6));

      final json = jsonDecode(response.body);
      if (response.statusCode == 201 && json['success'] == true) {
        final app = CitizenApplication.fromJson(json['application']);
        final cached = await StorageService.getApplications();
        cached.insert(0, app);
        await StorageService.saveApplications(cached);
        return (success: true, application: app, error: null);
      }
    } catch (_) {
      // Offline fallback
    }

    // Local fallback matching web
    final docketId =
        'BD-APP-${DateTime.now().year}-${10000 + Random().nextInt(90000)}';
    final fallbackApp = CitizenApplication(
      id: DateTime.now().millisecondsSinceEpoch,
      docketId: docketId,
      userId: userId ?? 1,
      serviceSlug: serviceSlug,
      serviceNameBn: serviceNameBn,
      serviceNameEn: serviceNameEn,
      status: 'ready',
      applicantData: applicantData,
      documentsAttached: documentsAttached,
      feeStatus: 'unpaid',
      officialPortalUrl: officialPortalUrl,
      submittedAt: DateTime.now().toIso8601String(),
      updatedAt: DateTime.now().toIso8601String(),
    );

    final cached = await StorageService.getApplications();
    cached.insert(0, fallbackApp);
    await StorageService.saveApplications(cached);
    return (success: true, application: fallbackApp, error: null);
  }

  // ─── DEADLINES ───────────────────────────────────────────────────────────

  static Future<List<CitizenDeadline>> fetchDeadlines() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/deadlines'), headers: defaultHeaders)
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final List jsonList = jsonDecode(response.body);
        return jsonList
            .map((item) =>
                CitizenDeadline.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
    } catch (_) {
      // Fallback
    }

    return SeedData.defaultDeadlines;
  }

  // ─── JONOBONDHU BACKEND AI & LIVE RESULT ENDPOINTS ────────────────────────

  /// Calls the official backend Jonobondhu AI engine (/api/chat/jonobondhu).
  /// Returns a record of `reply` text and optional `navCard` payload.
  static Future<({String reply, Map<String, dynamic>? navCard})?> chatJonobondhu({
    required String message,
    required bool isBn,
    List<({bool isUser, String text})>? history,
  }) async {
    try {
      final payload = <String, dynamic>{
        'message': message,
        'lang': isBn ? 'bn' : 'en',
      };
      if (history != null && history.isNotEmpty) {
        // Send up to last 12 turns for context memory
        final recentHistory =
            history.length > 12 ? history.sublist(history.length - 12) : history;
        payload['history'] = recentHistory
            .map((m) => {
                  'isUser': m.isUser,
                  'text': m.text,
                })
            .toList();
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/chat/jonobondhu'),
            headers: defaultHeaders,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        final reply = json['reply']?.toString().trim() ?? '';
        final navCard = json['navCard'] != null
            ? Map<String, dynamic>.from(json['navCard'])
            : null;
        if (reply.isNotEmpty || navCard != null) {
          return (reply: reply, navCard: navCard);
        }
      }
    } catch (e) {
      debugPrint('ApiService.chatJonobondhu error: $e');
    }
    return null;
  }

  // ─── EXAM RESULT APIs ──────────────────────────────────────────────────────

  /// Scans student admit card using backend OCR pipeline (/api/result/scan-admit-card)
  static Future<
          ({bool success, AdmitCardScanResult? scanResult, String? error})>
      scanAdmitCard({
    required String imageBase64,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/result/scan-admit-card'),
            headers: defaultHeaders,
            body: jsonEncode({'imageBase64': imageBase64}),
          )
          .timeout(const Duration(seconds: 30));

      final json = jsonDecode(response.body);
      if (response.statusCode == 200 && json is Map<String, dynamic>) {
        final parsed = AdmitCardScanResult.fromJson(json);
        return (success: true, scanResult: parsed, error: null);
      }
      return (
        success: false,
        scanResult: null,
        error: json is Map
            ? json['error']?.toString() ??
                'অ্যাডমিট কার্ড স্ক্যান ব্যর্থ হয়েছে'
            : 'অ্যাডমিট কার্ড স্ক্যান ব্যর্থ হয়েছে'
      );
    } catch (e) {
      return (
        success: false,
        scanResult: null,
        error: 'শিক্ষা বোর্ড সার্ভারের সাথে সংযোগ করা যায়নি ($e)'
      );
    }
  }

  /// Initializes live Board session for exam results (/api/result/hsc/init)
  static Future<({bool success, CaptchaSession? session, String? error})>
      fetchHscInit({
    required AdmitCardFields fields,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/result/hsc/init'),
            headers: defaultHeaders,
            body: jsonEncode(fields.toJson()),
          )
          .timeout(const Duration(seconds: 30));

      final json = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          json is Map<String, dynamic> &&
          json['sessionId'] != null) {
        final session = CaptchaSession.fromJson(json);
        return (success: true, session: session, error: null);
      }
      return (
        success: false,
        session: null,
        error: json is Map
            ? json['error']?.toString() ?? 'ক্যাপচা সেশন শুরু করা যায়নি'
            : 'ক্যাপচা সেশন শুরু করা যায়নি'
      );
    } catch (e) {
      return (
        success: false,
        session: null,
        error: 'শিক্ষা বোর্ড সার্ভারের সাথে সংযোগ বিচ্ছিন্ন ($e)'
      );
    }
  }

  /// Fetches final result using solved CAPTCHA (/api/result/hsc/fetch)
  static Future<({bool success, HscResult? result, String? error})>
      fetchHscResult({
    required String sessionId,
    required String captchaAnswer,
    AdmitCardFields? fields,
  }) async {
    try {
      final body = <String, dynamic>{
        'sessionId': sessionId,
        'captchaAnswer': captchaAnswer,
        if (fields?.roll != null) 'roll': fields!.roll,
        if (fields?.registration != null) 'registration': fields!.registration,
        if (fields?.board != null) 'board': fields!.board,
        if (fields?.examYear != null) 'examYear': fields!.examYear,
        if (fields?.examType != null) 'examType': fields!.examType,
      };

      final response = await http
          .post(
            Uri.parse('$baseUrl/result/hsc/fetch'),
            headers: defaultHeaders,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

      final json = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          json is Map<String, dynamic> &&
          json['result'] != null) {
        final res =
            HscResult.fromJson(Map<String, dynamic>.from(json['result']));
        return (success: true, result: res, error: null);
      }
      return (
        success: false,
        result: null,
        error: json is Map
            ? json['error']?.toString() ?? 'ফলাফল পাওয়া যায়নি'
            : 'ফলাফল পাওয়া যায়নি'
      );
    } catch (e) {
      return (
        success: false,
        result: null,
        error: 'ফলাফল লোড করতে সমস্যা হয়েছে ($e)'
      );
    }
  }

  /// Parses copied result sheet text or HTML table (/api/result/parse-sheet)
  static Future<({bool success, HscResult? result, String? error})>
      parseResultSheet({
    required String content,
    AdmitCardFields? fields,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/result/parse-sheet'),
            headers: defaultHeaders,
            body: jsonEncode({
              'content': content,
              if (fields != null) 'fields': fields.toJson(),
            }),
          )
          .timeout(const Duration(seconds: 20));

      final json = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          json is Map<String, dynamic> &&
          json['result'] != null) {
        final res =
            HscResult.fromJson(Map<String, dynamic>.from(json['result']));
        return (success: true, result: res, error: null);
      }
      return (
        success: false,
        result: null,
        error: json is Map
            ? json['error']?.toString() ?? 'রেজাল্ট শিট পার্স করা যায়নি'
            : 'রেজাল্ট শিট পার্স করা যায়নি'
      );
    } catch (e) {
      return (
        success: false,
        result: null,
        error: 'রেজাল্ট শিট পার্স ব্যর্থ হয়েছে ($e)'
      );
    }
  }
}
