import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobileapp/models/exam_result.dart';
import 'package:mobileapp/widgets/chat/field_collection_form.dart';
import 'package:mobileapp/widgets/chat/captcha_card.dart';
import 'package:mobileapp/widgets/chat/result_card.dart';

void main() {
  group('Exam Result Flow Models', () {
    test('AdmitCardFields serialization and copyWith', () {
      const fields = AdmitCardFields(
        examType: 'hsc',
        examYear: '2024',
        board: 'dhaka',
        roll: '123456',
        registration: '654321',
      );

      final json = fields.toJson();
      expect(json['examType'], 'hsc');
      expect(json['examYear'], '2024');
      expect(json['board'], 'dhaka');
      expect(json['roll'], '123456');
      expect(json['registration'], '654321');

      final fromJson = AdmitCardFields.fromJson(json);
      expect(fromJson.roll, '123456');
      expect(fromJson.isComplete, isTrue);

      final updated = fromJson.copyWith(roll: '999999');
      expect(updated.roll, '999999');
      expect(updated.registration, '654321');
    });

    test('HscResult fromJson and GPA parsing', () {
      final json = {
        'name': 'Rahim Uddin',
        'roll': '123456',
        'reg': '654321',
        'board': 'Dhaka',
        'exam': 'HSC',
        'year': '2024',
        'group': 'Science',
        'gpa': '5.00',
        'status': 'PASSED',
        'subjects': [
          {
            'code': '101',
            'name': 'Bangla',
            'grade': 'A+',
            'gpa': '5.0',
            'marks': '85'
          },
          {
            'code': '107',
            'name': 'English',
            'grade': 'A',
            'gpa': '4.0',
            'marks': '75'
          }
        ]
      };

      final result = HscResult.fromJson(json);
      expect(result.name, 'Rahim Uddin');
      expect(result.gpa, 5.00);
      expect(result.status, 'passed');
      expect(result.isPassed, isTrue);
      expect(result.subjects.length, 2);
      expect(result.subjects[0].name, 'Bangla');
      expect(result.subjects[0].grade, 'A+');
    });
  });

  group('FieldCollectionForm Widget', () {
    testWidgets('renders confirmed fields and missing inputs', (tester) async {
      const scanResult = AdmitCardScanResult(
        found: AdmitCardFields(
          examType: 'hsc',
          examYear: '2024',
          board: 'dhaka',
          roll: '123456',
          registration: null, // missing reg
        ),
        missing: ['registration'],
        readyToFetch: false,
      );

      AdmitCardFields? submitted;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FieldCollectionForm(
                scanResult: scanResult,
                isBn: true,
                onSubmit: (f) => submitted = f,
              ),
            ),
          ),
        ),
      );

      // Check badge rendered
      expect(find.text('রোল: 123456'), findsOneWidget);

      // Check registration text field is present
      final regInput = find.widgetWithText(TextFormField, 'রেজিস্ট্রেশন নম্বর *');
      expect(regInput, findsOneWidget);

      await tester.enterText(regInput, '987654');
      await tester.pump();

      // Tap submit button
      final submitBtn = find.byType(ElevatedButton);
      expect(submitBtn, findsOneWidget);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.registration, '987654');
      expect(submitted!.roll, '123456');
    });
  });

  group('CaptchaCard Widget', () {
    testWidgets('renders captcha image, inputs value and submits', (tester) async {
      // 1x1 transparent PNG base64
      const dummyPngBase64 =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

      const session = CaptchaSession(
        sessionId: 'test-session-123',
        captchaImage: dummyPngBase64,
        confirmedFields: AdmitCardFields(
          examType: 'hsc',
          examYear: '2024',
          board: 'dhaka',
          roll: '123456',
          registration: '654321',
        ),
      );

      String? submittedCaptcha;
      bool refreshed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptchaCard(
                session: session,
                isBn: true,
                onSubmit: (val) => submittedCaptcha = val,
                onRefresh: () => refreshed = true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);

      // Enter captcha
      final input = find.byType(TextField);
      expect(input, findsOneWidget);
      await tester.enterText(input, '12');
      await tester.pump();

      // Submit
      final submitBtn = find.text('ফলাফল দেখুন');
      expect(submitBtn, findsOneWidget);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(submittedCaptcha, '12');

      // Refresh button
      final refreshBtn = find.byIcon(Icons.refresh_rounded);
      expect(refreshBtn, findsOneWidget);
      await tester.tap(refreshBtn);
      await tester.pump();

      expect(refreshed, isTrue);
    });
  });

  group('ResultCard Widget', () {
    testWidgets('renders GPA, status badge and subjects table', (tester) async {
      const hscResult = HscResult(
        studentName: 'Fatima Begum',
        roll: '204561',
        registration: '1512345678',
        fatherName: 'Kalam',
        motherName: 'Salma',
        board: 'Dhaka',
        examType: 'HSC',
        examYear: '2024',
        group: 'Science',
        gpa: 5.00,
        grade: 'A+',
        resultStatus: 'passed',
        subjects: [
          SubjectResult(code: '174', name: 'Physics', grade: 'A+', gpa: 5.0),
          SubjectResult(code: '176', name: 'Chemistry', grade: 'A+', gpa: 5.0),
        ],
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ResultCard(
                result: hscResult,
                isBn: true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Fatima Begum'), findsOneWidget);
      expect(find.text('Physics'), findsOneWidget);
      expect(find.text('Chemistry'), findsOneWidget);
      expect(find.textContaining('5.00'), findsWidgets);
      expect(find.text('পাস'), findsOneWidget);
    });
  });
}
