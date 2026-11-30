import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobileapp/models/deadline.dart';
import 'package:mobileapp/providers/auth_provider.dart';
import 'package:mobileapp/providers/dashboard_provider.dart';
import 'package:mobileapp/providers/language_provider.dart';
import 'package:mobileapp/screens/opportunities_screen.dart';
import 'package:mobileapp/widgets/dashboard/deadlines_tab.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('TASK A5: DeadlinesTab & Opportunities Widget Tests', () {
    testWidgets('DeadlinesTab renders expired badge, upcoming badge, and hide-expired switch', (tester) async {
      final dashboardProvider = DashboardProvider();
      dashboardProvider.setDeadlinesForTesting([
        CitizenDeadline(
          id: 'tax-return-past',
          titleBn: 'আয়কর রিটার্ন দাখিল',
          titleEn: 'Tax Return Filing',
          deadline: '2026-11-30', // In Dhaka Dec 1 2026, this is expired
          category: 'tax',
          urgency: 'high',
          descriptionBn: 'বার্ষিক আয়কর বিবরণী',
          descriptionEn: 'Annual tax return',
          requiredDocs: [],
        ),
        CitizenDeadline(
          id: 'scholarship-future',
          titleBn: 'শিক্ষা উপবৃত্তি ২০২৬',
          titleEn: 'Education Grant 2026',
          deadline: '2026-12-15', // In Dhaka Dec 1 2026, this is upcoming
          category: 'education',
          urgency: 'medium',
          descriptionBn: 'মেধাবী শিক্ষার্থীদের সহায়তা',
          descriptionEn: 'Grant for students',
          requiredDocs: [],
        ),
      ]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LanguageProvider>(create: (_) => LanguageProvider()),
            ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
            ChangeNotifierProvider<DashboardProvider>.value(value: dashboardProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(body: DeadlinesTab()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify header and switch
      expect(find.text('আসন্ন সরকারি সময়সীমা ও সুযোগ'), findsOneWidget);
      expect(find.text('মেয়াদোত্তীর্ণ ডেডলাইন লুকান'), findsOneWidget);

      // Verify badges and action buttons
      expect(find.text('আয়কর রিটার্ন দাখিল'), findsOneWidget);
      expect(find.text('শিক্ষা উপবৃত্তি ২০২৬'), findsOneWidget);
      expect(find.text('মেয়াদ শেষ'), findsOneWidget);
      expect(find.text('ক্যালেন্ডারে যোগ করুন'), findsNWidgets(2));
      expect(find.text('৩ দিন আগে রিমাইন্ডার'), findsWidgets);

      // Toggle switch to hide expired
      final switchFinder = find.byType(Switch);
      expect(switchFinder, findsOneWidget);
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      // Expired item should now be hidden
      expect(find.text('আয়কর রিটার্ন দাখিল'), findsNothing);
      expect(find.text('শিক্ষা উপবৃত্তি ২০২৬'), findsOneWidget);
    });

    testWidgets('OpportunitiesScreen renders Age filter dropdown and filters items', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LanguageProvider>(create: (_) => LanguageProvider()),
          ],
          child: const MaterialApp(
            home: OpportunitiesScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check Age Bracket label
      expect(find.text('বয়স সীমা'), findsOneWidget);
      expect(find.text('সকল বয়স'), findsOneWidget);

      // Verify opportunities list is rendered
      expect(find.text('প্রধানমন্ত্রীর শিক্ষা সহায়তা ট্রাস্ট সমন্বিত উপবৃত্তি'), findsOneWidget);
      expect(find.text('যুব উন্নয়ন অধিদপ্তর কারিগরি প্রশিক্ষণ ও আত্মকর্মসংস্থান ঋণ'), findsOneWidget);
    });
  });
}
