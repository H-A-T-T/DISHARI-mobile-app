import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/constants.dart';
import '../../models/deadline.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/language_provider.dart';
import '../../screens/service_detail_screen.dart';
import '../../services/deadline_service.dart';
import '../../services/url_service.dart';
import '../../utils/deadline_utils.dart';

class DeadlinesTab extends StatefulWidget {
  const DeadlinesTab({super.key});

  @override
  State<DeadlinesTab> createState() => _DeadlinesTabState();
}

class _DeadlinesTabState extends State<DeadlinesTab> {
  String _selectedCategory = 'all';
  bool _hideExpired = false;
  final Map<String, bool> _reminderStates = {};

  @override
  void initState() {
    super.initState();
    _loadAllReminderStates();
  }

  Future<void> _loadAllReminderStates() async {
    final dashboard = context.read<DashboardProvider>();
    for (final item in dashboard.deadlines) {
      final enabled = await DeadlineService.instance.isReminderEnabled(item.id);
      if (mounted) {
        setState(() {
          _reminderStates[item.id] = enabled;
        });
      }
    }
  }

  Future<void> _openLink(String? url) async {
    await UrlService.openUrl(url);
  }

  Future<void> _handleAddToCalendar(CitizenDeadline item, bool isBn) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isBn
              ? 'ক্যালেন্ডার ইনভাইট প্রস্তুত করা হচ্ছে...'
              : 'Preparing calendar invite...',
          style: GoogleFonts.notoSansBengali(),
        ),
        duration: const Duration(seconds: 1),
      ),
    );

    final success = await DeadlineService.instance.shareCalendarInvite(item, isBn: isBn);
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBn
                ? 'ক্যালেন্ডার শেয়ার করা সম্ভব হয়নি'
                : 'Failed to share calendar invite',
            style: GoogleFonts.notoSansBengali(),
          ),
          backgroundColor: AppColors.primaryRed,
        ),
      );
    }
  }

  Future<void> _handleToggleReminder(CitizenDeadline item, bool isBn) async {
    final newState = await DeadlineService.instance.toggleReminder(item, isBn: isBn);
    if (mounted) {
      setState(() {
        _reminderStates[item.id] = newState;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newState
                ? (isBn
                    ? 'ডেডলাইনের ৩ দিন আগে স্থানীয় সতর্কবার্তা চালু হয়েছে'
                    : 'Local reminder set 3 days before deadline')
                : (isBn ? 'রিমাইন্ডার বন্ধ করা হয়েছে' : 'Reminder turned off'),
            style: GoogleFonts.notoSansBengali(),
          ),
          backgroundColor: newState ? AppColors.primaryGreen : AppColors.textSecondary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final langProvider = context.watch<LanguageProvider>();
    final auth = context.watch<AuthProvider>();
    final dashboard = context.watch<DashboardProvider>();
    final isBn = langProvider.isBn;

    final allDeadlines = dashboard.deadlines;
    final categoryFiltered = allDeadlines.where((d) {
      if (_selectedCategory == 'all') return true;
      return d.category == _selectedCategory;
    }).toList();

    // Sort: upcoming first (soonest), expired last. Apply hideExpired toggle.
    final sortedDeadlines = DeadlineUtils.sortDeadlines(
      categoryFiltered,
      hideExpired: _hideExpired,
    );

    final categories = [
      {'id': 'all', 'labelBn': 'সব ডেডলাইন', 'labelEn': 'All Deadlines'},
      {'id': 'tax', 'labelBn': 'আয়কর ও রাজস্ব', 'labelEn': 'Tax & Revenue'},
      {'id': 'education', 'labelBn': 'উপবৃত্তি ও শিক্ষা', 'labelEn': 'Education & Grants'},
      {'id': 'welfare', 'labelBn': 'ভাতা ও সমাজকল্যাণ', 'labelEn': 'Welfare & Allowances'},
    ];

    return RefreshIndicator(
      onRefresh: () async {
        await dashboard.loadDashboardData(auth.user?.id, isDemo: auth.user?.id == 1);
        await _loadAllReminderStates();
      },
      color: AppColors.primaryGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Banner (Windows 10 Flat Card)
            Container(
              padding: const EdgeInsets.all(16),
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
                    children: [
                      const Icon(Icons.notifications_active_outlined, size: 16, color: AppColors.primaryGreen),
                      const SizedBox(width: 6),
                      Text(
                        isBn ? 'জাতীয় নাগরিক ডেডলাইন ও সুযোগ রাডার' : 'National Citizen Deadlines & Welfare Radar',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryGreen,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isBn ? 'আসন্ন সরকারি সময়সীমা ও সুযোগ' : 'Upcoming Government Deadlines & Opportunities',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isBn
                        ? 'ট্যাক্স রিটার্ন, শিক্ষা উপবৃত্তি, সমাজকল্যাণ ভাতা কিংবা লাইসেন্স নবায়নের সরকারি শেষ তারিখগুলো এখানে আগে থেকে জানিয়ে দেওয়া হয়।'
                        : 'Stay ahead of national deadlines for tax filing, educational stipends, social allowances, and annual license renewals.',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Filter Chips & Toggle
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: categories.map((cat) {
                        final isSelected = _selectedCategory == cat['id'];
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedCategory = cat['id']!;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.primaryGreen : AppColors.bgMuted,
                                border: Border.all(
                                  color: isSelected ? AppColors.primaryGreen : AppColors.border,
                                ),
                              ),
                              child: Text(
                                isBn ? cat['labelBn']! : cat['labelEn']!,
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
                  const SizedBox(height: 12),

                  // Hide Expired Deadlines Switch
                  InkWell(
                    onTap: () {
                      setState(() {
                        _hideExpired = !_hideExpired;
                      });
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 24,
                          width: 38,
                          child: Switch(
                            value: _hideExpired,
                            onChanged: (val) {
                              setState(() {
                                _hideExpired = val;
                              });
                            },
                            activeThumbColor: AppColors.primaryGreen,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isBn ? 'মেয়াদোত্তীর্ণ ডেডলাইন লুকান' : 'Hide expired deadlines',
                          style: GoogleFonts.notoSansBengali(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // SPECIAL FEATURE: DEDICATED TAX ASSISTANT PANEL (from DeadlinesView.tsx)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED), // orange-50
                border: Border.all(color: const Color(0xFFFDBA74), width: 1.5), // orange-300
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        color: const Color(0xFFEA580C), // orange-600
                        child: const Icon(Icons.receipt_long, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  color: const Color(0xFFFED7AA), // orange-200
                                  child: Text(
                                    isBn ? 'জাতীয় আয়কর সহকারী' : 'TAX & DEADLINE ASSISTANT',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF7C2D12),
                                    ),
                                  ),
                                ),
                                Text(
                                  isBn ? 'শেষ তারিখ: ৩০ নভেম্বর ২০২৬' : 'Deadline: Nov 30, 2026',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF9A3412),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isBn ? 'বার্ষিক আয়কর রিটার্ন দাখিলের বিশেষ নির্দেশিকা' : 'Annual Income Tax Return Special Filing Guide',
                              style: GoogleFonts.notoSansBengali(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isBn
                        ? 'কাদের জন্য রিটার্ন বাধ্যতামূলক? টিআইএন (TIN) সার্টিফিকেটধারী, মোটরগাড়ি মালিক, সিটি কর্পোরেশনে ট্রেড লাইসেন্সধারী এবং ৫০,০০০+ টাকার সঞ্চয়পত্র ক্রয়কারী ব্যক্তিদের ৩০ নভেম্বরের মধ্যে রিটার্ন জমা দেওয়া বাধ্যতামূলক।'
                        : 'Mandatory filing for TIN holders, vehicle owners, trade license holders, and savings cert purchasers over ৳50,000 before November 30.',
                    style: GoogleFonts.notoSansBengali(
                      fontSize: 12,
                      color: const Color(0xFF431407),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Tax Checklist Strip
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _buildTaxCheckItem(isBn ? 'বেতন বা আয়ের প্রমাণপত্র (Salary Cert)' : 'Salary & Income Proof'),
                      _buildTaxCheckItem(isBn ? 'ব্যাংক হিসাব বিবরণী (Bank Statement)' : 'Bank Statement'),
                      _buildTaxCheckItem(isBn ? 'সঞ্চয়পত্র বা বিনিয়োগ সনদ' : 'Investment & Savings Cert'),
                      _buildTaxCheckItem(isBn ? 'সম্পদ ও দায়ের বিবরণ (Asset Statement)' : 'Asset Statement'),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Actions: Go to eTax NBR Portal & Dishari Tax Guide
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _openLink('https://etaxnbr.gov.bd'),
                        icon: const Icon(Icons.open_in_new, size: 13),
                        label: Text(
                          isBn ? 'ই-ট্যাক্স এনবিআর পোর্টালে যান' : 'Go to eTax NBR Portal',
                          style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEA580C),
                          foregroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ServiceDetailScreen(slug: 'tax-return'),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          backgroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        child: Text(
                          isBn ? 'ট্যাক্স গাইড দেখুন' : 'Dishari Tax Guide',
                          style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Deadlines List
            if (sortedDeadlines.isEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  isBn ? 'কোনো ডেডলাইন পাওয়া যায়নি' : 'No deadlines found',
                  style: GoogleFonts.notoSansBengali(color: AppColors.textMuted),
                ),
              ),
            ] else ...[
              ...sortedDeadlines.map((item) {
                final daysLeft = DeadlineUtils.getDaysLeft(item.deadline);
                final isExpired = daysLeft < 0;
                final isDueToday = daysLeft == 0;
                final isUrgent = item.urgency == 'high' || isDueToday || (daysLeft > 0 && daysLeft <= 3);
                final badgeText = DeadlineUtils.getDaysLeftBadge(daysLeft, isBn: isBn);
                final isReminderOn = _reminderStates[item.id] ?? false;

                // Color configuration
                final Color topBorderColor = isExpired
                    ? Colors.grey.shade400
                    : (isUrgent ? AppColors.primaryRed : AppColors.primaryGreen);

                final Color cardBgColor = isExpired
                    ? const Color(0xFFF9FAFB)
                    : AppColors.bgSurface;

                final Color badgeBgColor = isExpired
                    ? const Color(0xFFF3F4F6)
                    : (isUrgent ? AppColors.lightRed50 : AppColors.lightGreen50);

                final Color badgeTextColor = isExpired
                    ? const Color(0xFF6B7280)
                    : (isUrgent ? AppColors.primaryRed : AppColors.primaryGreen);

                final Color titleColor = isExpired
                    ? const Color(0xFF6B7280)
                    : AppColors.textPrimary;

                final Color descColor = isExpired
                    ? const Color(0xFF9CA3AF)
                    : AppColors.textSecondary;

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBgColor,
                    border: Border(
                      top: BorderSide(
                        color: topBorderColor,
                        width: isExpired ? 2 : 3,
                      ),
                      left: const BorderSide(color: AppColors.border),
                      right: const BorderSide(color: AppColors.border),
                      bottom: const BorderSide(color: AppColors.border),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Days Left Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: badgeBgColor,
                              border: Border.all(
                                color: isExpired
                                    ? Colors.grey.shade300
                                    : (isUrgent ? Colors.red.shade200 : const Color(0xFFA7F3D0)),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isExpired
                                      ? Icons.hourglass_disabled_outlined
                                      : (isUrgent ? Icons.warning_amber : Icons.calendar_today),
                                  size: 11,
                                  color: badgeTextColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  badgeText,
                                  style: GoogleFonts.notoSansBengali(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: badgeTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Calendar date
                          Row(
                            children: [
                              const Icon(Icons.access_time, size: 12, color: AppColors.textMuted),
                              const SizedBox(width: 4),
                              Text(
                                item.deadline,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isExpired
                                      ? const Color(0xFF9CA3AF)
                                      : (isUrgent ? AppColors.primaryRed : AppColors.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      Text(
                        isBn ? item.titleBn : item.titleEn,
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isBn ? item.descriptionBn : item.descriptionEn,
                        style: GoogleFonts.notoSansBengali(
                          fontSize: 11,
                          color: descColor,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Action Buttons Row
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (item.officialLink != null && item.officialLink!.isNotEmpty)
                            OutlinedButton.icon(
                              onPressed: () => _openLink(item.officialLink),
                              icon: const Icon(Icons.open_in_new, size: 12),
                              label: Text(
                                isBn ? 'অফিসিয়াল তথ্য' : 'Official Portal',
                                style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                shape: const RoundedRectangleBorder(),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                            ),
                          ElevatedButton(
                            onPressed: () {
                              final slug = item.category == 'tax'
                                  ? 'tax-return'
                                  : item.category == 'education'
                                      ? 'scholarship'
                                      : 'trade-license';
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ServiceDetailScreen(slug: slug),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isExpired ? Colors.grey.shade600 : AppColors.primaryGreen,
                              foregroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            child: Text(
                              isBn ? 'সেবা বিস্তারিত' : 'View Service',
                              style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                          // Add to Calendar Button
                          OutlinedButton.icon(
                            onPressed: () => _handleAddToCalendar(item, isBn),
                            icon: const Icon(Icons.calendar_month_outlined, size: 12),
                            label: Text(
                              isBn ? 'ক্যালেন্ডারে যোগ করুন' : 'Add to Calendar',
                              style: GoogleFonts.notoSansBengali(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textPrimary,
                              backgroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                          ),
                          // Local 3-Day Reminder Button
                          OutlinedButton.icon(
                            onPressed: isExpired ? null : () => _handleToggleReminder(item, isBn),
                            icon: Icon(
                              isReminderOn ? Icons.notifications_active : Icons.notifications_none,
                              size: 12,
                              color: isReminderOn ? AppColors.primaryGreen : AppColors.textSecondary,
                            ),
                            label: Text(
                              isReminderOn
                                  ? (isBn ? 'রিমাইন্ডার সক্রিয়' : 'Reminder Active')
                                  : (isBn ? '৩ দিন আগে রিমাইন্ডার' : '3-Day Reminder'),
                              style: GoogleFonts.notoSansBengali(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isReminderOn ? AppColors.primaryGreen : AppColors.textSecondary,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isReminderOn ? AppColors.primaryGreen : AppColors.textPrimary,
                              backgroundColor: isReminderOn ? AppColors.lightGreen50 : Colors.white,
                              shape: const RoundedRectangleBorder(),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTaxCheckItem(String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle, size: 14, color: Color(0xFFEA580C)),
        const SizedBox(width: 5),
        Text(
          text,
          style: GoogleFonts.notoSansBengali(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF431407),
          ),
        ),
      ],
    );
  }
}
