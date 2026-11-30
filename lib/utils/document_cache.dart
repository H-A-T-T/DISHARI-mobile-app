import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import '../models/document.dart';

class DocumentCache {
  static final Map<int, Uint8List> _imageCache = {};

  /// Decodes base64 string lazily and memoizes the Uint8List by document ID.
  static Uint8List? getOrDecodeBytes(int id, String? fileData) {
    if (_imageCache.containsKey(id)) {
      return _imageCache[id];
    }
    if (fileData == null || fileData.trim().isEmpty) {
      return null;
    }

    try {
      String clean = fileData.trim();
      if (clean.contains(',')) {
        clean = clean.split(',').last;
      }
      clean = clean.replaceAll(RegExp(r'\s+'), '');
      final bytes = base64Decode(clean);
      _imageCache[id] = bytes;
      return bytes;
    } catch (e) {
      debugPrint('Error decoding base64 for doc $id: $e');
      return null;
    }
  }

  /// Checks whether a document represents a PDF file.
  static bool isPdf(CitizenDocument doc) {
    if (doc.mimeType.toLowerCase() == 'application/pdf') return true;
    if (doc.fileName.toLowerCase().endsWith('.pdf')) return true;

    final bytes = getOrDecodeBytes(doc.id, doc.fileData);
    if (bytes != null && bytes.length >= 4) {
      // PDF magic header: %PDF (0x25, 0x50, 0x44, 0x46)
      if (bytes[0] == 0x25 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x44 &&
          bytes[3] == 0x46) {
        return true;
      }
    }
    return false;
  }

  /// Exports vault metadata as formatted JSON string, mirroring web DocumentLocker.tsx.
  static String exportVaultJson(List<CitizenDocument> docs, {bool includeFileData = false}) {
    final exportData = docs.map((d) {
      final map = <String, dynamic>{
        'id': d.id,
        'doc_type': d.docType,
        'file_name': d.fileName,
        'file_size': d.fileSize,
        'uploaded_at': d.uploadedAt,
        'metadata': d.extractedMeta,
      };
      if (includeFileData && d.fileData != null && d.fileData!.isNotEmpty) {
        map['file_data'] = d.fileData;
      }
      return map;
    }).toList();

    return const JsonEncoder.withIndent('  ').convert(exportData);
  }

  /// Saves the exported vault JSON to temporary directory and triggers system share sheet.
  static Future<bool> shareVaultExport(
    List<CitizenDocument> docs, {
    bool includeFileData = false,
    bool isBn = true,
  }) async {
    try {
      final jsonString = exportVaultJson(docs, includeFileData: includeFileData);
      final dateTag = DateTime.now().toIso8601String().substring(0, 10);
      final fileName = 'dishari-citizen-vault-export-$dateTag.json';

      final tempDir = Directory.systemTemp;
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsString(jsonString, encoding: utf8);

      final subject = isBn
          ? 'দিশারী নাগরিক ভল্ট ব্যাকআপ ($dateTag)'
          : 'Dishari Citizen Vault Backup ($dateTag)';
      final text = isBn
          ? 'দিশারী নাগরিক ভল্ট থেকে মোট ${docs.length}টি নথির সংরক্ষিত মেটাডাটা ব্যাকআপ।'
          : 'Backup of ${docs.length} document records from Dishari Citizen Vault.';

      try {
        final xFile = XFile(file.path, mimeType: 'application/json', name: fileName);
        await SharePlus.instance.share(
          ShareParams(
            files: [xFile],
            subject: subject,
            text: text,
          ),
        );
        return true;
      } catch (fileErr) {
        debugPrint('File share fallback: $fileErr');
        await SharePlus.instance.share(
          ShareParams(
            subject: subject,
            text: jsonString,
          ),
        );
        return true;
      }
    } catch (e) {
      debugPrint('Vault export sharing error: $e');
      return false;
    }
  }

  /// Clears in-memory decoded image cache.
  static void clear() {
    _imageCache.clear();
  }

  /// Evicts specific document from decoded image cache.
  static void evict(int id) {
    _imageCache.remove(id);
  }
}
