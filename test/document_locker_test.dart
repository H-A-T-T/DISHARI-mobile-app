import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobileapp/models/document.dart';
import 'package:mobileapp/providers/auth_provider.dart';
import 'package:mobileapp/providers/dashboard_provider.dart';
import 'package:mobileapp/providers/language_provider.dart';
import 'package:mobileapp/screens/image_verification_screen.dart';
import 'package:mobileapp/services/n8n_service.dart';
import 'package:mobileapp/utils/document_cache.dart';
import 'package:mobileapp/widgets/dashboard/document_locker_tab.dart';
import 'package:mobileapp/widgets/dashboard/document_viewer_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    DocumentCache.clear();
  });

  group('TASK A6: DocumentCache & Vault Export Tests', () {
    test('Decodes base64 lazily and caches Uint8List by id', () {
      const sampleString = 'DishariVaultTestData123';
      final base64String = base64Encode(utf8.encode(sampleString));

      final bytes1 = DocumentCache.getOrDecodeBytes(101, base64String);
      expect(bytes1, isNotNull);
      expect(utf8.decode(bytes1!), sampleString);

      // Subsequent call returns identical cached instance
      final bytes2 = DocumentCache.getOrDecodeBytes(101, base64String);
      expect(identical(bytes1, bytes2), isTrue);

      // Evict cleans up cache
      DocumentCache.evict(101);
      final bytes3 = DocumentCache.getOrDecodeBytes(101, base64String);
      expect(bytes3, isNotNull);
      expect(identical(bytes1, bytes3), isFalse);
    });

    test('Identifies PDF documents via mimeType, extension, or magic bytes', () {
      final pdfDoc1 = CitizenDocument(
        id: 1,
        userId: 1,
        docType: 'other',
        fileName: 'certificate.pdf',
        fileSize: 1024,
        mimeType: 'application/pdf',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
      );
      expect(DocumentCache.isPdf(pdfDoc1), isTrue);

      final pdfMagicBase64 = base64Encode(utf8.encode('%PDF-1.4 sample content'));
      final pdfDoc2 = CitizenDocument(
        id: 2,
        userId: 1,
        docType: 'other',
        fileName: 'document',
        fileSize: 1024,
        mimeType: 'application/octet-stream',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
        fileData: pdfMagicBase64,
      );
      expect(DocumentCache.isPdf(pdfDoc2), isTrue);

      final imgDoc = CitizenDocument(
        id: 3,
        userId: 1,
        docType: 'nid_front',
        fileName: 'nid.jpg',
        fileSize: 1024,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
      );
      expect(DocumentCache.isPdf(imgDoc), isFalse);
    });

    test('Vault JSON export excludes file_data by default, includes with toggle', () {
      final doc = CitizenDocument(
        id: 99,
        userId: 1,
        docType: 'nid_front',
        fileName: 'smart_nid.jpg',
        fileSize: 2048,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-11-15T08:00:00Z',
        fileData: 'BASE64_RAW_DATA_SAMPLE',
        extractedMeta: {'nid_number': '19951234567890'},
      );

      final jsonDefault = DocumentCache.exportVaultJson([doc], includeFileData: false);
      final parsedDefault = jsonDecode(jsonDefault) as List;
      expect(parsedDefault.length, 1);
      final itemDefault = parsedDefault.first as Map<String, dynamic>;
      expect(itemDefault['id'], 99);
      expect(itemDefault['doc_type'], 'nid_front');
      expect(itemDefault['file_name'], 'smart_nid.jpg');
      expect(itemDefault['metadata']['nid_number'], '19951234567890');
      expect(itemDefault.containsKey('file_data'), isFalse);

      final jsonWithData = DocumentCache.exportVaultJson([doc], includeFileData: true);
      final parsedWithData = jsonDecode(jsonWithData) as List;
      final itemWithData = parsedWithData.first as Map<String, dynamic>;
      expect(itemWithData['file_data'], 'BASE64_RAW_DATA_SAMPLE');
    });
  });

  group('TASK A6: DocumentLockerTab Multi-Select & Delete-with-Undo Widget Tests', () {
    Widget createLockerTestWidget({
      required DashboardProvider dashboard,
      required AuthProvider auth,
    }) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<LanguageProvider>(create: (_) => LanguageProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
        ],
        child: const MaterialApp(
          home: Scaffold(body: DocumentLockerTab()),
        ),
      );
    }

    testWidgets('Long press enters multi-select mode and toggles selection', (tester) async {
      final auth = AuthProvider();
      await auth.loginAsDemoCitizen();

      final doc1 = CitizenDocument(
        id: 101,
        userId: 1,
        docType: 'nid_front',
        fileName: 'nid_front.jpg',
        fileSize: 1024,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
      );
      final doc2 = CitizenDocument(
        id: 102,
        userId: 1,
        docType: 'birth_certificate',
        fileName: 'birth_cert.jpg',
        fileSize: 1024,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
      );

      final dashboard = DashboardProvider();
      dashboard.setDocumentsForTesting([doc1, doc2]);

      await tester.pumpWidget(createLockerTestWidget(dashboard: dashboard, auth: auth));
      await tester.pumpAndSettle();

      // Initially not in multi-select mode
      expect(find.text('১টি নির্বাচিত'), findsNothing);

      // Long press on first document item
      await tester.longPress(find.text('nid_front.jpg'));
      await tester.pumpAndSettle();

      // Enters multi-select mode with 1 selected
      expect(find.text('১টি নির্বাচিত'), findsOneWidget);

      // Tap on second document item to add to selection
      await tester.tap(find.text('birth_cert.jpg'));
      await tester.pumpAndSettle();
      expect(find.text('২টি নির্বাচিত'), findsOneWidget);
    });

    testWidgets('Bulk delete removes items, shows Undo SnackBar, and restores without API call', (tester) async {
      final auth = AuthProvider();
      await auth.loginAsDemoCitizen();

      final doc1 = CitizenDocument(
        id: 201,
        userId: 1,
        docType: 'nid_front',
        fileName: 'my_nid_front.jpg',
        fileSize: 1024,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
      );
      final doc2 = CitizenDocument(
        id: 202,
        userId: 1,
        docType: 'trade_license',
        fileName: 'trade_license.jpg',
        fileSize: 1024,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
      );

      final dashboard = DashboardProvider();
      dashboard.setDocumentsForTesting([doc1, doc2]);

      await tester.pumpWidget(createLockerTestWidget(dashboard: dashboard, auth: auth));
      await tester.pumpAndSettle();

      // Enter multi-select by long-pressing
      await tester.longPress(find.text('my_nid_front.jpg'));
      await tester.pumpAndSettle();

      // Tap delete button in multi-select toolbar
      final deleteToolbarBtn = find.byTooltip('মুছে ফেলুন');
      expect(deleteToolbarBtn, findsOneWidget);
      await tester.tap(deleteToolbarBtn);
      await tester.pumpAndSettle();

      // Confirmation dialog appears
      expect(find.text('নির্বাচিত নথি মুছে ফেলতে চান?'), findsOneWidget);
      final confirmDeleteBtn = find.widgetWithText(ElevatedButton, 'মুছে ফেলুন');
      await tester.tap(confirmDeleteBtn);
      await tester.pumpAndSettle();

      // Item is removed from visible view immediately
      expect(find.text('my_nid_front.jpg'), findsNothing);
      expect(find.text('trade_license.jpg'), findsOneWidget);

      // Undo SnackBar is displayed
      expect(find.text('১টি নথি মুছে ফেলা হয়েছে'), findsOneWidget);
      expect(find.text('পূর্বাবস্থায় ফেরান'), findsOneWidget);

      // Tap Undo
      await tester.tap(find.text('পূর্বাবস্থায় ফেরান'));
      await tester.pumpAndSettle();

      // Document is restored back to the visible view
      expect(find.text('my_nid_front.jpg'), findsOneWidget);
      expect(find.text('trade_license.jpg'), findsOneWidget);
    });

    testWidgets('Full-screen document viewer displays image and rotate button', (tester) async {
      // 1x1 transparent PNG base64
      const sampleImageBase64 =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

      final doc = CitizenDocument(
        id: 301,
        userId: 1,
        docType: 'photo',
        fileName: 'passport_photo.png',
        fileSize: 100,
        mimeType: 'image/png',
        verified: true,
        uploadedAt: '2026-11-20T10:00:00Z',
        fileData: sampleImageBase64,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LanguageProvider>(create: (_) => LanguageProvider()),
          ],
          child: MaterialApp(
            home: DocumentViewerScreen(document: doc),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // InteractiveViewer is rendered
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.byTooltip('ঘোরান (Rotate 90°)'), findsOneWidget);
      expect(find.byTooltip('শেয়ার করুন'), findsOneWidget);

      // Tap rotate button
      await tester.tap(find.byTooltip('ঘোরান (Rotate 90°)'));
      await tester.pumpAndSettle();

      // Verify RotatedBox updated quarterTurns to 1
      final rotatedBox = tester.widget<RotatedBox>(find.byType(RotatedBox));
      expect(rotatedBox.quarterTurns, 1);
    });
  });

  group('Photo OCR Skip & Editable Document Caption Tests', () {
    test('CitizenDocument.getDisplayTitle prefers custom caption over default docType name', () {
      final docDefault = CitizenDocument(
        id: 401,
        userId: 1,
        docType: 'nid_front',
        fileName: 'nid.jpg',
        fileSize: 500,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-12-01T10:00:00Z',
      );
      expect(docDefault.getDisplayTitle(true), 'জাতীয় পরিচয়পত্র (সামনের অংশ)');
      expect(docDefault.getDisplayTitle(false), 'National ID (Front)');

      final docWithCaption = docDefault.copyWith(
        docType: 'photo',
        extractedMeta: {'caption': 'আমার স্টুডিও পাসপোর্ট ছবি'},
      );
      expect(docWithCaption.getDisplayTitle(true), 'আমার স্টুডিও পাসপোর্ট ছবি');
      expect(docWithCaption.getDisplayTitle(false), 'আমার স্টুডিও পাসপোর্ট ছবি');
    });

    test('N8nService.extractImageInfo skips OCR immediately when docType is photo', () async {
      final tempFile = File('${Directory.systemTemp.path}/test_passport_photo.jpg');
      await tempFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);

      try {
        final result = await N8nService.extractImageInfo(
          imageFile: tempFile,
          docType: 'photo',
        );
        expect(result['success'], isTrue);
        expect(result['skippedOcr'], isTrue);
        expect(result['source'], 'direct_photo');
        expect((result['data'] as Map)['doc_type'], 'photo');
      } finally {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      }
    });

    testWidgets('ImageVerificationScreen skips OCR in photo mode and allows editing caption', (tester) async {
      final tempFile = File('${Directory.systemTemp.path}/passport_photo_ui.png');
      final pngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      tempFile.writeAsBytesSync(pngBytes);

      addTearDown(() {
        if (tempFile.existsSync()) {
          tempFile.deleteSync();
        }
      });

      final dashboard = DashboardProvider();
      final auth = AuthProvider();
      await auth.loginAsDemoCitizen();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LanguageProvider>(create: (_) => LanguageProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
          ],
          child: MaterialApp(
            home: ImageVerificationScreen(
              initialImageFile: tempFile,
              initialDocType: 'photo',
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Photo mode UI without OCR spinner or NID Front default
      expect(find.text('ছবি সংরক্ষণ ও ক্যাপশন'), findsOneWidget);
      expect(find.text('ছবির ক্যাপশন / শিরোনাম'), findsOneWidget);
      expect(find.text('পাসপোর্ট সাইজ ছবি (Photo)'), findsOneWidget);
      expect(find.text('জাতীয় পরিচয়পত্র (সামনের অংশ)'), findsNothing);
      expect(find.text('ছবি লকারে সংরক্ষণ করুন'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Edit caption field
      final captionField = find.widgetWithText(TextFormField, 'পাসপোর্ট সাইজ ছবি');
      expect(captionField, findsOneWidget);
      await tester.enterText(captionField, 'ভিসার জন্য নতুন ছবি');
      await tester.pump();

      expect(find.text('ভিসার জন্য নতুন ছবি'), findsOneWidget);
    });

    testWidgets('DocumentLockerTab allows editing caption and category of an existing document', (tester) async {
      final auth = AuthProvider();
      await auth.loginAsDemoCitizen();

      final doc = CitizenDocument(
        id: 501,
        userId: 1,
        docType: 'nid_front',
        fileName: 'uploaded_img_01.jpg',
        fileSize: 1024,
        mimeType: 'image/jpeg',
        verified: true,
        uploadedAt: '2026-12-01T10:00:00Z',
      );

      final dashboard = DashboardProvider();
      dashboard.setDocumentsForTesting([doc]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LanguageProvider>(create: (_) => LanguageProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
          ],
          child: const MaterialApp(
            home: Scaffold(body: DocumentLockerTab()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('জাতীয় পরিচয়পত্র (সামনের অংশ)'), findsOneWidget);

      // Tap edit caption button on the card
      final editBtn = find.byTooltip('ক্যাপশন এডিট করুন');
      expect(editBtn, findsOneWidget);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      // Edit dialog opens
      expect(find.text('নথির ক্যাপশন ও ধরন এডিট করুন'), findsOneWidget);
      final captionInput = find.byType(TextField).last;
      await tester.enterText(captionInput, 'আমার পাসপোর্ট সাইজ ছবি ২০২৬');
      await tester.pumpAndSettle();

      // Save updated caption
      await tester.tap(find.widgetWithText(ElevatedButton, 'সংরক্ষণ করুন'));
      await tester.pumpAndSettle();

      // Updated caption appears in the locker list immediately
      expect(find.text('আমার পাসপোর্ট সাইজ ছবি ২০২৬'), findsOneWidget);
      expect(dashboard.documents.first.getDisplayTitle(true), 'আমার পাসপোর্ট সাইজ ছবি ২০২৬');
    });
  });
}
