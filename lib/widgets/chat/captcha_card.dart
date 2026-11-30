import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../config/constants.dart';
import '../../models/exam_result.dart';
import '../../services/api_service.dart';

class CaptchaCard extends StatefulWidget {
  final CaptchaSession session;
  final bool isBn;
  final ValueChanged<HscResult>? onResolved;
  final ValueChanged<String>? onError;
  final ValueChanged<String>? onSubmit;
  final VoidCallback? onRefresh;
  final bool isLoading;

  const CaptchaCard({
    super.key,
    required this.session,
    required this.isBn,
    this.onResolved,
    this.onError,
    this.onSubmit,
    this.onRefresh,
    this.isLoading = false,
  });

  @override
  State<CaptchaCard> createState() => _CaptchaCardState();
}

class _CaptchaCardState extends State<CaptchaCard> {
  final TextEditingController _answerController = TextEditingController();
  late String _currentSessionId;
  late String _currentCaptchaImage;
  bool _isLoading = false;
  bool _isRefreshing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _currentSessionId = widget.session.sessionId;
    _currentCaptchaImage = widget.session.captchaImage;
  }

  @override
  void didUpdateWidget(covariant CaptchaCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.sessionId != widget.session.sessionId) {
      _currentSessionId = widget.session.sessionId;
      _currentCaptchaImage = widget.session.captchaImage;
      _answerController.clear();
      _errorMessage = null;
    }
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (widget.onRefresh != null) {
      widget.onRefresh!();
      return;
    }

    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _errorMessage = null;
    });

    final res = await ApiService.fetchHscInit(fields: widget.session.confirmedFields);
    if (!mounted) return;

    if (res.success && res.session != null) {
      setState(() {
        _isRefreshing = false;
        _currentSessionId = res.session!.sessionId;
        _currentCaptchaImage = res.session!.captchaImage;
        _answerController.clear();
      });
    } else {
      setState(() {
        _isRefreshing = false;
        _errorMessage = res.error ??
            (widget.isBn
                ? 'ক্যাপচা রিফ্রেশ করা যায়নি'
                : 'Failed to refresh captcha');
      });
    }
  }

  Future<void> _submitCaptcha() async {
    final answer = _answerController.text.trim();
    if (answer.isEmpty || _isLoading || widget.isLoading) return;

    if (widget.onSubmit != null) {
      widget.onSubmit!(answer);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final res = await ApiService.fetchHscResult(
      sessionId: _currentSessionId,
      captchaAnswer: answer,
      fields: widget.session.confirmedFields,
    );

    if (!mounted) return;

    if (res.success && res.result != null) {
      setState(() => _isLoading = false);
      widget.onResolved?.call(res.result!);
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = res.error ??
            (widget.isBn
                ? 'ভুল ক্যাপচা কোড। আবার চেষ্টা করুন।'
                : 'Incorrect captcha. Please try again.');
      });
      widget.onError?.call(_errorMessage!);
      _handleRefresh();
    }
  }

  Uint8List? _decodeCaptchaImage(String src) {
    try {
      final base64Str = src.contains(',') ? src.split(',').last : src;
      return base64Decode(base64Str);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    final imageBytes = _decodeCaptchaImage(_currentCaptchaImage);
    final effectiveLoading = _isLoading || widget.isLoading;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.zero,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.security, size: 16, color: AppColors.primaryGreen),
                  const SizedBox(width: 6),
                  Text(
                    isBn ? 'ক্যাপচা যাচাইকরণ' : 'Captcha Verification',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: _isRefreshing ? null : _handleRefresh,
                icon: _isRefreshing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18, color: AppColors.primaryGreen),
                tooltip: isBn ? 'নতুন ক্যাপচা আনুন' : 'Refresh Captcha',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isBn
                ? 'শিক্ষা বোর্ডের ফলাফল পেতে ছবিতে প্রদর্শিত অক্ষর বা গাণিতিক উত্তরটি নিচে লিখুন:'
                : 'Enter the text or arithmetic answer shown below to retrieve your result:',
            style: GoogleFonts.notoSansBengali(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                border: Border.all(color: AppColors.border),
              ),
              child: imageBytes != null
                  ? Image.memory(
                      imageBytes,
                      height: 55,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => _buildFallbackImage(isBn),
                    )
                  : _buildFallbackImage(isBn),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              style: GoogleFonts.notoSansBengali(
                fontSize: 11,
                color: AppColors.primaryRed,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    controller: _answerController,
                    keyboardType: TextInputType.text,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                    ),
                    decoration: InputDecoration(
                      hintText: isBn ? 'ক্যাপচা কোড...' : 'Captcha code...',
                      hintStyle: GoogleFonts.notoSansBengali(fontSize: 11, color: AppColors.textMuted),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
                    ),
                    onSubmitted: (_) => _submitCaptcha(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 38,
                child: ElevatedButton.icon(
                  onPressed: effectiveLoading ? null : _submitCaptcha,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: effectiveLoading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.search, size: 16),
                  label: Text(
                    isBn ? 'ফলাফল দেখুন' : 'View Result',
                    style: GoogleFonts.notoSansBengali(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackImage(bool isBn) {
    return Container(
      height: 55,
      width: 160,
      alignment: Alignment.center,
      color: Colors.grey.shade200,
      child: Text(
        isBn ? 'ক্যাপচা ছবি' : 'Captcha Image',
        style: GoogleFonts.notoSansBengali(fontSize: 11, color: AppColors.textMuted),
      ),
    );
  }
}
