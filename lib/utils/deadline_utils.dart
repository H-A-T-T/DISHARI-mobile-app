import '../models/deadline.dart';

class DeadlineUtils {
  static const Duration dhakaOffset = Duration(hours: 6);

  /// Converts any [DateTime] into a UTC-normalized date corresponding to Asia/Dhaka (UTC+6).
  static DateTime toDhakaDate(DateTime dateTime) {
    final utc = dateTime.toUtc();
    final dhakaTime = utc.add(dhakaOffset);
    return DateTime.utc(dhakaTime.year, dhakaTime.month, dhakaTime.day);
  }

  /// Parses a deadline string in 'YYYY-MM-DD' or 'YYYYMMDD' format into UTC date.
  static DateTime? parseDeadlineDate(String deadline) {
    final clean = deadline.trim();
    if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(clean)) {
      final parts = clean.substring(0, 10).split('-');
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final day = int.tryParse(parts[2]);
      if (year != null && month != null && day != null) {
        return DateTime.utc(year, month, day);
      }
    } else {
      final digits = clean.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length >= 8) {
        final year = int.tryParse(digits.substring(0, 4));
        final month = int.tryParse(digits.substring(4, 6));
        final day = int.tryParse(digits.substring(6, 8));
        if (year != null && month != null && day != null) {
          return DateTime.utc(year, month, day);
        }
      }
    }
    return null;
  }

  /// Calculates remaining days until deadline based on Asia/Dhaka calendar date.
  /// Negative means expired. 0 means due today. Positive means days left.
  static int getDaysLeft(String deadline, {DateTime? now}) {
    final deadlineDate = parseDeadlineDate(deadline);
    if (deadlineDate == null) return 0;
    final today = toDhakaDate(now ?? DateTime.now());
    return deadlineDate.difference(today).inDays;
  }

  /// Converts English integer digits into Bengali digits.
  static String toBanglaNumber(int number) {
    const banglaDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    final sign = number < 0 ? '-' : '';
    final absStr = number.abs().toString();
    final bnStr = absStr.split('').map((char) {
      final d = int.tryParse(char);
      return d != null ? banglaDigits[d] : char;
    }).join('');
    return '$sign$bnStr';
  }

  /// Returns user-facing badge text for remaining time.
  static String getDaysLeftBadge(int daysLeft, {bool isBn = true}) {
    if (daysLeft < 0) {
      return isBn ? 'মেয়াদ শেষ' : 'Expired';
    } else if (daysLeft == 0) {
      return isBn ? 'আজ শেষ দিন' : 'Due today';
    } else {
      final count = isBn ? toBanglaNumber(daysLeft) : daysLeft.toString();
      return isBn ? '$count দিন বাকি' : '$count days left';
    }
  }

  /// Sorts deadlines:
  /// - Upcoming items first (sorted soonest first: 0, 1, 2, ... days left)
  /// - Expired items last (most recently expired first: -1, -2, -3...)
  static List<CitizenDeadline> sortDeadlines(
    List<CitizenDeadline> items, {
    DateTime? now,
    bool hideExpired = false,
  }) {
    final upcoming = <CitizenDeadline>[];
    final expired = <CitizenDeadline>[];

    for (final item in items) {
      final days = getDaysLeft(item.deadline, now: now);
      if (days >= 0) {
        upcoming.add(item);
      } else {
        if (!hideExpired) {
          expired.add(item);
        }
      }
    }

    upcoming.sort((a, b) {
      final daysA = getDaysLeft(a.deadline, now: now);
      final daysB = getDaysLeft(b.deadline, now: now);
      return daysA.compareTo(daysB);
    });

    expired.sort((a, b) {
      final daysA = getDaysLeft(a.deadline, now: now);
      final daysB = getDaysLeft(b.deadline, now: now);
      return daysB.compareTo(daysA); // e.g. -1 comes before -5
    });

    return [...upcoming, ...expired];
  }

  /// Generates RFC 5545 iCalendar (.ics) string matching web DeadlinesView.tsx.
  static String generateIcsContent(CitizenDeadline item, {bool isBn = true}) {
    final title = isBn ? item.titleBn : item.titleEn;
    final desc = isBn ? item.descriptionBn : item.descriptionEn;

    final cleanDate = item.deadline.replaceAll(RegExp(r'[^0-9]'), '');
    final startDate = cleanDate.length >= 8 ? cleanDate.substring(0, 8) : '20261130';
    final endDate = startDate;
    final officialLink = (item.officialLink != null && item.officialLink!.isNotEmpty)
        ? item.officialLink!
        : 'https://dishari.gov.bd';

    final reminderDesc = isBn
        ? 'Reminder: $title এর সরকারি সময়সীমা ঘনিয়ে আসছে!'
        : 'Reminder: Government deadline approaching for $title!';

    return [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Dishari Civic Assistant//Deadlines//EN',
      'BEGIN:VEVENT',
      'SUMMARY:$title [দিশারী সরকারি ডেডলাইন]',
      'DESCRIPTION:$desc \\nঅফিসিয়াল তথ্য: $officialLink',
      'DTSTART;VALUE=DATE:$startDate',
      'DTEND;VALUE=DATE:$endDate',
      'STATUS:CONFIRMED',
      'BEGIN:VALARM',
      'TRIGGER:-P3D',
      'ACTION:DISPLAY',
      'DESCRIPTION:$reminderDesc',
      'END:VALARM',
      'END:VEVENT',
      'END:VCALENDAR',
    ].join('\r\n');
  }
}
