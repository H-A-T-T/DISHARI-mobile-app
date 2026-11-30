import '../config/constants.dart';

/// Validation helpers for Dishari citizen inputs matching web rules.
class ValidationUtils {
  /// Validates a Bangladeshi mobile phone number.
  /// Accepts formats: `01XXXXXXXXX` (11 digits) or `+8801XXXXXXXXX` (14 characters),
  /// or with spaces/dashes, in English or Bengali numerals.
  /// Returns an error string if invalid, or `null` if valid.
  static String? validateBdPhone(String? value, {bool isBn = true}) {
    if (value == null || value.trim().isEmpty) {
      return isBn ? 'মোবাইল নম্বর লিখুন' : 'Please enter mobile number';
    }

    final raw = AppConstants.toEnglishNumber(value.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    
    // Pattern: optional +88 or 88, followed by 01, then 3-9, then 8 digits
    final bdPhoneRegex = RegExp(r'^(?:\+?88)?(01[3-9]\d{8})$');
    if (!bdPhoneRegex.hasMatch(raw)) {
      return isBn
          ? 'সঠিক ১১ ডিজিটের মোবাইল নম্বর দিন (যেমন: 017XXXXXXXX)'
          : 'Enter valid 11-digit mobile number (e.g. 017XXXXXXXX)';
    }

    return null;
  }

  /// Normalizes a valid BD phone number to the standard 11-digit format `01XXXXXXXXX`.
  static String normalizeBdPhone(String value) {
    final raw = AppConstants.toEnglishNumber(value.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    final match = RegExp(r'^(?:\+?88)?(01[3-9]\d{8})$').firstMatch(raw);
    if (match != null) {
      return match.group(1)!;
    }
    return raw;
  }

  /// Validates a Bangladesh National ID (NID) number.
  /// Accepted official lengths: 10 digits (Smart NID), 13 digits (Old NID), or 17 digits (Birth year + 13-digit NID).
  /// Returns an error string if invalid, or `null` if valid.
  static String? validateNid(String? value, {bool isBn = true}) {
    if (value == null || value.trim().isEmpty) {
      return isBn ? 'এনআইডি নম্বর লিখুন' : 'Please enter NID number';
    }

    final raw = AppConstants.toEnglishNumber(value.trim()).replaceAll(RegExp(r'[\s\-]'), '');
    final isDigitsOnly = RegExp(r'^\d+$').hasMatch(raw);

    if (!isDigitsOnly || (raw.length != 10 && raw.length != 13 && raw.length != 17)) {
      return isBn
          ? 'এনআইডি অবশ্যই ১০, ১৩ অথবা ১৭ সংখ্যার হতে হবে'
          : 'NID must be 10, 13, or 17 digits';
    }

    return null;
  }

  /// Validates password length (at least 6 characters, matching web rule).
  static String? validatePassword(String? value, {bool isBn = true}) {
    if (value == null || value.isEmpty) {
      return isBn ? 'পাসওয়ার্ড লিখুন' : 'Please enter password';
    }

    if (value.length < 6) {
      return isBn
          ? 'পাসওয়ার্ড অন্তত ৬ অক্ষরের হতে হবে'
          : 'Password must be at least 6 characters';
    }

    return null;
  }

  /// Validates password confirmation match.
  static String? validatePasswordMatch(String? password, String? confirmPassword, {bool isBn = true}) {
    if (confirmPassword == null || confirmPassword.isEmpty) {
      return isBn ? 'পাসওয়ার্ড নিশ্চিত করুন' : 'Confirm your password';
    }

    if (password != confirmPassword) {
      return isBn ? 'উভয় পাসওয়ার্ড একই হতে হবে' : 'Passwords do not match';
    }

    return null;
  }

  /// Validates email address format.
  static String? validateEmail(String? value, {bool isBn = true, bool isOptional = false}) {
    if (value == null || value.trim().isEmpty) {
      if (isOptional) return null;
      return isBn ? 'ইমেইল ঠিকানা লিখুন' : 'Please enter email address';
    }

    final trimmed = value.trim();
    final emailRegex = RegExp(r'^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+$');
    if (!emailRegex.hasMatch(trimmed)) {
      return isBn ? 'সঠিক ইমেইল ঠিকানা প্রদান করুন' : 'Please enter a valid email address';
    }

    return null;
  }
}
