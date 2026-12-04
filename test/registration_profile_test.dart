import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobileapp/models/user_profile.dart';
import 'package:mobileapp/providers/auth_provider.dart';
import 'package:mobileapp/providers/dashboard_provider.dart';
import 'package:mobileapp/providers/language_provider.dart';
import 'package:mobileapp/screens/register_screen.dart';
import 'package:mobileapp/services/storage_service.dart';
import 'package:mobileapp/utils/validation_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Task A4: Validation Helpers Tests', () {
    test('BD phone validation accepts 01XXXXXXXXX and +8801XXXXXXXXX', () {
      // Valid cases
      expect(ValidationUtils.validateBdPhone('01712345678'), isNull);
      expect(ValidationUtils.validateBdPhone('+8801712345678'), isNull);
      expect(ValidationUtils.validateBdPhone('8801812345678'), isNull);
      expect(ValidationUtils.validateBdPhone('01912-345678'), isNull);
      expect(ValidationUtils.validateBdPhone('  01312345678  '), isNull);

      // Bengali numerals
      expect(ValidationUtils.validateBdPhone('০১৭১২৩৪৫৬৭৮'), isNull);

      // Normalization
      expect(ValidationUtils.normalizeBdPhone('+8801712345678'), '01712345678');
      expect(ValidationUtils.normalizeBdPhone('০১৭১২৩৪৫৬৭৮'), '01712345678');

      // Invalid cases
      expect(ValidationUtils.validateBdPhone(''), isNotNull);
      expect(ValidationUtils.validateBdPhone('01212345678'), isNotNull); // invalid operator 012
      expect(ValidationUtils.validateBdPhone('0171234567'), isNotNull); // 10 digits
      expect(ValidationUtils.validateBdPhone('017123456789'), isNotNull); // 12 digits
      expect(ValidationUtils.validateBdPhone('abcdefghijk'), isNotNull);
    });

    test('NID length validation requires 10, 13, or 17 digits', () {
      // Valid lengths
      expect(ValidationUtils.validateNid('1234567890'), isNull); // 10 digits (Smart NID)
      expect(ValidationUtils.validateNid('1234567890123'), isNull); // 13 digits (Old NID)
      expect(ValidationUtils.validateNid('19901234567890123'), isNull); // 17 digits (Birth year + Old NID)

      // Bengali numerals
      expect(ValidationUtils.validateNid('১২৩৪৫৬৭৮৯০'), isNull);

      // Invalid cases
      expect(ValidationUtils.validateNid(''), isNotNull);
      expect(ValidationUtils.validateNid('123456789'), isNotNull); // 9 digits
      expect(ValidationUtils.validateNid('12345678901'), isNotNull); // 11 digits
      expect(ValidationUtils.validateNid('123456789012'), isNotNull); // 12 digits
      expect(ValidationUtils.validateNid('12345678901234'), isNotNull); // 14 digits
      expect(ValidationUtils.validateNid('1234567890abcde'), isNotNull);
    });

    test('Password length rule matches web (at least 6 characters)', () {
      expect(ValidationUtils.validatePassword('123456'), isNull);
      expect(ValidationUtils.validatePassword('mySecurePassword'), isNull);

      expect(ValidationUtils.validatePassword(''), isNotNull);
      expect(ValidationUtils.validatePassword('12345'), isNotNull);
      expect(ValidationUtils.validatePassword('abc'), isNotNull);
    });

    test('Password confirmation matches', () {
      expect(ValidationUtils.validatePasswordMatch('password123', 'password123'), isNull);
      expect(ValidationUtils.validatePasswordMatch('password123', 'different'), isNotNull);
      expect(ValidationUtils.validatePasswordMatch('password123', ''), isNotNull);
    });

    test('Email format validation', () {
      expect(ValidationUtils.validateEmail('citizen@dishari.bd'), isNull);
      expect(ValidationUtils.validateEmail('test.user+tag@domain.com'), isNull);

      // Optional email allows empty
      expect(ValidationUtils.validateEmail('', isOptional: true), isNull);
      expect(ValidationUtils.validateEmail(null, isOptional: true), isNull);

      // Required email rejects empty
      expect(ValidationUtils.validateEmail(''), isNotNull);

      // Invalid formats
      expect(ValidationUtils.validateEmail('invalid-email'), isNotNull);
      expect(ValidationUtils.validateEmail('citizen@'), isNotNull);
      expect(ValidationUtils.validateEmail('@domain.com'), isNotNull);
    });
  });

  group('Task A4: UserProfile and AuthProvider Tests', () {
    setUp(() async {
      await StorageService.clearUser();
    });

    tearDown(() async {
      await StorageService.clearUser();
    });

    test('UserProfile copyWith preserves and updates district, nid, occupation', () {
      final profile = UserProfile(
        id: 101,
        fullName: 'Test Citizen',
        phone: '01711111111',
        email: 'test@dishari.bd',
        citizenId: 'BD-USER-101',
      );

      final updated = profile.copyWith(
        district: 'চট্টগ্রাম (Chattogram)',
        nid: '1234567890',
        occupation: 'ব্যবসায়ী / পেশাজীবী',
      );

      expect(updated.district, 'চট্টগ্রাম (Chattogram)');
      expect(updated.nid, '1234567890');
      expect(updated.occupation, 'ব্যবসায়ী / পেশাজীবী');
      expect(updated.fullName, 'Test Citizen');

      final json = updated.toJson();
      expect(json['district'], 'চট্টগ্রাম (Chattogram)');
      expect(json['nid'], '1234567890');

      final fromJson = UserProfile.fromJson(json);
      expect(fromJson.district, 'চট্টগ্রাম (Chattogram)');
      expect(fromJson.nid, '1234567890');
    });

    test('AuthProvider updateProfile persists local updates without crashing', () async {
      final auth = AuthProvider();

      // Seed initial logged-in user
      final initialUser = UserProfile(
        id: 102,
        fullName: 'Original Name',
        phone: '01822222222',
        email: 'original@dishari.bd',
        citizenId: 'BD-USER-102',
      );
      await auth.loginWithCitizenProfile(initialUser);

      expect(auth.isLoggedIn, isTrue);
      expect(auth.user?.fullName, 'Original Name');

      // Update editable profile details
      await auth.updateProfile(
        fullName: 'Updated Name',
        email: 'updated@dishari.bd',
        district: 'রাজশাহী (Rajshahi)',
        nid: '19901234567890123',
      );

      expect(auth.user?.fullName, 'Updated Name');
      expect(auth.user?.email, 'updated@dishari.bd');
      expect(auth.user?.district, 'রাজশাহী (Rajshahi)');
      expect(auth.user?.nid, '19901234567890123');

      // Verify persisted in StorageService
      final persisted = await StorageService.getUser();
      expect(persisted, isNotNull);
      expect(persisted!.fullName, 'Updated Name');
      expect(persisted.district, 'রাজশাহী (Rajshahi)');
    });
  });

  group('Task A4: RegisterScreen Mode Toggling & UI Tests', () {
    testWidgets('RegisterScreen renders all 3 registration modes and toggles fields',
        (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => DashboardProvider()),
          ],
          child: const MaterialApp(
            home: RegisterScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify mode tabs exist
      expect(find.text('এনআইডি স্ক্যান'), findsOneWidget);
      expect(find.text('ম্যানুয়াল এনআইডি'), findsOneWidget);
      expect(find.text('ফোন / ইমেইল'), findsOneWidget);

      // Default mode is NID Scan: photo scan card visible
      expect(find.text('স্মার্ট এনআইডি স্ক্যান করুন'), findsOneWidget);

      // Switch to Manual NID mode
      await tester.tap(find.text('ম্যানুয়াল এনআইডি'));
      await tester.pumpAndSettle();

      expect(find.text('জাতীয় পরিচয়পত্র (NID) নম্বর'), findsOneWidget);
      expect(find.text('স্মার্ট এনআইডি স্ক্যান করুন'), findsNothing);

      // Switch to Phone / Email mode
      await tester.tap(find.text('ফোন / ইমেইল'));
      await tester.pumpAndSettle();

      expect(find.text('জাতীয় পরিচয়পত্র (NID) নম্বর'), findsNothing);
      expect(find.text('স্মার্ট এনআইডি স্ক্যান করুন'), findsNothing);
      expect(find.text('মোবাইল নম্বর'), findsOneWidget);
    });
  });

  group('Persistent NID Login Resolution Tests', () {
    test('Repeat NID login after logout preserves the same user id and citizenId', () async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthProvider();

      // Simulate backend returning user id 42 for NID 1995123456789
      Future<({bool success, UserProfile? user, String? error})> mockBackendLogin({
        required String identifier,
        String? password,
      }) async {
        return (
          success: true,
          user: UserProfile(
            id: 42,
            fullName: 'নাগরিক',
            phone: identifier,
            citizenId: 'BD-USER-482',
          ),
          error: null,
        );
      }

      // First scan/login with NID
      final firstLogin = await auth.resolveNidLogin(
        nid: '1995123456789',
        fullName: 'রহিম উদ্দিন',
        loginFn: mockBackendLogin,
      );
      expect(firstLogin.id, 42);
      expect(firstLogin.citizenId, 'BD-USER-482');
      expect(firstLogin.fullName, 'রহিম উদ্দিন');
      expect(firstLogin.nid, '1995123456789');

      // Logout
      await auth.logout();
      expect(auth.isLoggedIn, isFalse);

      // Re-login with same NID (in Bengali numerals) even if backend is offline
      Future<({bool success, UserProfile? user, String? error})> offlineLogin({
        required String identifier,
        String? password,
      }) async {
        return (success: false, user: null, error: 'Offline');
      }

      final secondLogin = await auth.resolveNidLogin(
        nid: '১৯৯৫১২৩৪৫৬৭৮৯',
        loginFn: offlineLogin,
      );
      expect(secondLogin.id, 42);
      expect(secondLogin.citizenId, 'BD-USER-482');
      expect(secondLogin.fullName, 'রহিম উদ্দিন');
      expect(secondLogin.nid, '1995123456789');
    });

    test('Phone registration linked with NID resolves to same account on NID login', () async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthProvider();

      final registeredUser = UserProfile(
        id: 88,
        fullName: 'তানভীর আহমেদ',
        phone: '01798765432',
        email: 'tanvir@dishari.bd',
        citizenId: 'BD-USER-888',
      );
      await auth.loginWithCitizenProfile(registeredUser);
      await auth.updateProfile(
        fullName: registeredUser.fullName,
        email: registeredUser.email,
        nid: '19981234567890123',
      );

      await auth.logout();

      String? capturedIdentifier;
      Future<({bool success, UserProfile? user, String? error})> mockBackendLogin({
        required String identifier,
        String? password,
      }) async {
        capturedIdentifier = identifier;
        return (success: true, user: registeredUser, error: null);
      }

      final relogin = await auth.resolveNidLogin(
        nid: '19981234567890123',
        loginFn: mockBackendLogin,
      );

      // Should query backend with the linked phone number, not create a duplicate user
      expect(capturedIdentifier, '01798765432');
      expect(relogin.id, 88);
      expect(relogin.citizenId, 'BD-USER-888');
      expect(relogin.phone, '01798765432');
    });

    test('Offline deterministic NID ID is identical across calls and never timestamp-based', () async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthProvider();

      Future<({bool success, UserProfile? user, String? error})> offlineLogin({
        required String identifier,
        String? password,
      }) async {
        return (success: false, user: null, error: 'Offline');
      }

      final u1 = await auth.resolveNidLogin(nid: '1990123456', loginFn: offlineLogin);
      // Clear even the NID cache to prove the offline fallback itself is deterministic
      SharedPreferences.setMockInitialValues({});
      final u2 = await auth.resolveNidLogin(nid: '1990123456', loginFn: offlineLogin);

      expect(u1.id, u2.id);
      expect(u1.citizenId, u2.citizenId);
      expect(u1.citizenId, 'NID-1990123456');
    });
  });
}
