import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../services/seed_data.dart';

class AuthProvider extends ChangeNotifier {
  UserProfile? _user;
  bool _isLoggedIn = false;
  bool _isLoading = false;
  String _citizenId = 'BD-USER-782';

  UserProfile? get user => _user;
  bool get isLoggedIn => _isLoggedIn;
  bool get isLoading => _isLoading;
  String get citizenId => _user?.citizenId ?? _citizenId;

  AuthProvider() {
    _initAuth();
  }

  Future<void> _initAuth() async {
    _user = await StorageService.getUser();
    _isLoggedIn = _user != null;
    if (_user != null) {
      _citizenId = _user!.citizenId;
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<({bool success, String? error})> login({
    required String identifier,
    String? password,
  }) async {
    _isLoading = true;
    notifyListeners();

    final result = await ApiService.loginUser(
      identifier: identifier,
      password: password,
    );

    if (result.success && result.user != null) {
      _user = result.user;
      _isLoggedIn = true;
      _citizenId = _user!.citizenId;
      _isLoading = false;
      notifyListeners();
      return (success: true, error: null);
    } else {
      _isLoading = false;
      notifyListeners();
      return (success: false, error: result.error);
    }
  }

  Future<({bool success, String? error})> register({
    required String fullName,
    required String phone,
    String? email,
    String? password,
  }) async {
    _isLoading = true;
    notifyListeners();

    final result = await ApiService.registerUser(
      fullName: fullName,
      phone: phone,
      email: email,
      password: password,
    );

    if (result.success && result.user != null) {
      _user = result.user;
      _isLoggedIn = true;
      _citizenId = _user!.citizenId;
      _isLoading = false;
      notifyListeners();
      return (success: true, error: null);
    } else {
      _isLoading = false;
      notifyListeners();
      return (success: false, error: result.error);
    }
  }

  Future<void> loginWithCitizenProfile(UserProfile profile) async {
    await StorageService.saveUser(profile);
    if (profile.nid != null && profile.nid!.trim().isNotEmpty) {
      await StorageService.saveNidAccount(profile.nid!, profile);
    }
    _user = profile;
    _isLoggedIn = true;
    _citizenId = profile.citizenId;
    _isLoading = false;
    notifyListeners();
  }

  static int deterministicIdForNid(String cleanNid) {
    var hash = 0x811c9dc5;
    for (final unit in cleanNid.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    // Keep outside small seeded IDs (1..999) and within 32-bit signed Postgres INT
    return 100000 + (hash % 1999000000);
  }

  /// Resolves a login via NID (OCR scan or manual NID) consistently across logouts:
  /// 1. Checks persistent local NID -> UserProfile cache (survives logout).
  /// 2. Calls backend /api/auth/login with the saved phone (if previously linked) or cleanNid.
  /// 3. Falls back to the cached account or deterministic NID-derived ID if offline.
  Future<UserProfile> resolveNidLogin({
    required String nid,
    String? fullName,
    String? district,
    Future<({bool success, UserProfile? user, String? error})> Function({
      required String identifier,
      String? password,
    })? loginFn,
  }) async {
    final cleanNid = StorageService.normalizeNidKey(nid);
    final cached = await StorageService.getNidAccount(cleanNid);

    final loginIdentifier =
        (cached != null && cached.phone.trim().isNotEmpty)
            ? cached.phone.trim()
            : cleanNid;

    final caller = loginFn ?? ApiService.loginUser;
    final res = await caller(identifier: loginIdentifier);

    final trimmedName = fullName?.trim() ?? '';
    bool isGenericName(String? v) =>
        v == null || v.trim().isEmpty || v.trim() == 'নাগরিক' || v.trim() == 'Citizen';

    late final UserProfile resolved;
    if (res.success && res.user != null) {
      final serverUser = res.user!;
      final bestName = !isGenericName(trimmedName)
          ? trimmedName
          : (!isGenericName(cached?.fullName)
              ? cached!.fullName
              : serverUser.fullName);

      final preferredCitizenId =
          (cached != null && cached.citizenId.isNotEmpty)
              ? cached.citizenId
              : (serverUser.citizenId.isNotEmpty
                  ? serverUser.citizenId
                  : 'NID-$cleanNid');

      resolved = serverUser.copyWith(
        fullName: bestName,
        citizenId: preferredCitizenId,
        nid: cleanNid,
        district: district ?? cached?.district ?? serverUser.district,
      );
    } else if (cached != null) {
      final bestName = !isGenericName(trimmedName) ? trimmedName : cached.fullName;
      resolved = cached.copyWith(
        fullName: bestName,
        nid: cleanNid,
        district: district ?? cached.district,
      );
    } else {
      final phone =
          '017${cleanNid.length >= 8 ? cleanNid.substring(cleanNid.length - 8) : "12345678"}';
      resolved = UserProfile(
        id: deterministicIdForNid(cleanNid),
        fullName: !isGenericName(trimmedName) ? trimmedName : 'নাগরিক',
        phone: phone,
        email: null,
        citizenId: 'NID-$cleanNid',
        nid: cleanNid,
        district: district,
      );
    }

    await loginWithCitizenProfile(resolved);
    return resolved;
  }

  Future<void> loginAsDemoCitizen() async {
    final demo = SeedData.demoUser;
    await StorageService.saveUser(demo);
    _user = demo;
    _isLoggedIn = true;
    _citizenId = demo.citizenId;
    notifyListeners();
  }

  Future<void> logout() async {
    await StorageService.clearUser();
    _user = null;
    _isLoggedIn = false;
    notifyListeners();
  }

  Future<void> updateProfile({
    required String fullName,
    String? email,
    String? district,
    String? nid,
    String? occupation,
  }) async {
    if (_user != null) {
      final updated = _user!.copyWith(
        fullName: fullName,
        email: email,
        district: district,
        nid: nid,
        occupation: occupation,
      );
      await StorageService.saveUser(updated);
      if (updated.nid != null && updated.nid!.trim().isNotEmpty) {
        await StorageService.saveNidAccount(updated.nid!, updated);
      }
      _user = updated;
      notifyListeners();
    }
  }
}
