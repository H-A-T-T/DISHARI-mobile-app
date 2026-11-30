import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/constants.dart';
import '../../models/document.dart';
import '../../providers/language_provider.dart';
import '../../utils/document_cache.dart';

class DocumentViewerScreen extends StatefulWidget {
  final CitizenDocument document;

  const DocumentViewerScreen({
    super.key,
    required this.document,
  });

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  int _quarterTurns = 0;
  bool _isPdf = false;
  String? _tempFilePath;

  @override
  void initState() {
    super.initState();
    _isPdf = DocumentCache.isPdf(widget.document);
    if (_isPdf) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openPdfInSystemViewer();
      });
    }
  }

  Future<String?> _saveTempFile() async {
    if (_tempFilePath != null && File(_tempFilePath!).existsSync()) {
      return _tempFilePath;
    }

    final bytes = DocumentCache.getOrDecodeBytes(widget.document.id, widget.document.fileData);
    if (bytes == null || bytes.isEmpty) return null;

    final tempDir = Directory.systemTemp;
    final isPdf = _isPdf;
    final ext = isPdf ? '.pdf' : '.jpg';
    final name = widget.document.fileName.contains('.')
        ? widget.document.fileName
        : '${widget.document.fileName}$ext';
    final file = File('${tempDir.path}/$name');
    await file.writeAsBytes(bytes);
    _tempFilePath = file.path;
    return file.path;
  }

  Future<void> _openPdfInSystemViewer() async {
    final filePath = await _saveTempFile();
    if (filePath == null) return;

    try {
      final uri = Uri.file(filePath);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        // Fallback to share sheet to let user choose their preferred PDF reader
        final xFile = XFile(filePath, mimeType: 'application/pdf', name: widget.document.fileName);
        await SharePlus.instance.share(
          ShareParams(
            files: [xFile],
            subject: widget.document.fileName,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error opening PDF: $e');
      final xFile = XFile(filePath, mimeType: 'application/pdf', name: widget.document.fileName);
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: widget.document.fileName,
        ),
      );
    }
  }

  Future<void> _shareDocument() async {
    final filePath = await _saveTempFile();
    if (filePath == null) {
      if (mounted) {
        final isBn = context.read<LanguageProvider>().isBn;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isBn ? 'শেয়ার করার জন্য ফাইল পাওয়া যায়নি' : 'No file data available to share',
              style: GoogleFonts.notoSansBengali(),
            ),
          ),
        );
      }
      return;
    }

    final mime = _isPdf ? 'application/pdf' : 'image/jpeg';
    final xFile = XFile(filePath, mimeType: mime, name: widget.document.fileName);
    await SharePlus.instance.share(
      ShareParams(
        files: [xFile],
        subject: widget.document.fileName,
        text: widget.document.fileName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBn = context.watch<LanguageProvider>().isBn;
    final title = CitizenDocument.getDocTypeName(widget.document.docType, isBn);
    final bytes = DocumentCache.getOrDecodeBytes(widget.document.id, widget.document.fileData);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.9),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.notoSansBengali(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              widget.document.fileName,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                color: Colors.white70,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (!_isPdf && bytes != null) ...[
            IconButton(
              icon: const Icon(Icons.rotate_90_degrees_cw, size: 20),
              tooltip: isBn ? 'ঘোরান (Rotate 90°)' : 'Rotate 90°',
              onPressed: () {
                setState(() {
                  _quarterTurns = (_quarterTurns + 1) % 4;
                });
              },
            ),
          ],
          IconButton(
            icon: const Icon(Icons.share_outlined, size: 20),
            tooltip: isBn ? 'শেয়ার করুন' : 'Share',
            onPressed: _shareDocument,
          ),
        ],
      ),
      body: _isPdf
          ? Center(
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.picture_as_pdf, size: 56, color: AppColors.primaryRed),
                    const SizedBox(height: 12),
                    Text(
                      widget.document.fileName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isBn
                          ? 'PDF নথিগুলো ডিভাইস সিস্টেম ভিউয়ারে সবচেয়ে নিখুঁতভাবে প্রদর্শিত হয়।'
                          : 'PDF documents open best in your device system viewer.',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: _openPdfInSystemViewer,
                      icon: const Icon(Icons.open_in_new, size: 14),
                      label: Text(
                        isBn ? 'সিস্টেম ভিউয়ারে খুলুন' : 'Open in System Viewer',
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : bytes == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.broken_image_outlined, size: 48, color: Colors.white54),
                      const SizedBox(height: 12),
                      Text(
                        isBn ? 'নথির প্রিভিউ পাওয়া যায়নি' : 'Preview not available',
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                )
              : InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5.0,
                  child: Center(
                    child: RotatedBox(
                      quarterTurns: _quarterTurns,
                      child: Image.memory(
                        bytes,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Center(
                          child: Text(
                            isBn ? 'ছবি লোড করা যায়নি' : 'Failed to render image',
                            style: GoogleFonts.notoSansBengali(color: Colors.white70),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}
