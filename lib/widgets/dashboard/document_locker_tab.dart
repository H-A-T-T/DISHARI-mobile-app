import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/constants.dart';
import '../../models/document.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/language_provider.dart';
import '../../screens/login_screen.dart';
import '../../screens/register_screen.dart';
import '../../services/api_service.dart';
import '../../utils/document_cache.dart';
import 'document_viewer_screen.dart';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../../utils/image_utils.dart';
import '../../screens/image_verification_screen.dart';

class DocumentLockerTab extends StatefulWidget {
  const DocumentLockerTab({super.key});

  @override
  State<DocumentLockerTab> createState() => _DocumentLockerTabState();
}

class _DocumentLockerTabState extends State<DocumentLockerTab> {
  String _activeFolder = 'all';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  bool _isMultiSelectMode = false;
  final Set<int> _selectedIds = {};
  final Set<int> _pendingDeleteIds = {};
  Timer? _pendingDeleteTimer;

  final List<({String type, String nameBn, String nameEn, bool required})> _docTypes = [
    (type: 'nid_front', nameBn: 'জাতীয় পরিচয়পত্র (সামনের অংশ)', nameEn: 'National ID (Front)', required: true),
    (type: 'nid_back', nameBn: 'জাতীয় পরিচয়পত্র (পেছনের অংশ)', nameEn: 'National ID (Back)', required: true),
    (type: 'photo', nameBn: 'পাসপোর্ট সাইজ ছবি', nameEn: 'Passport Size Photo', required: true),
    (type: 'birth_certificate', nameBn: 'ডিজিটাল জন্ম নিবন্ধন সনদ', nameEn: 'Digital Birth Certificate', required: true),
    (type: 'passport', nameBn: 'ই-পাসপোর্ট / বায়োমেট্রিক পাসপোর্ট', nameEn: 'e-Passport', required: false),
    (type: 'educational_transcript', nameBn: 'এডমিট কার্ড / শিক্ষাগত সনদ', nameEn: 'Admit Card / Educational Certificate', required: false),
    (type: 'academic_certificate', nameBn: 'শিক্ষাগত মূল সনদ / ডিপ্লোমা', nameEn: 'Educational Degree / Certificate', required: false),
    (type: 'driving_license', nameBn: 'ড্রাইভিং লাইসেন্স (BRTA)', nameEn: 'Driving License (BRTA)', required: false),
    (type: 'tin_certificate', nameBn: 'ই-টিআইএন (e-TIN) সনদ', nameEn: 'e-TIN Certificate', required: false),
    (type: 'trade_license', nameBn: 'ই-ট্রেড লাইসেন্স', nameEn: 'e-Trade License', required: false),
    (type: 'utility_bill', nameBn: 'ইউটিলিটি বিল (বিদ্যুৎ/গ্যাস/পানি)', nameEn: 'Utility Bill', required: false),
    (type: 'bank_statement', nameBn: 'ব্যাংক স্টেটমেন্ট', nameEn: 'Bank Statement', required: false),
    (type: 'citizenship_certificate', nameBn: 'নাগরিকত্ব / ওয়ারিশান সনদ', nameEn: 'Citizenship / Heir Certificate', required: false),
    (type: 'other', nameBn: 'অন্যান্য প্রত্যয়নপত্র / নথি', nameEn: 'Other Certificates / Files', required: false),
  ];

  final List<({String id, String nameBn, String nameEn, List<String> docTypes})> _folders = [
    (id: 'all', nameBn: 'সকল নথি', nameEn: 'All Documents', docTypes: []),
    (id: 'identity', nameBn: 'জাতীয় পরিচয় ও নাগরিকত্ব', nameEn: 'Identity & Photos', docTypes: ['nid_front', 'nid_back', 'photo', 'citizenship_certificate']),
    (id: 'vital', nameBn: 'জন্ম নিবন্ধন সনদপত্র', nameEn: 'Birth & Vital Records', docTypes: ['birth_certificate']),
    (id: 'education', nameBn: 'শিক্ষা ও প্রবেশপত্র', nameEn: 'Education & Transcripts', docTypes: ['educational_transcript']),
    (id: 'business', nameBn: 'ব্যবসা ও ট্রেড লাইসেন্স', nameEn: 'Business & Trade', docTypes: ['trade_license']),
    (id: 'tax', nameBn: 'কর ও রাজস্ব', nameEn: 'Tax & e-TIN', docTypes: ['tin_certificate']),
    (id: 'other', nameBn: 'অন্যান্য নথি', nameEn: 'Other Files', docTypes: ['other']),
  ];

  @override
  void dispose() {
    if (_pendingDeleteIds.isNotEmpty) {
      final ids = List<int>.from(_pendingDeleteIds);
      for (final id in ids) {
        ApiService.deleteDocument(id);
      }
    }
    _pendingDeleteTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showUploadDialog() {
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);
    final isBn = langProvider.isBn;

    String selectedType = _docTypes.first.type;
    File? selectedLocalFile;
    String? selectedFileName;
    int selectedFileSize = 0;
    String selectedMimeType = 'application/octet-stream';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> scanDocumentWithAi() async {
              final picker = ImagePicker();
              final XFile? image = await picker.pickImage(
                source: ImageSource.camera,
                imageQuality: 80,
                maxWidth: 1600,
                maxHeight: 1600,
              );

              if (image != null && context.mounted) {
                final file = await ImageUtils.prepareImageForUpload(File(image.path));
                if (!context.mounted) return;
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ImageVerificationScreen(
                      initialImageFile: file,
                      initialDocType: selectedType,
                    ),
                  ),
                );
              }
            }

            Future<void> galleryDocumentWithAi() async {
              final picker = ImagePicker();
              final XFile? image = await picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 80,
                maxWidth: 1600,
                maxHeight: 1600,
              );

              if (image != null && context.mounted) {
                final file = await ImageUtils.prepareImageForUpload(File(image.path));
                if (!context.mounted) return;
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ImageVerificationScreen(
                      initialImageFile: file,
                      initialDocType: selectedType,
                    ),
                  ),
                );
              }
            }

            Future<void> uploadFile() async {
              final platformFile = await FilePicker.pickFile(
                type: FileType.any,
              );

              if (platformFile != null && platformFile.path != null) {
                final file = File(platformFile.path!);
                final name = platformFile.name.toLowerCase();
                final isSupportedDoc = name.endsWith('.jpg') ||
                    name.endsWith('.jpeg') ||
                    name.endsWith('.png') ||
                    name.endsWith('.webp') ||
                    name.endsWith('.pdf');

                if (isSupportedDoc && context.mounted) {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ImageVerificationScreen(
                        initialImageFile: file,
                        initialDocType: selectedType,
                      ),
                    ),
                  );
                  return;
                }

                setDialogState(() {
                  selectedLocalFile = file;
                  selectedFileName = platformFile.name;
                  selectedFileSize = file.lengthSync();

                  if (name.endsWith('.pdf')) {
                    selectedMimeType = 'application/pdf';
                  } else {
                    selectedMimeType = 'application/octet-stream';
                  }
                });
              }
            }

            return AlertDialog(
              backgroundColor: AppColors.bgSurface,
              shape: const RoundedRectangleBorder(),
              title: Text(
                isBn ? 'নতুন নথি লকারে সংরক্ষণ করুন' : 'Add Document to Locker',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn ? 'নথির ধরন নির্বাচন করুন:' : 'Select Document Type:',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),

                    DropdownButtonFormField<String>(
                      initialValue: selectedType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      items: _docTypes.map((dt) {
                        return DropdownMenuItem(
                          value: dt.type,
                          child: Text(
                            isBn ? dt.nameBn : dt.nameEn,
                            style: GoogleFonts.notoSansBengali(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedType = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    Text(
                      isBn ? 'নথি যোগ করার পদ্ধতি নির্বাচন করুন:' : 'Choose how to add your document:',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: scanDocumentWithAi,
                            icon: const Icon(Icons.camera_alt_outlined, size: 14),
                            label: Text(
                              selectedType == 'photo'
                                  ? (isBn ? 'ক্যামেরা' : 'Camera')
                                  : (isBn ? 'ক্যামেরা (AI)' : 'Camera (AI)'),
                              style: GoogleFonts.notoSansBengali(fontSize: 10, fontWeight: FontWeight.w700),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              shape: const RoundedRectangleBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: galleryDocumentWithAi,
                            icon: const Icon(Icons.photo_library_outlined, size: 14),
                            label: Text(
                              selectedType == 'photo'
                                  ? (isBn ? 'গ্যালারি' : 'Gallery')
                                  : (isBn ? 'গ্যালারি (AI)' : 'Gallery (AI)'),
                              style: GoogleFonts.notoSansBengali(fontSize: 10, fontWeight: FontWeight.w700),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              shape: const RoundedRectangleBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: uploadFile,
                            icon: const Icon(Icons.upload_file_outlined, size: 14),
                            label: Text(
                              isBn ? 'ফাইল/PDF' : 'PDF/File',
                              style: GoogleFonts.notoSansBengali(fontSize: 10, fontWeight: FontWeight.w700),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              shape: const RoundedRectangleBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (selectedType == 'photo') ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.lightGreen50,
                          border: Border.all(color: AppColors.primaryGreen.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          isBn
                              ? 'পাসপোর্ট সাইজ ছবির জন্য ওসিআর (OCR) স্ক্যান হবে না — ছবি নির্বাচন করে সরাসরি ক্যাপশন দিয়ে সংরক্ষণ করতে পারবেন।'
                              : 'OCR scanning is skipped for passport-size photos — pick a photo to set a caption and save directly.',
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 11,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ),
                    ],

                    if (selectedFileName != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.lightGreen50,
                          border: Border.all(color: AppColors.primaryGreen.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selectedMimeType.startsWith('image/') ? Icons.image_outlined : Icons.description_outlined,
                              color: AppColors.primaryGreen,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                selectedFileName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(Icons.check_circle, size: 18, color: AppColors.primaryGreen),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),
                    Text(
                      isBn
                          ? 'নথিটি আপনার নিরাপদ ডিভাইসে এনক্রিপ্ট করে সংরক্ষণ করা হয়।'
                          : 'Document is securely encrypted and stored on your device.',
                      style: GoogleFonts.notoSansBengali(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    isBn ? 'বাতিল' : 'Cancel',
                    style: GoogleFonts.notoSansBengali(color: AppColors.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (selectedLocalFile == null || selectedFileName == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isBn
                                ? 'অনুগ্রহ করে স্ক্যান করুন অথবা একটি ফাইল নির্বাচন করুন।'
                                : 'Please scan or select a file first.',
                          ),
                        ),
                      );
                      return;
                    }

                    try {
                      final bytes = await selectedLocalFile!.readAsBytes();
                      final realFileData = base64Encode(bytes);

                      if (!context.mounted) return;

                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      final dashboard = Provider.of<DashboardProvider>(context, listen: false);
                      final typeObj = _docTypes.firstWhere((t) => t.type == selectedType);

                      await dashboard.uploadDocument(
                        userId: auth.user?.id ?? 1,
                        docType: selectedType,
                        fileName: selectedFileName!,
                        fileSize: selectedFileSize,
                        mimeType: selectedMimeType,
                        fileData: realFileData,
                        extractedMeta: {
                          'doc_title': isBn ? typeObj.nameBn : typeObj.nameEn,
                          'verified': true,
                        },
                      );

                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isBn ? 'নথি সফলভাবে লকারে সংরক্ষণ করা হয়েছে।' : 'Document saved successfully.',
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(isBn ? 'ফাইল সংরক্ষণ করা যায়নি।' : 'Could not save file.'),
                          ),
                        );
                      }
                    }
                  },
                  child: Text(
                    isBn ? 'সংরক্ষণ করুন' : 'Save Document',
                    style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditCaptionDialog(CitizenDocument doc, bool isBn) {
    showDialog(
      context: context,
      builder: (ctx) => _EditCaptionDialog(
        doc: doc,
        isBn: isBn,
        docTypes: _docTypes,
        onSave: (newCaption, selectedDocType) async {
          final dashboard = Provider.of<DashboardProvider>(context, listen: false);
          await dashboard.updateDocumentCaption(
            doc.id,
            newCaption,
            newDocType: selectedDocType,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: AppColors.primaryGreen,
                content: Text(
                  isBn ? 'নথির ক্যাপশন আপডেট হয়েছে' : 'Document caption updated',
                  style: GoogleFonts.notoSansBengali(),
                ),
              ),
            );
          }
        },
      ),
    );
  }

  void _showDocumentDetails(CitizenDocument doc, bool isBn) {
    final meta = doc.extractedMeta;
    final displayTitle = doc.getDisplayTitle(isBn);
    final typeTitle = CitizenDocument.getDocTypeName(doc.docType, isBn);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.primaryGreen, width: 4)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.verified, color: AppColors.primaryGreen, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            displayTitle,
                            style: GoogleFonts.notoSansBengali(fontSize: 16, fontWeight: FontWeight.w800),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primaryGreen),
                    tooltip: isBn ? 'ক্যাপশন এডিট করুন' : 'Edit Caption',
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showEditCaptionDialog(doc, isBn);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              if (displayTitle != typeTitle) ...[
                const SizedBox(height: 2),
                Text(
                  '${isBn ? 'ধরন:' : 'Category:'} $typeTitle',
                  style: GoogleFonts.notoSansBengali(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
              const Divider(height: 16),

              Text(
                '${isBn ? 'ফাইলের নাম:' : 'File:'} ${doc.fileName}',
                style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),

              Text(
                doc.docType == 'photo'
                    ? (isBn ? 'ছবির বিবরণ ও মেটাডাটা:' : 'Photo Details & Metadata:')
                    : (isBn ? 'উদ্ধারকৃত ওসিআর মেটাডাটা:' : 'Extracted OCR Metadata:'),
                style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryGreen),
              ),
              const SizedBox(height: 6),

              if (meta.isEmpty)
                Text(
                  isBn ? 'কোনো মেটাডাটা সংরক্ষিত নেই' : 'No metadata recorded',
                  style: GoogleFonts.notoSansBengali(fontSize: 11, color: AppColors.textMuted),
                )
              else
                ...meta.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2.5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 130,
                          child: Text(
                            '${entry.key}:',
                            style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            entry.value.toString(),
                            style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DocumentViewerScreen(document: doc),
                      ),
                    );
                  },
                  icon: const Icon(Icons.fullscreen, size: 18),
                  label: Text(
                    isBn ? 'নথিটি পূর্ণ পর্দায় দেখুন' : 'View Fullscreen Document',
                    style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showEditCaptionDialog(doc, isBn);
                  },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(
                    isBn ? 'ক্যাপশন ও ধরন এডিট করুন' : 'Edit Caption & Type',
                    style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: const RoundedRectangleBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showShareDocumentDialog(doc, isBn);
                  },
                  icon: const Icon(Icons.share, size: 16),
                  label: Text(
                    isBn ? 'নথি শেয়ার ও তথ্য ডকেট কপি' : 'Share Document & Docket',
                    style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryGreen,
                    side: const BorderSide(color: AppColors.primaryGreen),
                    shape: const RoundedRectangleBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final dashboard = Provider.of<DashboardProvider>(context, listen: false);
                    await dashboard.deleteDocument(doc.id);
                  },
                  icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.primaryRed),
                  label: Text(
                    isBn ? 'লকার থেকে মুছে ফেলুন' : 'Delete from Locker',
                    style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryRed),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primaryRed),
                    shape: const RoundedRectangleBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showShareDocumentDialog(CitizenDocument doc, bool isBn) {
    final displayTitle = doc.getDisplayTitle(isBn);
    final typeTitle = CitizenDocument.getDocTypeName(doc.docType, isBn);
    final meta = doc.extractedMeta;

    final buffer = StringBuffer();
    buffer.writeln('🏛️ দিশারী নাগরিক লকার — যাচাইকৃত নথি ডকেট');
    buffer.writeln('• ক্যাপশন: $displayTitle');
    buffer.writeln('• নথির ধরন: $typeTitle');
    buffer.writeln('• ফাইলের নাম: ${doc.fileName}');
    buffer.writeln('• এনক্রিপশন স্ট্যাটাস: AES-256 বিট দ্বারা লকারে সুরক্ষিত');
    if (meta.isNotEmpty) {
      buffer.writeln('\n📋 নথির উদ্ধারকৃত তথ্য:');
      meta.forEach((key, value) {
        if (value != null && value.toString().trim().isNotEmpty) {
          buffer.writeln('• $key: $value');
        }
      });
    }
    buffer.writeln('\nনাগরিক রেফারেন্স আইডি: DISHARI-DOC-${doc.id}');
    final shareDocketText = buffer.toString();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgSurface,
        shape: const RoundedRectangleBorder(),
        title: Row(
          children: [
            const Icon(Icons.share, size: 20, color: AppColors.primaryGreen),
            const SizedBox(width: 8),
            Text(
              isBn ? 'নথি শেয়ার ও তথ্য ডকেট' : 'Share Document & Docket',
              style: GoogleFonts.notoSansBengali(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.lightGreen50,
                  border: Border.all(color: AppColors.primaryGreen.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified, color: AppColors.primaryGreen, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isBn
                            ? '$typeTitle — এনক্রিপ্টেড ও সরকারি সেবায় শেয়ারের উপযোগী'
                            : '$typeTitle — Encrypted & Ready for official filing',
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isBn ? 'ডকেট প্রিভিউ (সরকারি ফরম বা শেয়ারের জন্য):' : 'Docket Preview:',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.bgMuted,
                  border: Border.all(color: AppColors.border),
                ),
                child: SelectableText(
                  shareDocketText,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    height: 1.4,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: shareDocketText));
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.primaryGreen,
                            content: Text(
                              isBn
                                  ? 'যাচাইকৃত নথি ডকেট সফলভাবে ক্লিপবোর্ডে কপি করা হয়েছে!'
                                  : 'Document docket copied to clipboard!',
                              style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.w600),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 14),
                      label: Text(
                        isBn ? 'তথ্য কপি করুন' : 'Copy Text',
                        style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: 'DISHARI-DOC-${doc.id}'));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isBn
                                ? 'নথি রেফারেন্স টোকেন কপি করা হয়েছে: DISHARI-DOC-${doc.id}'
                                : 'Token copied: DISHARI-DOC-${doc.id}',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.qr_code, size: 14, color: AppColors.primaryGreen),
                    label: Text(
                      isBn ? 'টোকেন' : 'Token',
                      style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryGreen),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primaryGreen),
                      shape: const RoundedRectangleBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              isBn ? 'বন্ধ করুন' : 'Close',
              style: GoogleFonts.notoSansBengali(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthGate(BuildContext context, bool isBn, AuthProvider auth, DashboardProvider dashboard, LanguageProvider langProvider) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.bgSurface,
        border: Border(
          top: BorderSide(color: AppColors.primaryGreen, width: 3),
          left: BorderSide(color: AppColors.border, width: 1),
          right: BorderSide(color: AppColors.border, width: 1),
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            color: AppColors.amber50,
            child: const Icon(Icons.lock_outline, size: 24, color: AppColors.amber500),
          ),
          const SizedBox(height: 12),
          Text(
            isBn ? 'সুরক্ষিত নাগরিক লকার' : 'Protected Citizen Locker',
            style: GoogleFonts.notoSansBengali(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.amber500,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            langProvider.t('dashboard.authRequired'),
            style: GoogleFonts.notoSansBengali(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isBn
                ? 'আপনার ব্যক্তিগত স্মার্ট NID, জন্ম সনদ ও অন্যান্য প্রমাণক নিরাপদে দেখতে ও সংরক্ষণ করতে লগইন করুন।'
                : 'Please log in to view and manage your secure digital citizen certificates and Smart NID.',
            style: GoogleFonts.notoSansBengali(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
              },
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: const RoundedRectangleBorder(),
              ),
              child: Text(
                isBn ? 'লগইন করুন' : 'Log In to Account',
                style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
              },
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: const RoundedRectangleBorder(),
              ),
              child: Text(
                isBn ? 'নতুন অ্যাকাউন্ট নিবন্ধন করুন' : 'Create Free Account',
                style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(color: AppColors.border),
          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await auth.loginAsDemoCitizen();
                await dashboard.seedDemoData();
              },
              icon: const Icon(Icons.person_pin_outlined, size: 16, color: AppColors.primaryGreen),
              label: Text(
                langProvider.t('dashboard.demoLogin'),
                style: GoogleFonts.notoSansBengali(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryGreen,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primaryGreen),
                shape: const RoundedRectangleBorder(),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnail(CitizenDocument doc) {
    final isPdf = DocumentCache.isPdf(doc);
    if (isPdf) {
      return Container(
        width: 42,
        height: 42,
        color: Colors.red.shade50,
        child: const Icon(Icons.picture_as_pdf, color: AppColors.primaryRed, size: 22),
      );
    }

    final bytes = DocumentCache.getOrDecodeBytes(doc.id, doc.fileData);
    if (bytes != null && bytes.isNotEmpty) {
      return ClipRRect(
        child: Image.memory(
          bytes,
          width: 42,
          height: 42,
          cacheWidth: 160,
          cacheHeight: 160,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: 42,
            height: 42,
            color: AppColors.lightGreen50,
            child: const Icon(Icons.description_outlined, color: AppColors.primaryGreen, size: 20),
          ),
        ),
      );
    }

    return Container(
      width: 42,
      height: 42,
      color: AppColors.lightGreen50,
      child: const Icon(Icons.description_outlined, color: AppColors.primaryGreen, size: 20),
    );
  }

  Widget _buildLoadingSkeletons() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.bgSurface,
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              color: AppColors.bgMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 140,
                    height: 14,
                    color: AppColors.bgMuted,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 90,
                    height: 10,
                    color: AppColors.bgMuted,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, bool isBn, DashboardProvider dashboard, AuthProvider auth) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline, size: 36, color: AppColors.primaryRed),
          const SizedBox(height: 8),
          Text(
            dashboard.errorMessage ?? (isBn ? 'নথি লোড করতে সমস্যা হয়েছে' : 'Failed to load documents'),
            style: GoogleFonts.notoSansBengali(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => dashboard.loadDashboardData(auth.user?.id, isDemo: auth.user?.id == 1),
            icon: const Icon(Icons.refresh, size: 14),
            label: Text(
              isBn ? 'পুনরায় চেষ্টা করুন' : 'Retry',
              style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              shape: const RoundedRectangleBorder(),
            ),
          ),
        ],
      ),
    );
  }

  void _showExportDialog({required List<CitizenDocument> allDocs, bool selectedOnly = false}) {
    final isBn = Provider.of<LanguageProvider>(context, listen: false).isBn;
    bool includeFileData = false;

    final targetDocs = selectedOnly
        ? allDocs.where((d) => _selectedIds.contains(d.id)).toList()
        : allDocs;

    if (targetDocs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBn ? 'এক্সপোর্ট করার জন্য কোনো নথি নেই' : 'No documents to export',
            style: GoogleFonts.notoSansBengali(),
          ),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDlgState) {
            return AlertDialog(
              backgroundColor: AppColors.bgSurface,
              shape: const RoundedRectangleBorder(),
              title: Text(
                isBn ? 'নাগরিক ভল্ট এক্সপোর্ট (JSON)' : 'Export Citizen Vault (JSON)',
                style: GoogleFonts.notoSansBengali(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBn
                        ? 'মোট ${AppConstants.toBengaliNumber(targetDocs.length)}টি নথির মেটাডাটা ও তথ্য স্ট্যান্ডার্ড JSON ফরম্যাটে এক্সপোর্ট হবে।'
                        : 'Exporting metadata and records for ${targetDocs.length} document(s) in JSON format.',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      isBn ? 'মূল ফাইল ডেটা অন্তর্ভুক্ত করুন (Base64)' : 'Include raw file data (Base64)',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      isBn
                          ? 'ফাইলের আকার বড় হতে পারে (ডিফল্ট: বন্ধ)'
                          : 'May produce larger export file (Default: off)',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 10,
                        color: AppColors.textMuted,
                      ),
                    ),
                    value: includeFileData,
                    activeColor: AppColors.primaryGreen,
                    onChanged: (val) => setDlgState(() => includeFileData = val ?? false),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    isBn ? 'বাতিল' : 'Cancel',
                    style: GoogleFonts.notoSansBengali(color: AppColors.textSecondary),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await DocumentCache.shareVaultExport(
                      targetDocs,
                      includeFileData: includeFileData,
                      isBn: isBn,
                    );
                  },
                  icon: const Icon(Icons.share, size: 14),
                  label: Text(
                    isBn ? 'এক্সপোর্ট ও শেয়ার' : 'Export & Share',
                    style: GoogleFonts.notoSansBengali(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmBulkDelete() {
    final isBn = Provider.of<LanguageProvider>(context, listen: false).isBn;
    final count = _selectedIds.length;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.bgSurface,
          shape: const RoundedRectangleBorder(),
          title: Text(
            isBn ? 'নির্বাচিত নথি মুছে ফেলতে চান?' : 'Delete Selected Documents?',
            style: GoogleFonts.notoSansBengali(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          content: Text(
            isBn
                ? 'আপনি কি নিশ্চিত যে ${AppConstants.toBengaliNumber(count)}টি নথি লকার থেকে মুছে ফেলবেন?'
                : 'Are you sure you want to delete $count document(s) from your locker?',
            style: GoogleFonts.notoSansBengali(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                isBn ? 'বাতিল' : 'Cancel',
                style: GoogleFonts.notoSansBengali(color: AppColors.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _executeBulkDelete();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
                shape: const RoundedRectangleBorder(),
              ),
              child: Text(
                isBn ? 'মুছে ফেলুন' : 'Delete',
                style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  void _executeBulkDelete() {
    final isBn = Provider.of<LanguageProvider>(context, listen: false).isBn;
    final idsToDelete = Set<int>.from(_selectedIds);
    setState(() {
      _isMultiSelectMode = false;
      _selectedIds.clear();
      _pendingDeleteIds.addAll(idsToDelete);
    });

    _pendingDeleteTimer?.cancel();
    _pendingDeleteTimer = Timer(const Duration(seconds: 5), () async {
      final dashboard = context.read<DashboardProvider>();
      for (final id in idsToDelete) {
        await ApiService.deleteDocument(id);
        dashboard.removeDocumentLocally(id);
      }
      if (mounted) {
        setState(() {
          _pendingDeleteIds.removeAll(idsToDelete);
        });
      }
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isBn
              ? '${AppConstants.toBengaliNumber(idsToDelete.length)}টি নথি মুছে ফেলা হয়েছে'
              : '${idsToDelete.length} document(s) deleted',
          style: GoogleFonts.notoSansBengali(),
        ),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: isBn ? 'পূর্বাবস্থায় ফেরান' : 'Undo',
          textColor: Colors.amber,
          onPressed: () {
            _pendingDeleteTimer?.cancel();
            setState(() {
              _pendingDeleteIds.removeAll(idsToDelete);
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final langProvider = context.watch<LanguageProvider>();
    final auth = context.watch<AuthProvider>();
    final dashboard = context.watch<DashboardProvider>();
    final isBn = langProvider.isBn;

    if (!auth.isLoggedIn) {
      return Container(
        color: AppColors.bgPage,
        alignment: Alignment.center,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _buildAuthGate(context, isBn, auth, dashboard, langProvider),
        ),
      );
    }

    final allDocs = dashboard.documents;
    final percent = dashboard.completenessPercent;

    // Filter out items pending deletion
    final visibleAllDocs = allDocs.where((d) => !_pendingDeleteIds.contains(d.id)).toList();

    // Filter by Folder Category
    final currentFolderObj = _folders.firstWhere((f) => f.id == _activeFolder, orElse: () => _folders.first);
    final folderDocs = visibleAllDocs.where((d) {
      if (_activeFolder == 'all') return true;
      return currentFolderObj.docTypes.contains(d.docType);
    }).toList();

    // Filter by Search Query
    final filteredDocs = folderDocs.where((d) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase().trim();
      final displayTitle = d.getDisplayTitle(isBn).toLowerCase();
      final title = CitizenDocument.getDocTypeName(d.docType, isBn).toLowerCase();
      final fileName = d.fileName.toLowerCase();
      return displayTitle.contains(q) || title.contains(q) || fileName.contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: () => dashboard.loadDashboardData(auth.user?.id, isDemo: auth.user?.id == 1),
      color: AppColors.primaryGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (dashboard.isLoading && visibleAllDocs.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: AppColors.bgMuted,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
                ),
              ),

            // Banner Card (Windows 10 Flat)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: AppColors.bgSurface,
                border: Border(
                  top: BorderSide(color: AppColors.primaryGreen, width: 3),
                  left: BorderSide(color: AppColors.border, width: 1),
                  right: BorderSide(color: AppColors.border, width: 1),
                  bottom: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          langProvider.t('locker.vaultTitle'),
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Export Vault Button
                      OutlinedButton.icon(
                        onPressed: () => _showExportDialog(allDocs: visibleAllDocs, selectedOnly: false),
                        icon: const Icon(Icons.file_download_outlined, size: 14),
                        label: Text(
                          isBn ? 'এক্সপোর্ট' : 'Export',
                          style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryGreen,
                          side: const BorderSide(color: AppColors.primaryGreen),
                          shape: const RoundedRectangleBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Upload Button
                      ElevatedButton.icon(
                        onPressed: _showUploadDialog,
                        icon: const Icon(Icons.add, size: 14),
                        label: Text(
                          isBn ? 'আপলোড' : 'Upload',
                          style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    langProvider.t('locker.vaultSubtitle'),
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        langProvider.t('locker.vaultStatus'),
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        isBn ? '${AppConstants.toBengaliNumber(percent)}%' : '$percent%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: percent / 100,
                    minHeight: 6,
                    backgroundColor: AppColors.bgMuted,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Search Filter Box
            TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: isBn ? 'লকার নথিপত্র অনুসন্ধান করুন...' : 'Search locker documents...',
                hintStyle: GoogleFonts.notoSansBengali(fontSize: 12, color: AppColors.textMuted),
                prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.textMuted),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: AppColors.primaryGreen),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Folder Tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _folders.map((f) {
                  final isSelected = _activeFolder == f.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => setState(() => _activeFolder = f.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.primaryGreen : Colors.white,
                          border: Border.all(
                            color: isSelected ? AppColors.primaryGreen : AppColors.border,
                          ),
                        ),
                        child: Text(
                          isBn ? f.nameBn : f.nameEn,
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),

            // Multi-Select Action Bar
            if (_isMultiSelectMode) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: const BoxDecoration(
                  color: AppColors.primaryGreen,
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: filteredDocs.isNotEmpty &&
                          filteredDocs.every((d) => _selectedIds.contains(d.id)),
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedIds.addAll(filteredDocs.map((d) => d.id));
                          } else {
                            _selectedIds.clear();
                            _isMultiSelectMode = false;
                          }
                        });
                      },
                      activeColor: Colors.white,
                      checkColor: AppColors.primaryGreen,
                    ),
                    Text(
                      isBn
                          ? '${AppConstants.toBengaliNumber(_selectedIds.length)}টি নির্বাচিত'
                          : '${_selectedIds.length} Selected',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.file_download_outlined, color: Colors.white, size: 20),
                      tooltip: isBn ? 'নির্বাচিত এক্সপোর্ট' : 'Export Selected',
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () => _showExportDialog(allDocs: visibleAllDocs, selectedOnly: true),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.white, size: 20),
                      tooltip: isBn ? 'মুছে ফেলুন' : 'Delete Selected',
                      onPressed: _selectedIds.isEmpty ? null : _confirmBulkDelete,
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white, size: 20),
                      tooltip: isBn ? 'বাতিল' : 'Cancel',
                      onPressed: () {
                        setState(() {
                          _isMultiSelectMode = false;
                          _selectedIds.clear();
                        });
                      },
                    ),
                  ],
                ),
              ),
            ],

            // Content Area: Error State, Loading Skeletons, Empty State, or Documents List
            if (dashboard.hasError) ...[
              _buildErrorState(context, isBn, dashboard, auth),
            ] else if (dashboard.isLoading && visibleAllDocs.isEmpty) ...[
              _buildLoadingSkeletons(),
            ] else if (filteredDocs.isEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.folder_open_outlined, size: 36, color: AppColors.textMuted),
                    const SizedBox(height: 8),
                    Text(
                      _searchQuery.trim().isNotEmpty
                          ? (isBn ? 'অনুসন্ধানের সাথে কোনো নথি মেলেনি' : 'No documents match your search')
                          : (isBn ? 'এই ফোল্ডারে কোনো নথি সংরক্ষিত নেই' : 'No documents in this folder'),
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _showUploadDialog,
                      icon: const Icon(Icons.upload_file, size: 14),
                      label: Text(
                        langProvider.t('locker.uploadBtn'),
                        style: GoogleFonts.notoSansBengali(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(shape: const RoundedRectangleBorder()),
                    ),
                  ],
                ),
              ),
            ] else ...[
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredDocs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final doc = filteredDocs[index];
                  final isSelected = _selectedIds.contains(doc.id);
                  final displayTitle = doc.getDisplayTitle(isBn);
                  final typeTitle = CitizenDocument.getDocTypeName(doc.docType, isBn);
                  final subtitle = displayTitle != typeTitle
                      ? '$typeTitle • ${doc.fileName}'
                      : doc.fileName;

                  return InkWell(
                    onTap: () {
                      if (_isMultiSelectMode) {
                        setState(() {
                          if (isSelected) {
                            _selectedIds.remove(doc.id);
                            if (_selectedIds.isEmpty) {
                              _isMultiSelectMode = false;
                            }
                          } else {
                            _selectedIds.add(doc.id);
                          }
                        });
                      } else {
                        _showDocumentDetails(doc, isBn);
                      }
                    },
                    onLongPress: () {
                      if (!_isMultiSelectMode) {
                        setState(() {
                          _isMultiSelectMode = true;
                          _selectedIds.add(doc.id);
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.lightGreen50 : AppColors.bgSurface,
                        border: Border(
                          left: BorderSide(
                            color: isSelected ? AppColors.primaryGreen : AppColors.primaryGreen,
                            width: isSelected ? 4 : 3,
                          ),
                          top: BorderSide(color: isSelected ? AppColors.primaryGreen : AppColors.border),
                          right: BorderSide(color: isSelected ? AppColors.primaryGreen : AppColors.border),
                          bottom: BorderSide(color: isSelected ? AppColors.primaryGreen : AppColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (_isMultiSelectMode) ...[
                            Checkbox(
                              value: isSelected,
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _selectedIds.add(doc.id);
                                  } else {
                                    _selectedIds.remove(doc.id);
                                    if (_selectedIds.isEmpty) {
                                      _isMultiSelectMode = false;
                                    }
                                  }
                                });
                              },
                              activeColor: AppColors.primaryGreen,
                            ),
                            const SizedBox(width: 4),
                          ],
                          GestureDetector(
                            onTap: () {
                              if (!_isMultiSelectMode) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DocumentViewerScreen(document: doc),
                                  ),
                                );
                              }
                            },
                            child: _buildThumbnail(doc),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        displayTitle,
                                        style: GoogleFonts.notoSansBengali(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                      color: AppColors.lightGreen50,
                                      child: Text(
                                        isBn ? 'যাচাইকৃত' : 'Verified',
                                        style: GoogleFonts.notoSansBengali(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryGreen,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          if (!_isMultiSelectMode) ...[
                            IconButton(
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
                              tooltip: isBn ? 'ক্যাপশন এডিট করুন' : 'Edit Caption',
                              onPressed: () => _showEditCaptionDialog(doc, isBn),
                            ),
                            IconButton(
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.fullscreen, size: 20, color: AppColors.primaryGreen),
                              tooltip: isBn ? 'পূর্ণ পর্দায় দেখুন' : 'View Fullscreen',
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DocumentViewerScreen(document: doc),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.share_outlined, size: 18, color: AppColors.primaryGreen),
                              tooltip: isBn ? 'নথি শেয়ার করুন' : 'Share Document',
                              onPressed: () => _showShareDocumentDialog(doc, isBn),
                            ),
                          ],
                          const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

class _EditCaptionDialog extends StatefulWidget {
  final CitizenDocument doc;
  final bool isBn;
  final List<({String type, String nameBn, String nameEn, bool required})> docTypes;
  final Future<void> Function(String newCaption, String selectedDocType) onSave;

  const _EditCaptionDialog({
    required this.doc,
    required this.isBn,
    required this.docTypes,
    required this.onSave,
  });

  @override
  State<_EditCaptionDialog> createState() => _EditCaptionDialogState();
}

class _EditCaptionDialogState extends State<_EditCaptionDialog> {
  late final TextEditingController _captionController;
  late String _selectedDocType;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController(
      text: widget.doc.getDisplayTitle(widget.isBn),
    );
    final knownTypes = widget.docTypes.map((d) => d.type).toSet();
    _selectedDocType =
        knownTypes.contains(widget.doc.docType) ? widget.doc.docType : 'other';
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    return AlertDialog(
      backgroundColor: AppColors.bgSurface,
      shape: const RoundedRectangleBorder(),
      title: Text(
        isBn ? 'নথির ক্যাপশন ও ধরন এডিট করুন' : 'Edit Document Caption & Type',
        style: GoogleFonts.notoSansBengali(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isBn ? 'ক্যাপশন / শিরোনাম:' : 'Caption / Title:',
              style: GoogleFonts.notoSansBengali(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _captionController,
              autofocus: true,
              style: GoogleFonts.notoSansBengali(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: isBn ? 'নথির ক্যাপশন লিখুন...' : 'Enter document caption...',
                hintStyle: GoogleFonts.notoSansBengali(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
                isDense: true,
                filled: true,
                fillColor: AppColors.bgMuted,
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isBn ? 'নথির ধরন / ক্যাটাগরি:' : 'Document Category:',
              style: GoogleFonts.notoSansBengali(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _selectedDocType,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                filled: true,
                fillColor: AppColors.bgMuted,
                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
              items: widget.docTypes.map((dt) {
                return DropdownMenuItem(
                  value: dt.type,
                  child: Text(
                    isBn ? dt.nameBn : dt.nameEn,
                    style: GoogleFonts.notoSansBengali(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  final prevDefaultBn =
                      CitizenDocument.getDocTypeName(_selectedDocType, true);
                  final prevDefaultEn =
                      CitizenDocument.getDocTypeName(_selectedDocType, false);
                  final currentText = _captionController.text.trim();
                  if (currentText.isEmpty ||
                      currentText == prevDefaultBn ||
                      currentText == prevDefaultEn) {
                    _captionController.text =
                        CitizenDocument.getDocTypeName(val, isBn);
                  }
                  setState(() => _selectedDocType = val);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            isBn ? 'বাতিল' : 'Cancel',
            style: GoogleFonts.notoSansBengali(color: AppColors.textSecondary),
          ),
        ),
        ElevatedButton(
          onPressed: () async {
            final newCaption = _captionController.text.trim();
            final selectedType = _selectedDocType;
            Navigator.pop(context);
            await widget.onSave(newCaption, selectedType);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: Colors.white,
            shape: const RoundedRectangleBorder(),
          ),
          child: Text(
            isBn ? 'সংরক্ষণ করুন' : 'Save',
            style: GoogleFonts.notoSansBengali(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
