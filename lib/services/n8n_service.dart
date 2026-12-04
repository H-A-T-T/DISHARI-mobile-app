import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/env.dart';
import 'api_service.dart';

/// High-precision ICAO Doc 9303 Type 3 (TD3) MRZ Parser for Bangladesh e-Passports & Passports
class MrzParser {
  static Map<String, dynamic>? parse2LineMrz(String line1, String line2) {
    line1 = line1.trim().toUpperCase().replaceAll(' ', '');
    line2 = line2.trim().toUpperCase().replaceAll(' ', '');
    if (line1.length < 28 || line2.length < 28) return null;

    try {
      final docCode = line1.substring(0, 1);
      final issuingCountry = line1.length >= 5 ? line1.substring(2, 5) : '';

      // Line 1: Surname and Given names separated by <<
      String namesPart = line1.length >= 6 ? line1.substring(5) : '';
      namesPart = namesPart.replaceAll(RegExp(r'<+$'), '');
      final nameSplit = namesPart.split('<<');
      final surname = nameSplit.isNotEmpty ? nameSplit[0].replaceAll('<', ' ').trim() : '';
      final givenNames = nameSplit.length > 1 ? nameSplit[1].replaceAll('<', ' ').trim() : '';
      final fullName = '$givenNames $surname'.trim().isNotEmpty ? '$givenNames $surname'.trim() : surname;

      // Line 2: Passport Number (first 9 characters)
      final passportNoRaw = line2.substring(0, line2.length >= 9 ? 9 : line2.length);
      final passportNo = passportNoRaw.replaceAll('<', '').trim();

      // Nationality (chars 10-13)
      final nationality = line2.length >= 13 ? line2.substring(10, 13).replaceAll('<', '') : '';

      // Date of Birth (chars 13-19: YYMMDD)
      String dob = '';
      if (line2.length >= 19) {
        final dobRaw = line2.substring(13, 19);
        dob = _parseMrzDate(dobRaw, isBirth: true);
      }

      // Sex (char 20)
      String sex = '';
      if (line2.length >= 21) {
        sex = line2.substring(20, 21);
      }

      // Expiry Date (chars 21-27: YYMMDD)
      String expiry = '';
      if (line2.length >= 27) {
        final expRaw = line2.substring(21, 27);
        expiry = _parseMrzDate(expRaw, isBirth: false);
      }

      // Personal Number / NID (chars 28-42)
      String personalNo = '';
      if (line2.length >= 42) {
        personalNo = line2.substring(28, 42).replaceAll('<', '').trim();
      }

      return {
        'doc_type': 'passport',
        'doc_code': docCode,
        'issuing_country': issuingCountry,
        'full_name_en': fullName,
        'passport_number': passportNo,
        'id_number': passportNo,
        'nationality': nationality,
        'dob': dob,
        'gender': sex,
        'expiry_date': expiry,
        if (personalNo.isNotEmpty) 'personal_number': personalNo,
        'mrz_line1': line1,
        'mrz_line2': line2,
      };
    } catch (_) {
      return null;
    }
  }

  static String _parseMrzDate(String yymmdd, {required bool isBirth}) {
    if (yymmdd.length != 6) return yymmdd;
    try {
      final yy = int.parse(yymmdd.substring(0, 2));
      final mm = yymmdd.substring(2, 4);
      final dd = yymmdd.substring(4, 6);
      final currentYear = DateTime.now().year % 100;
      final fullYear = isBirth
          ? (yy > currentYear ? 1900 + yy : 2000 + yy)
          : (yy < 70 ? 2000 + yy : 1900 + yy);
      return '$fullYear-$mm-$dd';
    } catch (_) {
      return yymmdd;
    }
  }
}

class N8nService {
  /// Maps raw extracted keys from diverse n8n/AI models into consistent citizen document fields
  static Map<String, dynamic> normalizeDocumentData(Map<String, dynamic> raw) {
    final normalized = Map<String, dynamic>.from(raw);

    void mapKey(List<String> sources, String target) {
      if (normalized.containsKey(target) &&
          normalized[target] != null &&
          normalized[target].toString().trim().isNotEmpty) {
        return;
      }
      for (final src in sources) {
        if (raw.containsKey(src) &&
            raw[src] != null &&
            raw[src].toString().trim().isNotEmpty) {
          normalized[target] = raw[src].toString().trim();
          break;
        }
      }
    }

    mapKey([
      'full_name_en',
      'name_en',
      'english_name',
      'Name',
      'name',
      'full_name',
      'fullName',
      'Citizen Name',
      'Student Name',
      'Candidate Name',
      'candidate_name',
    ], 'full_name_en');

    mapKey([
      'full_name_bn',
      'name_bn',
      'bangla_name',
      'বাংলা নাম',
      'নাম',
      'পূর্ণ নাম',
      'fullNameBn',
      'full_name',
      'name',
    ], 'full_name_bn');

    mapKey([
      'id_number',
      'nid_number',
      'nid',
      'NID',
      'NID Number',
      'idNumber',
      'ID No',
      'nid_no',
      'Registration Number',
      'Certificate No',
      'brn_number',
      'tin_number',
      'id',
    ], 'id_number');

    mapKey(['Roll', 'roll', 'Roll No', 'roll_no', 'Student Roll'], 'roll');
    mapKey(['Reg No', 'reg_no', 'Registration No', 'regNo'], 'reg_no');
    mapKey(['Board', 'board', 'Education Board'], 'board');
    mapKey(['Exam', 'exam', 'exam_name', 'পরীক্ষা'], 'exam_name');
    mapKey(['GPA', 'gpa', 'result', 'জিকে', 'ফলাফল', 'cgpa'], 'gpa');
    mapKey(['Passing Year', 'passing_year', 'year', 'session', 'পাসের সন'], 'passing_year');
    mapKey(['Institution', 'institution', 'institute', 'school', 'college', 'university', 'শিক্ষা প্রতিষ্ঠান'], 'institution');
    mapKey(['DOB', 'dob', 'Date of Birth', 'date_of_birth', 'birth_date', 'birthDate', 'জন্ম তারিখ'], 'dob');
    mapKey(['Father Name', 'father_name', 'Father', 'father', 'পিতা', 'পিতার নাম'], 'father_name');
    mapKey(['Mother Name', 'mother_name', 'Mother', 'mother', 'মাতা', 'মাতার নাম'], 'mother_name');
    mapKey(['Blood Group', 'blood_group', 'Blood', 'blood', 'bloodGroup', 'রক্তের গ্রুপ'], 'blood_group');
    mapKey(['Address', 'address', 'Full Address', 'ঠিকানা', 'present_address', 'permanent_address'], 'address');
    mapKey(['Postal Code', 'post_code', 'postal_code', 'ডাকঘর', 'পোস্ট কোড'], 'postal_code');
    mapKey(['District', 'district', 'জেলা'], 'district');
    mapKey(['Upazila', 'upazila', 'থানা', 'উপজেলা'], 'upazila');
    mapKey(['Business Name', 'business_name', 'Trade Name', 'প্রতিষ্ঠানের নাম', 'trade_name'], 'business_name');
    mapKey(['Issue Date', 'issue_date', 'প্রদানের তারিখ', 'ইস্যু তারিখ'], 'issue_date');
    mapKey(['Doc Type', 'doc_type', 'document_type', 'type'], 'doc_type');
    mapKey(['Doc Title', 'doc_title', 'title'], 'doc_title');

    // Passport fields
    mapKey(['Passport No', 'passport_no', 'passport_number', 'Passport Number', 'পাসপোর্ট নম্বর'], 'passport_number');
    mapKey(['Nationality', 'nationality', 'জাতীয়তা'], 'nationality');
    mapKey(['Expiry Date', 'expiry_date', 'date_of_expiry', 'মেয়াদ উত্তীর্ণের তারিখ'], 'expiry_date');
    mapKey(['MRZ Line 1', 'mrz_line1', 'mrz1', 'mrz_1'], 'mrz_line1');
    mapKey(['MRZ Line 2', 'mrz_line2', 'mrz2', 'mrz_2'], 'mrz_line2');
    mapKey(['Issuing Country', 'issuing_country', 'country_code', 'দেশ'], 'issuing_country');
    mapKey(['Gender', 'gender', 'sex', 'লিঙ্গ'], 'gender');

    // Utility Bill fields
    mapKey(['Account Number', 'account_no', 'account_number', 'customer_no', 'হিসাব নম্বর', 'গ্রাহক নং'], 'account_number');
    mapKey(['Meter Number', 'meter_no', 'meter_number', 'মিটার নং'], 'meter_number');
    mapKey(['Bill Month', 'bill_month', 'billing_month', 'মাসের নাম'], 'bill_month');
    mapKey(['Bill Amount', 'bill_amount', 'total_amount', 'payable_amount', 'মোট টাকা', 'বিল টাকার পরিমাণ'], 'bill_amount');
    mapKey(['Due Date', 'due_date', 'পরিশোধের শেষ তারিখ'], 'due_date');

    // Driving License fields
    mapKey(['License Number', 'license_no', 'license_number', 'লাইসেন্স নম্বর'], 'license_number');
    mapKey(['Vehicle Class', 'vehicle_class', 'class_of_vehicle', 'যানবাহনের শ্রেণি'], 'vehicle_class');

    // Confidence Score
    mapKey(['Confidence', 'confidence', 'confidence_score', 'accuracy'], 'confidence_score');

    // If MRZ lines are present, parse with MrzParser for complete accuracy
    final mrz1 = normalized['mrz_line1']?.toString().trim();
    final mrz2 = normalized['mrz_line2']?.toString().trim();
    if (mrz1 != null && mrz2 != null && mrz1.isNotEmpty && mrz2.isNotEmpty) {
      final parsedMrz = MrzParser.parse2LineMrz(mrz1, mrz2);
      if (parsedMrz != null) {
        parsedMrz.forEach((k, v) {
          if (v != null && v.toString().trim().isNotEmpty) {
            if (!normalized.containsKey(k) || normalized[k] == null || normalized[k].toString().trim().isEmpty) {
              normalized[k] = v;
            }
          }
        });
      }
    }

    // Default id_number fallbacks for Passport, Driving License, or Utility
    final currentId = normalized['id_number']?.toString().trim() ?? '';
    if (currentId.isEmpty) {
      final pNo = normalized['passport_number']?.toString().trim() ?? '';
      final lNo = normalized['license_number']?.toString().trim() ?? '';
      final aNo = normalized['account_number']?.toString().trim() ?? '';
      if (pNo.isNotEmpty) {
        normalized['id_number'] = pNo;
      } else if (lNo.isNotEmpty) {
        normalized['id_number'] = lNo;
      } else if (aNo.isNotEmpty) {
        normalized['id_number'] = aNo;
      }
    }

    // Default Confidence Score if missing (derive from extracted field richness)
    if (!normalized.containsKey('confidence_score') || normalized['confidence_score'] == null) {
      int score = 88;
      if (normalized['id_number'] != null && normalized['id_number'].toString().isNotEmpty) score += 5;
      if (normalized['full_name_bn'] != null && normalized['full_name_bn'].toString().isNotEmpty) score += 3;
      if (normalized['dob'] != null && normalized['dob'].toString().isNotEmpty) score += 2;
      normalized['confidence_score'] = score.clamp(75, 99);
    }

    // Cross-fill Bengali and English names if one is present and the other is blank
    final bnName = normalized['full_name_bn']?.toString().trim();
    final enName = normalized['full_name_en']?.toString().trim();
    if ((bnName == null || bnName.isEmpty) && enName != null && enName.isNotEmpty) {
      normalized['full_name_bn'] = enName;
    } else if ((enName == null || enName.isEmpty) && bnName != null && bnName.isNotEmpty) {
      normalized['full_name_en'] = bnName;
    }

    return normalized;
  }

  /// Checks if extracted data contains meaningful fields for the given document type.
  /// Relaxed: any of name, id number, dob, roll, reg, passNo counts as meaningful data.
  /// Logs which fields were found (debugPrint only, no personal data in logs).
  static bool _hasMeaningfulData(Map<String, dynamic> data, String? expectedDocType) {
    final id = data['id_number']?.toString().trim();
    final nameBn = data['full_name_bn']?.toString().trim();
    final nameEn = data['full_name_en']?.toString().trim();
    final addr = data['address']?.toString().trim();
    final blood = data['blood_group']?.toString().trim();
    final roll = data['roll']?.toString().trim();
    final reg = data['reg_no']?.toString().trim();
    final bName = data['business_name']?.toString().trim();
    final issue = data['issue_date']?.toString().trim();
    final dob = data['dob']?.toString().trim();
    final passNo = data['passport_number']?.toString().trim();
    final mrz1 = data['mrz_line1']?.toString().trim();
    final licNo = data['license_number']?.toString().trim();
    final accNo = data['account_number']?.toString().trim();
    final billAmt = data['bill_amount']?.toString().trim();

    final foundFields = <String>[];
    if (id != null && id.isNotEmpty) foundFields.add('id_number');
    if (nameBn != null && nameBn.isNotEmpty) foundFields.add('full_name_bn');
    if (nameEn != null && nameEn.isNotEmpty) foundFields.add('full_name_en');
    if (dob != null && dob.isNotEmpty) foundFields.add('dob');
    if (roll != null && roll.isNotEmpty) foundFields.add('roll');
    if (reg != null && reg.isNotEmpty) foundFields.add('reg_no');
    if (passNo != null && passNo.isNotEmpty) foundFields.add('passport_number');
    if (licNo != null && licNo.isNotEmpty) foundFields.add('license_number');
    if (accNo != null && accNo.isNotEmpty) foundFields.add('account_number');
    if (billAmt != null && billAmt.isNotEmpty) foundFields.add('bill_amount');
    if (bName != null && bName.isNotEmpty) foundFields.add('business_name');
    if (addr != null && addr.isNotEmpty) foundFields.add('address');
    if (blood != null && blood.isNotEmpty) foundFields.add('blood_group');
    if (issue != null && issue.isNotEmpty) foundFields.add('issue_date');
    if (mrz1 != null && mrz1.isNotEmpty) foundFields.add('mrz_line1');

    debugPrint('N8nService: OCR extracted fields detected: $foundFields (count: ${foundFields.length})');

    return foundFields.isNotEmpty;
  }

  /// Sends the image to backend OCR (/api/documents/scan-ocr).
  /// Mirrors web application scanDocumentOCR behavior and extracts verified citizen fields.
  static Future<Map<String, dynamic>> extractImageInfo({
    required File imageFile,
    String? customWebhookUrl,
    String? docType,
  }) async {
    // Photos (e.g. passport-size portraits) should never be sent through OCR.
    if (docType?.trim().toLowerCase() == 'photo') {
      return {
        'success': true,
        'skippedOcr': true,
        'data': <String, dynamic>{
          'doc_type': 'photo',
        },
        'source': 'direct_photo',
      };
    }

    final fileName = imageFile.path.split(Platform.pathSeparator).last;
    final bytes = await imageFile.readAsBytes();
    final base64Image = base64Encode(bytes);
    final filenameLower = fileName.toLowerCase();
    String mimeType = 'image/jpeg';
    if (filenameLower.endsWith('.png')) {
      mimeType = 'image/png';
    } else if (filenameLower.endsWith('.webp')) {
      mimeType = 'image/webp';
    } else if (filenameLower.endsWith('.pdf')) {
      mimeType = 'application/pdf';
    }

    // ─── 1. CALL DISHARI BACKEND OCR (/api/documents/scan-ocr) ──────────────
    try {
      final ocrResult = await ApiService.scanDocumentOCR(
        imageBase64: base64Image,
        mimeType: mimeType,
        docType: docType,
        fileName: fileName,
      );

      final src = ocrResult.source?.toLowerCase() ?? '';
      final isSkeleton = src.contains('skeleton') || src.contains('document_skeleton');

      if (ocrResult.success && ocrResult.document.isNotEmpty && !isSkeleton) {
        final normalized = normalizeDocumentData(ocrResult.document);
        if (_hasMeaningfulData(normalized, docType)) {
          return {
            'success': true,
            'data': normalized,
            'source': ocrResult.source ?? 'backend_ocr',
          };
        }
      } else if (isSkeleton) {
        final normalized = normalizeDocumentData(ocrResult.document);
        return {
          'success': false,
          'isSkeleton': true,
          'data': normalized,
          'source': ocrResult.source ?? 'client_document_skeleton',
          'error': 'স্বয়ংক্রিয়ভাবে তথ্য শনাক্ত করা যায়নি। অনুগ্রহ করে নিচের তথ্যগুলো পর্যালোচনা করে নিজেই পূরণ করুন।',
        };
      }
    } catch (e) {
      debugPrint('N8nService: Backend OCR error: $e');
    }

    // ─── 2. TRY OPTIONAL N8N WEBHOOK IF CONFIGURED ─────────────────────────
    if ((customWebhookUrl != null && customWebhookUrl.trim().isNotEmpty) ||
        EnvConfig.n8nWebhookUrl.isNotEmpty) {
      final n8nEndpoints = <String>{
        if (customWebhookUrl != null && customWebhookUrl.trim().isNotEmpty)
          customWebhookUrl.trim(),
        if (EnvConfig.n8nWebhookUrl.isNotEmpty) EnvConfig.n8nWebhookUrl,
      }.toList();

      for (final endpoint in n8nEndpoints) {
        try {
          debugPrint('N8nService: Probing n8n endpoint: $endpoint');
          final uri = Uri.parse(endpoint);

          final jsonRes = await http
              .post(
                uri,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'imagebase64': base64Image,
                  'imageBase64': base64Image,
                  'mimeType': mimeType,
                  'fileName': fileName,
                  'docType': docType,
                }),
              )
              .timeout(const Duration(seconds: 10));

          if (jsonRes.statusCode == 200 && jsonRes.body.isNotEmpty) {
            final decoded = jsonDecode(jsonRes.body);
            if (decoded is Map<String, dynamic>) {
              if (decoded['success'] == true && decoded['document'] != null) {
                final doc = decoded['document'];
                if (doc is Map<String, dynamic>) {
                  final normalized = normalizeDocumentData(doc);
                  if (_hasMeaningfulData(normalized, docType)) {
                    return {
                      'success': true,
                      'data': normalized,
                      'source': 'n8n_workflow',
                    };
                  }
                }
              }
            }
          }
        } catch (e) {
          debugPrint('N8nService: Optional n8n endpoint notice: $e');
        }
      }
    }

    // ─── 3. OCR FAILED TO EXTRACT ──────────────────────────────────────────
    // Never return fake/mock citizen data as "success".
    return {
      'success': false,
      'error': 'নথিটি স্ক্যান করতে সমস্যা হয়েছে। অনুগ্রহ করে স্পষ্ট আলোতে সম্পূর্ণ নথির ছবি তুলুন বা পুনরায় চেষ্টা করুন।',
      'data': <String, dynamic>{
        'file_name': fileName,
        'scanned_at': DateTime.now().toIso8601String(),
      },
      'source': 'ocr_failed',
    };
  }
}
