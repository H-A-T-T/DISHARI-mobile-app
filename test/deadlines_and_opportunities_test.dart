import 'package:flutter_test/flutter_test.dart';
import 'package:mobileapp/models/deadline.dart';
import 'package:mobileapp/models/opportunity.dart';
import 'package:mobileapp/utils/deadline_utils.dart';

void main() {
  group('TASK A5: Asia/Dhaka Days Left & Deadline Utils', () {
    test('Asia/Dhaka date normalization handles UTC boundary crossings', () {
      // 2026-11-30 17:59:00 UTC -> 23:59:00 in Dhaka (same calendar date 2026-11-30)
      final utcBeforeDhakaMidnight = DateTime.utc(2026, 11, 30, 17, 59, 0);
      final dhakaDate1 = DeadlineUtils.toDhakaDate(utcBeforeDhakaMidnight);
      expect(dhakaDate1.year, 2026);
      expect(dhakaDate1.month, 11);
      expect(dhakaDate1.day, 30);

      // 2026-11-30 18:01:00 UTC -> 00:01:00 on 2026-12-01 in Dhaka (next calendar date!)
      final utcAfterDhakaMidnight = DateTime.utc(2026, 11, 30, 18, 1, 0);
      final dhakaDate2 = DeadlineUtils.toDhakaDate(utcAfterDhakaMidnight);
      expect(dhakaDate2.year, 2026);
      expect(dhakaDate2.month, 12);
      expect(dhakaDate2.day, 1);
    });

    test('Computes days left accurately for expired, due today, and upcoming dates', () {
      const deadlineStr = '2026-11-30';

      // Case 1: Today in Dhaka is 2026-12-01 (Expired by 1 day)
      final dhakaDec1 = DateTime.utc(2026, 11, 30, 20, 0, 0); // 02:00 Dec 1 Dhaka
      expect(DeadlineUtils.getDaysLeft(deadlineStr, now: dhakaDec1), -1);
      expect(
        DeadlineUtils.getDaysLeftBadge(-1, isBn: true),
        'মেয়াদ শেষ',
      );
      expect(
        DeadlineUtils.getDaysLeftBadge(-1, isBn: false),
        'Expired',
      );

      // Case 2: Today in Dhaka is 2026-11-30 (Due today / 0 days)
      final dhakaNov30 = DateTime.utc(2026, 11, 30, 6, 0, 0); // 12:00 Nov 30 Dhaka
      expect(DeadlineUtils.getDaysLeft(deadlineStr, now: dhakaNov30), 0);
      expect(
        DeadlineUtils.getDaysLeftBadge(0, isBn: true),
        'আজ শেষ দিন',
      );
      expect(
        DeadlineUtils.getDaysLeftBadge(0, isBn: false),
        'Due today',
      );

      // Case 3: Today in Dhaka is 2026-11-20 (10 days left)
      final dhakaNov20 = DateTime.utc(2026, 11, 20, 4, 0, 0);
      expect(DeadlineUtils.getDaysLeft(deadlineStr, now: dhakaNov20), 10);
      expect(
        DeadlineUtils.getDaysLeftBadge(10, isBn: true),
        '১০ দিন বাকি',
      );
      expect(
        DeadlineUtils.getDaysLeftBadge(10, isBn: false),
        '10 days left',
      );
    });

    test('Sorts deadlines: upcoming first (soonest first), expired last, with toggle', () {
      final simulatedNow = DateTime.utc(2026, 12, 1, 0, 0, 0); // Dec 1 Dhaka

      final d1 = CitizenDeadline(
        id: 'tax-return',
        titleBn: 'আয়কর রিটার্ন',
        titleEn: 'Tax Return',
        deadline: '2026-11-30', // expired (-1 day)
        category: 'tax',
        urgency: 'high',
        descriptionBn: 'desc',
        descriptionEn: 'desc',
        requiredDocs: [],
      );

      final d2 = CitizenDeadline(
        id: 'scholarship-dec15',
        titleBn: 'উপবৃত্তি',
        titleEn: 'Scholarship',
        deadline: '2026-12-15', // upcoming (+14 days)
        category: 'education',
        urgency: 'medium',
        descriptionBn: 'desc',
        descriptionEn: 'desc',
        requiredDocs: [],
      );

      final d3 = CitizenDeadline(
        id: 'welfare-dec05',
        titleBn: 'সমাজকল্যাণ',
        titleEn: 'Welfare',
        deadline: '2026-12-05', // upcoming (+4 days)
        category: 'welfare',
        urgency: 'high',
        descriptionBn: 'desc',
        descriptionEn: 'desc',
        requiredDocs: [],
      );

      final d4 = CitizenDeadline(
        id: 'old-license',
        titleBn: 'লাইসেন্স',
        titleEn: 'Old License',
        deadline: '2026-10-15', // expired (-47 days)
        category: 'tax',
        urgency: 'normal',
        descriptionBn: 'desc',
        descriptionEn: 'desc',
        requiredDocs: [],
      );

      final list = [d1, d2, d3, d4];

      // Sort with expired included: upcoming soonest first (d3 then d2), expired last (d1 then d4)
      final sortedAll = DeadlineUtils.sortDeadlines(list, now: simulatedNow, hideExpired: false);
      expect(sortedAll.map((d) => d.id).toList(), [
        'welfare-dec05',
        'scholarship-dec15',
        'tax-return',
        'old-license',
      ]);

      // Sort with hideExpired: true
      final sortedUpcomingOnly = DeadlineUtils.sortDeadlines(list, now: simulatedNow, hideExpired: true);
      expect(sortedUpcomingOnly.map((d) => d.id).toList(), [
        'welfare-dec05',
        'scholarship-dec15',
      ]);
    });

    test('Generates valid RFC 5545 iCalendar content with 3-day VALARM', () {
      final deadline = CitizenDeadline(
        id: 'tax-return-test',
        titleBn: 'বার্ষিক আয়কর রিটার্ন ২০২৬',
        titleEn: 'Annual Income Tax Return 2026',
        deadline: '2026-11-30',
        category: 'tax',
        urgency: 'high',
        descriptionBn: 'সকল টিআইএন ধারীর রিটার্ন দাখিল বাধ্যতামূলক।',
        descriptionEn: 'Mandatory return submission for all TIN holders.',
        requiredDocs: ['TIN', 'Salary Cert'],
        officialLink: 'https://etaxnbr.gov.bd',
      );

      final icsBn = DeadlineUtils.generateIcsContent(deadline, isBn: true);
      expect(icsBn.contains('BEGIN:VCALENDAR'), isTrue);
      expect(icsBn.contains('VERSION:2.0'), isTrue);
      expect(icsBn.contains('PRODID:-//Dishari Civic Assistant//Deadlines//EN'), isTrue);
      expect(icsBn.contains('BEGIN:VEVENT'), isTrue);
      expect(icsBn.contains('SUMMARY:বার্ষিক আয়কর রিটার্ন ২০২৬ [দিশারী সরকারি ডেডলাইন]'), isTrue);
      expect(icsBn.contains('DTSTART;VALUE=DATE:20261130'), isTrue);
      expect(icsBn.contains('DTEND;VALUE=DATE:20261130'), isTrue);
      expect(icsBn.contains('BEGIN:VALARM'), isTrue);
      expect(icsBn.contains('TRIGGER:-P3D'), isTrue);
      expect(icsBn.contains('ACTION:DISPLAY'), isTrue);
      expect(icsBn.contains('DESCRIPTION:Reminder: বার্ষিক আয়কর রিটার্ন ২০২৬ এর সরকারি সময়সীমা ঘনিয়ে আসছে!'), isTrue);
      expect(icsBn.contains('END:VALARM'), isTrue);
      expect(icsBn.contains('END:VEVENT'), isTrue);
      expect(icsBn.contains('END:VCALENDAR'), isTrue);

      final icsEn = DeadlineUtils.generateIcsContent(deadline, isBn: false);
      expect(icsEn.contains('SUMMARY:Annual Income Tax Return 2026 [দিশারী সরকারি ডেডলাইন]'), isTrue);
      expect(icsEn.contains('TRIGGER:-P3D'), isTrue);
    });
  });

  group('TASK A5: Opportunity Age and Profile Filtering', () {
    test('OpportunityItem.matchesAge accurately filters age brackets', () {
      // pm-scholarship is '১২-২৫' (12 to 25)
      final pmScholarship = officialOpportunities.firstWhere((o) => o.id == 'pm-scholarship');
      expect(pmScholarship.matchesAge('all'), isTrue);
      expect(pmScholarship.matchesAge('student'), isTrue); // 12-25
      expect(pmScholarship.matchesAge('youth'), isTrue); // 18-35 overlaps 18-25
      expect(pmScholarship.matchesAge('under18'), isTrue); // 0-17 overlaps 12-17
      expect(pmScholarship.matchesAge('senior'), isFalse); // 50+ does NOT overlap 12-25

      // youth-training-loan is '১৮-৩৫' (18 to 35)
      final youthLoan = officialOpportunities.firstWhere((o) => o.id == 'youth-training-loan');
      expect(youthLoan.matchesAge('youth'), isTrue);
      expect(youthLoan.matchesAge('student'), isTrue); // 12-25 overlaps 18-25
      expect(youthLoan.matchesAge('under18'), isFalse); // 0-17 does NOT overlap 18-35
      expect(youthLoan.matchesAge('senior'), isFalse); // 50+ does NOT overlap 18-35

      // probashi-rehab-loan is '২১-৬৫' (21 to 65)
      final probashi = officialOpportunities.firstWhere((o) => o.id == 'probashi-rehab-loan');
      expect(probashi.matchesAge('senior'), isTrue); // 50-120 overlaps 50-65
      expect(probashi.matchesAge('youth'), isTrue); // 18-35 overlaps 21-35
      expect(probashi.matchesAge('under18'), isFalse); // 0-17 does NOT overlap 21-65

      // widow-allowance-gov is '১৮+' (18 to 120)
      final widow = officialOpportunities.firstWhere((o) => o.id == 'widow-allowance-gov');
      expect(widow.matchesAge('senior'), isTrue);
      expect(widow.matchesAge('youth'), isTrue);
      expect(widow.matchesAge('under18'), isFalse);
    });

    test('Multi-attribute matching works in harmony', () {
      // Find items for an unemployed youth in Dhaka with degree
      final results = officialOpportunities.where((item) {
        if (!item.matchesAge('youth')) return false;
        if (!item.targetOccupations.contains('unemployed')) return false;
        return true;
      }).toList();

      expect(results.any((r) => r.id == 'youth-training-loan'), isTrue);
      expect(results.any((r) => r.id == 'sme-cottage-credit'), isTrue);
      expect(results.every((r) => r.matchesAge('youth')), isTrue);
    });
  });
}
