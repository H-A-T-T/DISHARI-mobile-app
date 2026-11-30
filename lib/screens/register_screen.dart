import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../config/constants.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/language_provider.dart';
import '../services/api_service.dart';
import '../utils/image_utils.dart';
import '../utils/validation_utils.dart';
import '../widgets/common/dishari_logo.dart';
import 'main_navigation_screen.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // Registration modes matching web: 'nid_scan' | 'manual_nid' | 'phone_email'
  String _registerMode = 'nid_scan';

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _manualNidController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _showPassword = false;
  bool _showConfirm = false;
  String? _errorMessage;

  // Scanned NID state for editable pre-filled form
  File? _scannedImageFile;
  Map<String, dynamic>? _scannedMeta;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _manualNidController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _navigateBackOrHome() {
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _processNidPhoto(ImageSource source) async {
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);
    final isBn = langProvider.isBn;

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null) return;

      final originalFile = File(picked.path);
      final file = await ImageUtils.prepareImageForUpload(originalFile);

      setState(() {
        _errorMessage = null;
      });

      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: const RoundedRectangleBorder(),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppColors.primaryGreen),
              const SizedBox(height: 16),
              Text(
                isBn
                    ? 'দ্বিভাষিক অপটিক্যাল ওসিআর (OCR) দ্বারা নাম ও এনআইডি তথ্য বিশ্লেষণ চলছে...'
                    : 'Extracting citizen identity via bilingual OCR engine...',
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSansBengali(
                    fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                isBn
                    ? 'তথ্য পড়ার পর ফর্ম স্বয়ংক্রিয়ভাবে পূরণ করা হবে...'
                    : 'Fields will be pre-filled for your verification...',
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSansBengali(
                    fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      );

      final bytes = await file.readAsBytes();
      final base64Image = base64Encode(bytes);

      // Call backend OCR endpoint directly
      final ocrResult = await ApiService.scanDocumentOCR(
        imageBase64: base64Image,
        mimeType: 'image/jpeg',
        docType: 'nid_front',
        fileName: file.path.split(Platform.pathSeparator).last,
      );

      if (mounted) {
        Navigator.pop(context); // close progress dialog
      }

      final doc = ocrResult.document;
      final rawNid = doc['id_number']?.toString().trim() ??
          doc['nid_number']?.toString().trim() ??
          doc['nid']?.toString().trim() ??
          '';
      final cleanNid = rawNid.replaceAll(RegExp(r'[^0-9]'), '');

      final extractedBn = doc['full_name_bn']?.toString().trim() ?? '';
      final extractedEn = doc['full_name_en']?.toString().trim() ?? '';
      final extractedGen = doc['full_name']?.toString().trim() ?? doc['name']?.toString().trim() ?? '';

      final name = isBn
          ? (extractedBn.isNotEmpty ? extractedBn : (extractedEn.isNotEmpty ? extractedEn : extractedGen))
          : (extractedEn.isNotEmpty ? extractedEn : (extractedBn.isNotEmpty ? extractedBn : extractedGen));

      setState(() {
        _scannedImageFile = file;
        _scannedMeta = doc;
        if (cleanNid.isNotEmpty) {
          _manualNidController.text = cleanNid;
        }
        if (name.isNotEmpty) {
          _nameController.text = name;
        }
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBn
                ? 'এনআইডি থেকে তথ্য সফলভাবে পড়া হয়েছে! তথ্য যাচাই করে পাসওয়ার্ড দিন।'
                : 'NID scanned successfully! Verify fields and set a password.',
            style: GoogleFonts.notoSansBengali(),
          ),
          backgroundColor: AppColors.primaryGreen,
        ),
      );
    } catch (e) {
      if (mounted) {
        try {
          Navigator.pop(context); // close dialog if open
        } catch (_) {}
        setState(() {
          _errorMessage = isBn
              ? 'এনআইডি স্ক্যান প্রক্রিয়াকরণে ত্রুটি: $e'
              : 'NID scanning error: $e';
        });
      }
    }
  }

  void _showNidScanSheet(bool isBn) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isBn
                    ? 'এনআইডি কার্ড স্ক্যান করে নিবন্ধন'
                    : 'Smart NID Photo Scan Registration',
                style: GoogleFonts.notoSansBengali(
                    fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                isBn
                    ? 'আপনার জাতীয় পরিচয়পত্রের ছবি তুলুন। অপটিক্যাল ওসিআর সরাসরি তথ্য পড়ে নিচের ফিল্ডগুলো পূরণ করবে।'
                    : 'Capture your NID. OCR will extract and pre-fill your information for editing.',
                style: GoogleFonts.notoSansBengali(
                    fontSize: 11.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _processNidPhoto(ImageSource.camera);
                      },
                      icon: const Icon(Icons.camera_alt, size: 16),
                      label: Text(
                        isBn ? 'ক্যামেরা' : 'Camera',
                        style: GoogleFonts.notoSansBengali(
                            fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _processNidPhoto(ImageSource.gallery);
                      },
                      icon: const Icon(Icons.photo_library, size: 16),
                      label: Text(
                        isBn ? 'গ্যালারি' : 'Gallery',
                        style: GoogleFonts.notoSansBengali(
                            fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        shape: const RoundedRectangleBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleRegister() async {
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);
    final isBn = langProvider.isBn;

    setState(() => _errorMessage = null);

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = isBn ? 'আপনার পূর্ণ নাম লিখুন' : 'Please enter your full name');
      return;
    }

    // Validate NID if in manual_nid or nid_scan mode
    String? nidToSave;
    if (_registerMode == 'manual_nid' || _registerMode == 'nid_scan') {
      final nidVal = _manualNidController.text.trim();
      if (_registerMode == 'manual_nid' || nidVal.isNotEmpty) {
        final nidErr = ValidationUtils.validateNid(nidVal, isBn: isBn);
        if (nidErr != null) {
          setState(() => _errorMessage = nidErr);
          return;
        }
        nidToSave = nidVal;
      }
    }

    // Validate phone
    final phoneInput = _phoneController.text.trim();
    final phoneErr = ValidationUtils.validateBdPhone(phoneInput, isBn: isBn);
    if (phoneErr != null) {
      setState(() => _errorMessage = phoneErr);
      return;
    }
    final normalizedPhone = ValidationUtils.normalizeBdPhone(phoneInput);

    // Validate email if provided
    final emailInput = _emailController.text.trim();
    if (emailInput.isNotEmpty) {
      final emailErr = ValidationUtils.validateEmail(emailInput, isBn: isBn);
      if (emailErr != null) {
        setState(() => _errorMessage = emailErr);
        return;
      }
    }

    // Validate password
    final password = _passwordController.text;
    final passErr = ValidationUtils.validatePassword(password, isBn: isBn);
    if (passErr != null) {
      setState(() => _errorMessage = passErr);
      return;
    }

    // Validate password match
    final confirm = _confirmController.text;
    final matchErr = ValidationUtils.validatePasswordMatch(password, confirm, isBn: isBn);
    if (matchErr != null) {
      setState(() => _errorMessage = matchErr);
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final dashboard = Provider.of<DashboardProvider>(context, listen: false);

    // Only send fields server accepts: fullName, phone, email, password
    final result = await auth.register(
      fullName: name,
      phone: normalizedPhone,
      email: emailInput.isNotEmpty ? emailInput : null,
      password: password,
    );

    if (result.success && mounted) {
      // Keep extra data (NID number) in local profile
      if (nidToSave != null && auth.user != null) {
        await auth.updateProfile(
          fullName: auth.user!.fullName,
          email: auth.user!.email,
          nid: nidToSave,
        );
      }

      // If user uploaded an NID file, save it to their locker automatically
      if (_scannedImageFile != null && auth.user != null) {
        try {
          final bytes = await _scannedImageFile!.readAsBytes();
          await dashboard.uploadDocument(
            userId: auth.user!.id,
            docType: 'nid_front',
            fileName: _scannedImageFile!.path.split(Platform.pathSeparator).last,
            fileSize: _scannedImageFile!.lengthSync(),
            mimeType: 'image/jpeg',
            fileData: base64Encode(bytes),
            extractedMeta: {
              ...?_scannedMeta,
              'id_number': nidToSave ?? '',
              'full_name': name,
              'verified_source': 'Smart NID Registration (Auto-Ingestion)',
            },
          );
        } catch (e) {
          debugPrint('NID locker auto-save notice: $e');
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isBn ? 'অ্যাকাউন্ট সফলভাবে তৈরি হয়েছে!' : 'Account created successfully!',
              style: GoogleFonts.notoSansBengali(),
            ),
            backgroundColor: AppColors.primaryGreen,
            duration: const Duration(seconds: 2),
          ),
        );
        _navigateBackOrHome();
      }
    } else if (mounted) {
      setState(() => _errorMessage = result.error ?? (isBn ? 'নিবন্ধন ব্যর্থ হয়েছে' : 'Registration failed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final langProvider = context.watch<LanguageProvider>();
    final auth = context.watch<AuthProvider>();
    final isBn = langProvider.isBn;

    return Scaffold(
      backgroundColor: AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.bgSurface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: _navigateBackOrHome,
        ),
        title: Text(
          isBn ? 'নাগরিক নিবন্ধন' : 'Citizen Registration',
          style: GoogleFonts.notoSansBengali(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(2),
          child: Divider(height: 2, thickness: 1, color: AppColors.border),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Green Brand Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: AppColors.darkGreen,
                border: Border(
                  top: BorderSide(color: AppColors.primaryRed, width: 3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DishariLogo(
                    height: 32,
                    isDark: true,
                    isBn: isBn,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isBn ? 'নতুন নাগরিক অ্যাকাউন্ট তৈরি করুন' : 'Create Free Citizen Account',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isBn
                        ? 'আপনার নথিপত্র ডিজিটাল লকারে একবার সংরক্ষণ করে রাখুন।'
                        : 'Securely preserve your credentials in your citizen locker.',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      color: const Color(0xFFD1FAE5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Form Container
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Mode Selector Tabs (Matching Web: NID Scan, Manual NID, Phone/Email)
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _registerMode = 'nid_scan';
                              _errorMessage = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _registerMode == 'nid_scan' ? AppColors.primaryGreen : Colors.white,
                              border: Border.all(color: AppColors.primaryGreen, width: 1.5),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.document_scanner,
                                  size: 14,
                                  color: _registerMode == 'nid_scan' ? Colors.white : AppColors.primaryGreen,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isBn ? 'এনআইডি স্ক্যান' : 'NID Scan',
                                  style: GoogleFonts.notoSansBengali(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _registerMode == 'nid_scan' ? Colors.white : AppColors.primaryGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _registerMode = 'manual_nid';
                              _errorMessage = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _registerMode == 'manual_nid' ? AppColors.primaryGreen : Colors.white,
                              border: Border.all(color: AppColors.primaryGreen, width: 1.5),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.credit_card,
                                  size: 14,
                                  color: _registerMode == 'manual_nid' ? Colors.white : AppColors.primaryGreen,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isBn ? 'ম্যানুয়াল এনআইডি' : 'Manual NID',
                                  style: GoogleFonts.notoSansBengali(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _registerMode == 'manual_nid' ? Colors.white : AppColors.primaryGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _registerMode = 'phone_email';
                              _errorMessage = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: _registerMode == 'phone_email' ? AppColors.primaryGreen : Colors.white,
                              border: Border.all(color: AppColors.primaryGreen, width: 1.5),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.phone_android,
                                  size: 14,
                                  color: _registerMode == 'phone_email' ? Colors.white : AppColors.primaryGreen,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isBn ? 'ফোন / ইমেইল' : 'Phone / Email',
                                  style: GoogleFonts.notoSansBengali(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _registerMode == 'phone_email' ? Colors.white : AppColors.primaryGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ── Mode 1: NID Scan Mode ──
                  if (_registerMode == 'nid_scan') ...[
                    InkWell(
                      onTap: () => _showNidScanSheet(isBn),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF003627),
                          border: Border.all(color: const Color(0xFF00E599), width: 1.5),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              color: const Color(0xFF004D38),
                              child: const Icon(Icons.document_scanner, color: Color(0xFF00E599), size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        _scannedImageFile != null
                                            ? (isBn ? 'এনআইডি স্ক্যান সম্পন্ন (পরিবর্তন করতে ক্লিক করুন)' : 'NID Scanned (Click to re-scan)')
                                            : (isBn ? 'স্মার্ট এনআইডি স্ক্যান করুন' : 'Scan Smart NID Photo'),
                                        style: GoogleFonts.notoSansBengali(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        color: const Color(0xFFC8102E),
                                        child: Text(
                                          'OCR AI',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _scannedImageFile != null
                                        ? (isBn ? 'তথ্য স্বয়ংক্রিয়ভাবে নিচের ফিল্ডে পূরণ হয়েছে' : 'Information extracted into editable fields below')
                                        : (isBn
                                            ? 'ছবি তুললেই তথ্য পড়ে নিচের ফর্ম স্বয়ংক্রিয়ভাবে পূরণ হবে'
                                            : 'Take photo to auto-extract into the form below'),
                                    style: GoogleFonts.notoSansBengali(
                                      fontSize: 10.5,
                                      color: const Color(0xFFA7F3D0),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: Color(0xFF00E599), size: 20),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Scanned NID Field (Editable)
                    Text(
                      isBn ? 'এনআইডি নম্বর (OCR যাচাইকৃত)' : 'NID NUMBER (OCR Extracted)',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _manualNidController,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: isBn ? '১০ বা ১৭ ডিজিটের এনআইডি নম্বর' : '10 or 17-digit NID number',
                        prefixIcon: const Icon(Icons.credit_card, size: 18, color: AppColors.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ── Mode 2: Manual NID Mode ──
                  if (_registerMode == 'manual_nid') ...[
                    Text(
                      isBn ? 'জাতীয় পরিচয়পত্র (NID) নম্বর' : 'NATIONAL ID (NID) NUMBER',
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _manualNidController,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: isBn ? '১০, ১৩ অথবা ১৭ সংখ্যার এনআইডি নম্বর' : '10, 13, or 17-digit NID number',
                        prefixIcon: const Icon(Icons.badge_outlined, size: 18, color: AppColors.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Common Field: Full Name
                  Text(
                    langProvider.t('auth.fullName'),
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _nameController,
                    style: GoogleFonts.notoSansBengali(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'আহমেদ জামিল / Ahmed Jamil',
                      prefixIcon: Icon(Icons.person_outline, size: 18, color: AppColors.textMuted),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Common Field: Phone Number
                  Text(
                    langProvider.t('auth.phone'),
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: GoogleFonts.plusJakartaSans(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: '01XXXXXXXXX',
                      prefixIcon: Icon(Icons.phone_android, size: 18, color: AppColors.textMuted),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Common Field: Email (Optional)
                  Text(
                    langProvider.t('auth.email'),
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: GoogleFonts.plusJakartaSans(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'citizen@dishari.bd (ঐচ্ছিক)',
                      prefixIcon: Icon(Icons.email_outlined, size: 18, color: AppColors.textMuted),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Password
                  Text(
                    langProvider.t('auth.password'),
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _passwordController,
                    obscureText: !_showPassword,
                    style: GoogleFonts.plusJakartaSans(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'কমপক্ষে ৬ অক্ষর',
                      prefixIcon: const Icon(Icons.lock_outline, size: 18, color: AppColors.textMuted),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showPassword ? Icons.visibility_off : Icons.visibility,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Confirm Password
                  Text(
                    isBn ? 'পাসওয়ার্ড নিশ্চিত করুন' : 'Confirm Password',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _confirmController,
                    obscureText: !_showConfirm,
                    style: GoogleFonts.plusJakartaSans(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      prefixIcon: const Icon(Icons.lock_reset, size: 18, color: AppColors.textMuted),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showConfirm ? Icons.visibility_off : Icons.visibility,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                        onPressed: () => setState(() => _showConfirm = !_showConfirm),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.notoSansBengali(fontSize: 11, color: AppColors.primaryRed),
                      ),
                    ),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: auth.isLoading ? null : _handleRegister,
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                      child: auth.isLoading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              langProvider.t('auth.registerBtn'),
                              style: GoogleFonts.notoSansBengali(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Login Link
                  Center(
                    child: InkWell(
                      onTap: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                        );
                      },
                      child: Text(
                        langProvider.t('auth.haveAccount'),
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryGreen,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
