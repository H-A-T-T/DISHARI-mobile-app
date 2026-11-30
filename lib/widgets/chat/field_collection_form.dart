import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../config/constants.dart';
import '../../models/exam_result.dart';

class FieldCollectionForm extends StatefulWidget {
  final AdmitCardScanResult? scanResult;
  final AdmitCardFields? foundFields;
  final List<String>? missingFields;
  final bool isBn;
  final ValueChanged<AdmitCardFields> onSubmit;
  final bool isLoading;

  const FieldCollectionForm({
    super.key,
    this.scanResult,
    this.foundFields,
    this.missingFields,
    required this.isBn,
    required this.onSubmit,
    this.isLoading = false,
  });

  @override
  State<FieldCollectionForm> createState() => _FieldCollectionFormState();
}

class _FieldCollectionFormState extends State<FieldCollectionForm> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _rollController;
  late TextEditingController _regController;
  String? _selectedBoard;
  String? _selectedYear;
  String? _selectedType;
  String? _selectedGroup;

  static const List<Map<String, String>> boardOptions = [
    {'value': 'dhaka', 'bn': 'ঢাকা', 'en': 'Dhaka'},
    {'value': 'chittagong', 'bn': 'চট্টগ্রাম', 'en': 'Chittagong'},
    {'value': 'rajshahi', 'bn': 'রাজশাহী', 'en': 'Rajshahi'},
    {'value': 'comilla', 'bn': 'কুমিল্লা', 'en': 'Comilla'},
    {'value': 'barishal', 'bn': 'বরিশাল', 'en': 'Barishal'},
    {'value': 'sylhet', 'bn': 'সিলেট', 'en': 'Sylhet'},
    {'value': 'dinajpur', 'bn': 'দিনাজপুর', 'en': 'Dinajpur'},
    {'value': 'mymensingh', 'bn': 'ময়মনসিংহ', 'en': 'Mymensingh'},
    {'value': 'madrasah', 'bn': 'মাদ্রাসা', 'en': 'Madrasah'},
    {'value': 'technical', 'bn': 'কারিগরি', 'en': 'Technical'},
  ];

  static const List<String> yearOptions = [
    '2025', '2024', '2023', '2022', '2021', '2020',
    '2019', '2018', '2017', '2016', '2015', '2014'
  ];

  static const List<Map<String, String>> typeOptions = [
    {'value': 'hsc', 'bn': 'এইচএসসি (HSC)', 'en': 'HSC'},
    {'value': 'ssc', 'bn': 'এসএসসি (SSC)', 'en': 'SSC'},
    {'value': 'jsc', 'bn': 'জেএসসি (JSC)', 'en': 'JSC'},
    {'value': 'alim', 'bn': 'আলিম (Alim)', 'en': 'Alim'},
    {'value': 'dakhil', 'bn': 'দাখিল (Dakhil)', 'en': 'Dakhil'},
  ];

  AdmitCardFields get _activeFoundFields {
    if (widget.foundFields != null) return widget.foundFields!;
    if (widget.scanResult != null) return widget.scanResult!.found;
    return const AdmitCardFields();
  }

  List<String> get _activeMissingFields {
    if (widget.missingFields != null) return widget.missingFields!;
    if (widget.scanResult != null) return widget.scanResult!.missing;
    return [];
  }

  @override
  void initState() {
    super.initState();
    final f = _activeFoundFields;
    _rollController = TextEditingController(text: f.roll ?? '');
    _regController = TextEditingController(text: f.registration ?? '');
    _selectedBoard = f.board;
    _selectedYear = f.examYear ?? '2024';
    _selectedType = f.examType ?? 'hsc';
    _selectedGroup = f.group;
  }

  @override
  void dispose() {
    _rollController.dispose();
    _regController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final completed = _activeFoundFields.copyWith(
        roll: _rollController.text.trim(),
        registration: _regController.text.trim(),
        board: _selectedBoard ?? 'dhaka',
        examYear: _selectedYear ?? '2024',
        examType: _selectedType ?? 'hsc',
        group: _selectedGroup,
      );
      widget.onSubmit(completed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBn = widget.isBn;
    final found = _activeFoundFields;
    final missing = _activeMissingFields;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.zero,
        border: Border.all(color: AppColors.border),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.description_outlined, size: 16, color: AppColors.primaryGreen),
                const SizedBox(width: 6),
                Text(
                  isBn ? 'এডমিট কার্ডের তথ্য' : 'Admit Card Details',
                  style: GoogleFonts.notoSansBengali(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isBn
                  ? 'শনাক্তকৃত তথ্য যাচাই করুন এবং অনুপস্থিত ফিল্ডগুলো পূরণ করে ফলাফল অনুসন্ধান করুন:'
                  : 'Verify detected information and complete missing fields to query your result:',
              style: GoogleFonts.notoSansBengali(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),

            // Confirmed Badges
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (found.examType != null)
                  _buildBadge(isBn ? 'পরীক্ষা: ${found.examType!.toUpperCase()}' : 'Exam: ${found.examType!.toUpperCase()}'),
                if (found.examYear != null)
                  _buildBadge(isBn ? 'সাল: ${found.examYear}' : 'Year: ${found.examYear}'),
                if (found.board != null)
                  _buildBadge(isBn ? 'বোর্ড: ${found.board!.toUpperCase()}' : 'Board: ${found.board!.toUpperCase()}'),
                if (found.roll != null && !missing.contains('roll'))
                  _buildBadge(isBn ? 'রোল: ${found.roll}' : 'Roll: ${found.roll}'),
                if (found.registration != null && !missing.contains('reg') && !missing.contains('registration'))
                  _buildBadge(isBn ? 'রেজি: ${found.registration}' : 'Reg: ${found.registration}'),
              ],
            ),
            const SizedBox(height: 12),

            // Missing or Editable fields
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _rollController,
                    keyboardType: TextInputType.number,
                    style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      labelText: isBn ? 'রোল নম্বর *' : 'Roll Number *',
                      labelStyle: GoogleFonts.notoSansBengali(fontSize: 12),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return isBn ? 'রোল দিন' : 'Required';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _regController,
                    keyboardType: TextInputType.number,
                    style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      labelText: isBn ? 'রেজিস্ট্রেশন নম্বর *' : 'Registration No *',
                      labelStyle: GoogleFonts.notoSansBengali(fontSize: 12),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return isBn ? 'রেজিস্ট্রেশন দিন' : 'Required';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedType ?? 'hsc',
                    style: GoogleFonts.notoSansBengali(fontSize: 12, color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: isBn ? 'পরীক্ষার ধরন' : 'Exam Type',
                      labelStyle: GoogleFonts.notoSansBengali(fontSize: 12),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                    items: typeOptions.map((t) {
                      return DropdownMenuItem<String>(
                        value: t['value'],
                        child: Text(isBn ? t['bn']! : t['en']!),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedType = val),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedBoard ?? 'dhaka',
                    style: GoogleFonts.notoSansBengali(fontSize: 12, color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: isBn ? 'বোর্ড' : 'Board',
                      labelStyle: GoogleFonts.notoSansBengali(fontSize: 12),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                    items: boardOptions.map((b) {
                      return DropdownMenuItem<String>(
                        value: b['value'],
                        child: Text(isBn ? b['bn']! : b['en']!),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedBoard = val),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedYear ?? '2024',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: isBn ? 'পরীক্ষার সাল' : 'Year',
                      labelStyle: GoogleFonts.notoSansBengali(fontSize: 12),
                      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                    items: yearOptions.map((y) {
                      return DropdownMenuItem<String>(
                        value: y,
                        child: Text(y),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedYear = val),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton.icon(
                onPressed: widget.isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                ),
                icon: widget.isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline, size: 16),
                label: Text(
                  isBn ? 'তথ্য নিশ্চিত করুন ও ক্যাপচা আনুন' : 'Confirm & Get Captcha',
                  style: GoogleFonts.notoSansBengali(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.lightGreen50,
        borderRadius: BorderRadius.zero,
        border: Border.all(color: AppColors.primaryGreen.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: GoogleFonts.notoSansBengali(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.primaryGreen,
        ),
      ),
    );
  }
}
