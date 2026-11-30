import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../config/constants.dart';
import '../../models/exam_result.dart';
import '../../services/api_service.dart';

class ResultCard extends StatefulWidget {
  final HscResult result;
  final bool isBn;
  final VoidCallback? onSaveToLocker;

  const ResultCard({
    super.key,
    required this.result,
    required this.isBn,
    this.onSaveToLocker,
  });

  @override
  State<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<ResultCard> {
  bool _isSaving = false;
  bool _saved = false;
  bool _copied = false;

  void _copyToClipboard() {
    final r = widget.result;
    final buffer = StringBuffer();
    buffer.writeln('=== Examination Result ===');
    buffer.writeln('Name: ${r.name}');
    buffer.writeln('Roll: ${r.roll} | Reg: ${r.reg ?? 'N/A'}');
    buffer.writeln('Board: ${r.board} | Year: ${r.year}');
    buffer.writeln('Exam: ${r.exam} | Group: ${r.group}');
    buffer.writeln('Result: ${r.status} | GPA: ${r.gpa.toStringAsFixed(2)}');
    buffer.writeln('\n--- Subject Grades ---');
    for (final s in r.subjects) {
      buffer.writeln('${s.name} (${s.code}): ${s.grade} (GPA: ${s.gpa.toStringAsFixed(2)})');
    }

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isBn ? 'ফলাফল ক্লিপবোর্ডে কপি করা হয়েছে' : 'Result copied to clipboard',
          style: GoogleFonts.notoSansBengali(fontSize: 12),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _saveToLocker() async {
    if (_isSaving || _saved) return;
    setState(() => _isSaving = true);

    try {
      final docTitle = '${widget.result.exam} Result - ${widget.result.roll}';
      final payload = widget.result.toJson();
      final jsonPayloadStr = jsonEncode(payload);

      final res = await ApiService.uploadDocument(
        docType: 'academic_result',
        fileName: '$docTitle.json',
        fileSize: jsonPayloadStr.length,
        mimeType: 'application/json',
        fileData: base64Encode(utf8.encode(jsonPayloadStr)),
        extractedMeta: payload,
      );

      if (!mounted) return;

      if (res.success) {
        setState(() {
          _isSaving = false;
          _saved = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isBn
                  ? 'স্মার্ট লকারে সফলভাবে সংরক্ষিত হয়েছে'
                  : 'Successfully saved to Smart Locker',
              style: GoogleFonts.notoSansBengali(fontSize: 12),
            ),
          ),
        );
      } else {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isBn
                  ? 'লকারে সংরক্ষণ করা যায়নি'
                  : 'Failed to save to Locker',
              style: GoogleFonts.notoSansBengali(fontSize: 12),
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final isBn = widget.isBn;
    final isPass = r.isPassed;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.zero,
        border: Border.all(
          color: isPass ? AppColors.primaryGreen : AppColors.primaryRed,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: isPass
                ? AppColors.primaryGreen
                : AppColors.primaryRed,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      style: GoogleFonts.notoSansBengali(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${r.exam} • ${r.board} • ${r.year}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.zero,
                  ),
                  child: Text(
                    isPass
                        ? (isBn ? 'পাস' : 'PASSED')
                        : (isBn ? 'অনুত্তীর্ণ' : 'FAILED'),
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isPass ? AppColors.primaryGreen : AppColors.primaryRed,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // GPA & Stats Grid
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isPass
                        ? AppColors.lightGreen50
                        : const Color(0xFFFEF2F2),
                    border: Border.all(
                      color: isPass
                          ? AppColors.primaryGreen.withValues(alpha: 0.3)
                          : AppColors.primaryRed.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildMetric(
                        label: isBn ? 'জিপিএ (GPA)' : 'GPA',
                        value: r.gpa.toStringAsFixed(2),
                        highlight: true,
                        isPass: isPass,
                      ),
                      _buildDivider(),
                      _buildMetric(
                        label: isBn ? 'রোল' : 'Roll',
                        value: r.roll,
                      ),
                      _buildDivider(),
                      _buildMetric(
                        label: isBn ? 'রেজিস্ট্রেশন' : 'Reg No',
                        value: r.reg ?? '—',
                      ),
                      if (r.group.isNotEmpty) ...[
                        _buildDivider(),
                        _buildMetric(
                          label: isBn ? 'বিভাগ' : 'Group',
                          value: r.group,
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Subjects Table
                if (r.subjects.isNotEmpty) ...[
                  Text(
                    isBn ? 'বিষয়ভিত্তিক গ্রেড শিট:' : 'Subject-wise Grade Sheet:',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Table(
                    border: TableBorder.all(color: AppColors.border, width: 1),
                    columnWidths: const {
                      0: FlexColumnWidth(1.2),
                      1: FlexColumnWidth(3.5),
                      2: FlexColumnWidth(1.2),
                      3: FlexColumnWidth(1.2),
                    },
                    children: [
                      TableRow(
                        decoration: const BoxDecoration(color: Color(0xFFF3F4F6)),
                        children: [
                          _buildTh(isBn ? 'কোড' : 'Code'),
                          _buildTh(isBn ? 'বিষয়' : 'Subject'),
                          _buildTh(isBn ? 'গ্রেড' : 'Grade'),
                          _buildTh(isBn ? 'জিপিএ' : 'GPA'),
                        ],
                      ),
                      ...r.subjects.map((s) {
                        return TableRow(
                          children: [
                            _buildTd(s.code),
                            _buildTd(s.name, isLeft: true),
                            _buildTd(s.grade, isBold: true),
                            _buildTd(s.gpa.toStringAsFixed(2)),
                          ],
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                // Action Buttons: Copy & Save to Locker
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _copyToClipboard,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryGreen,
                          side: const BorderSide(color: AppColors.primaryGreen),
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        icon: Icon(
                          _copied ? Icons.check : Icons.copy_rounded,
                          size: 15,
                        ),
                        label: Text(
                          _copied
                              ? (isBn ? 'কপি হয়েছে' : 'Copied!')
                              : (isBn ? 'কপি করুন' : 'Copy Result'),
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: (_isSaving || _saved) ? null : _saveToLocker,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _saved ? AppColors.darkGreen : AppColors.primaryGreen,
                          foregroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Icon(
                                _saved ? Icons.task_alt_rounded : Icons.lock_outline_rounded,
                                size: 15,
                              ),
                        label: Text(
                          _saved
                              ? (isBn ? 'সংরক্ষিত' : 'Saved')
                              : (isBn ? 'লকারে রাখুন' : 'Save to Locker'),
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetric({
    required String label,
    required String value,
    bool highlight = false,
    bool isPass = true,
  }) {
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.notoSansBengali(
            fontSize: 10,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(
            fontSize: highlight ? 18 : 12,
            fontWeight: FontWeight.w800,
            color: highlight
                ? (isPass ? AppColors.primaryGreen : AppColors.primaryRed)
                : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 26,
      color: AppColors.border,
    );
  }

  Widget _buildTh(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: GoogleFonts.notoSansBengali(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildTd(String label, {bool isLeft = false, bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: Text(
        label,
        textAlign: isLeft ? TextAlign.left : TextAlign.center,
        style: GoogleFonts.notoSansBengali(
          fontSize: 10.5,
          fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
