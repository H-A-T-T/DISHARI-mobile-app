import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobileapp/config/env.dart';
import 'package:mobileapp/widgets/common/jonobondhu_chat_overlay.dart';

void main() {
  group('Task A3: Secrets and Config Tests', () {
    test('EnvConfig does not rely on bundled .env and provides sensible defaults', () {
      expect(EnvConfig.apiBaseUrl, isNotEmpty);
      expect(EnvConfig.geminiModels, contains('gemini-2.5-flash'));
      expect(EnvConfig.geminiModels, contains('gemini-2.0-flash'));
      expect(EnvConfig.geminiModels, contains('gemini-1.5-flash'));
    });
  });

  group('Task A3: NavCard & ChatMessage Tests', () {
    test('ChatMessage serializes and deserializes navCard payload correctly', () {
      final navCardJson = {
        'titleBn': 'স্মার্ট এনআইডি সেবা',
        'titleEn': 'Smart NID Services',
        'url': '/services/nid-correction',
        'breadcrumbBn': 'নাগরিক সেবা > এনআইডি',
        'breadcrumbEn': 'Civil Services > NID',
      };

      final msg = ChatMessage(
        id: 'ai-test-1',
        isUser: false,
        text: 'আপনার জন্য প্রস্তাবিত পেজ:',
        time: '12:00',
        navCard: navCardJson,
      );

      final serialized = msg.toJson();
      expect(serialized['navCard'], isNotNull);
      expect(serialized['navCard']['titleBn'], 'স্মার্ট এনআইডি সেবা');

      final deserialized = ChatMessage.fromJson(serialized);
      expect(deserialized.navCard, isNotNull);
      expect(deserialized.navCard!['titleEn'], 'Smart NID Services');
      expect(deserialized.navCard!['url'], '/services/nid-correction');
    });

    testWidgets('Renders navCard widget when present in buildAiMessageContent',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return JonobondhuChatOverlay.buildAiMessageContent(
                  context,
                  'পাসপোর্ট সংক্রান্ত তথ্যের জন্য নিচের পেজে যান:',
                  '12:30',
                  isBn: true,
                  navCard: const {
                    'titleBn': 'ই-পাসপোর্ট আবেদন',
                    'titleEn': 'E-Passport Application',
                    'url': '/services/passport',
                    'breadcrumbBn': 'নাগরিক সেবা > পাসপোর্ট',
                    'breadcrumbEn': 'Civic Services > Passport',
                  },
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('পাসপোর্ট সংক্রান্ত তথ্যের জন্য নিচের পেজে যান:'), findsOneWidget);
      expect(find.text('ই-পাসপোর্ট আবেদন'), findsOneWidget);
      expect(find.text('নাগরিক সেবা > পাসপোর্ট'), findsOneWidget);
      expect(find.text('পেজ খুলুন'), findsOneWidget);
      expect(find.text('সরাসরি প্রবেশ'), findsOneWidget);
    });

    testWidgets('handleNavCardTap routes to Locker tab on /dashboard?tab=locker and /locker',
        (tester) async {
      int? switchedTab;
      JonobondhuChatOverlay.globalNavigateTab = (tab) {
        switchedTab = tab;
      };

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: JonobondhuChatOverlay.navigatorKey,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    JonobondhuChatOverlay.handleNavCardTap(
                        context, '/dashboard?tab=locker');
                  },
                  child: const Text('Open Locker Tab'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Locker Tab'));
      await tester.pumpAndSettle();
      expect(switchedTab, 2);

      // Also test legacy /locker
      switchedTab = null;
      JonobondhuChatOverlay.handleNavCardTap(
          JonobondhuChatOverlay.navigatorKey.currentContext!, '/locker');
      expect(switchedTab, 2);
    });

    testWidgets('handleNavCardTap safely ignores unknown URLs without crashing',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: JonobondhuChatOverlay.navigatorKey,
          home: const Scaffold(
            body: Text('Home Page'),
          ),
        ),
      );

      final ctx = JonobondhuChatOverlay.navigatorKey.currentContext!;
      // Should not throw exception
      expect(
        () => JonobondhuChatOverlay.handleNavCardTap(ctx, '/unknown/random/page'),
        returnsNormally,
      );
      expect(
        () => JonobondhuChatOverlay.handleNavCardTap(ctx, ''),
        returnsNormally,
      );
    });
  });
}
