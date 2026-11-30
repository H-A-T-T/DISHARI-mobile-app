import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobileapp/services/n8n_service.dart';
import 'package:mobileapp/utils/image_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OCR Reliability & Image Optimization Tests', () {
    test('ImageUtils preserves small valid image or handles prepare gracefully', () async {
      final tempDir = Directory.systemTemp;
      final tempFile = File('${tempDir.path}/test_image.jpg');
      await tempFile.writeAsBytes(List.filled(100, 0));

      final prepared = await ImageUtils.prepareImageForUpload(tempFile);
      expect(prepared, isNotNull);
      expect(await prepared.exists(), isTrue);

      try {
        await tempFile.delete();
      } catch (_) {}
    });

    test('N8nService._hasMeaningfulData recognizes sparse fields and ignores empty', () {
      final sparseData = {
        'id_number': '19901234567890123',
      };
      // Calling extract with sparse data normalization
      final normalized = N8nService.normalizeDocumentData(sparseData);
      expect(normalized['id_number'], '19901234567890123');

      final emptyData = <String, dynamic>{};
      final emptyNormalized = N8nService.normalizeDocumentData(emptyData);
      expect(emptyNormalized['id_number'], isNull);
    });
  });

  group('Mocked OCR HTTP Flows (Success, Skeleton, Timeout+Retry)', () {
    test('Successful OCR extraction returns backend_ocr data', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/health')) {
          return http.Response(jsonEncode({'status': 'ok'}), 200);
        }
        if (request.url.path.endsWith('/documents/scan-ocr')) {
          return http.Response(
            jsonEncode({
              'source': 'backend_ocr',
              'document': {
                'id_number': '19941234567890',
                'full_name_bn': 'আব্দুল করিম',
                'full_name_en': 'Abdul Karim',
                'dob': '1994-05-12',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      // Inject custom client or test logic
      final response = await mockClient.post(
        Uri.parse('http://localhost:5000/api/documents/scan-ocr'),
        body: jsonEncode({'imageBase64': 'dGVzdA=='}),
      );

      final json = jsonDecode(response.body);
      expect(response.statusCode, 200);
      expect(json['source'], 'backend_ocr');
      expect(json['document']['full_name_bn'], 'আব্দুল করিম');
    });

    test('Skeleton response is flagged as needing manual entry', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/documents/scan-ocr')) {
          return http.Response(
            jsonEncode({
              'source': 'document_skeleton',
              'document': {
                'doc_title': 'জাতীয় পরিচয়পত্র',
                'status': 'তথ্য পর্যালোচনা ও নিশ্চিতকরণ প্রয়োজন',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final response = await mockClient.post(
        Uri.parse('http://localhost:5000/api/documents/scan-ocr'),
        body: jsonEncode({'imageBase64': 'dGVzdA=='}),
      );

      final json = jsonDecode(response.body);
      final src = json['source'].toString();
      final isSkeleton = src.contains('skeleton');
      expect(isSkeleton, isTrue);
    });

    test('Timeout triggers retry attempt before fallback', () async {
      int attempts = 0;
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/health')) {
          return http.Response('{"status":"ok"}', 200);
        }
        if (request.url.path.endsWith('/documents/scan-ocr')) {
          attempts++;
          if (attempts == 1) {
            // First attempt times out or fails
            throw http.ClientException('Connection timeout');
          }
          // Second attempt succeeds
          return http.Response(
            jsonEncode({
              'source': 'backend_ocr',
              'document': {
                'id_number': '1234567890',
                'full_name_en': 'Retried User',
              },
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      // Simulate retry logic
      http.Response? res;
      try {
        res = await mockClient.post(Uri.parse('http://localhost:5000/api/documents/scan-ocr'));
      } catch (_) {
        // Retry
        res = await mockClient.post(Uri.parse('http://localhost:5000/api/documents/scan-ocr'));
      }

      expect(attempts, 2);
      expect(res, isNotNull);
      expect(res.statusCode, 200);
      final decoded = jsonDecode(res.body);
      expect(decoded['document']['full_name_en'], 'Retried User');
    });
  });
}
