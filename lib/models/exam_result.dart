library exam_result;

/// Models for HSC / SSC exam result verification and Admit Card OCR.

class AdmitCardFields {
  final String? roll;
  final String? registration;
  final String? examYear;
  final String? board;
  final String? examType;
  final String? group;

  const AdmitCardFields({
    this.roll,
    this.registration,
    this.examYear,
    this.board,
    this.examType,
    this.group,
  });

  // Backward-compat aliases
  String? get year => examYear;
  String? get exam => examType;
  String? get reg => registration;

  factory AdmitCardFields.fromJson(Map<String, dynamic> json) {
    return AdmitCardFields(
      roll: json['roll']?.toString().trim(),
      registration: (json['registration'] ?? json['reg_no'] ?? json['reg'])?.toString().trim(),
      examYear: (json['examYear'] ?? json['exam_year'] ?? json['year'])?.toString().trim(),
      board: json['board']?.toString().trim().toLowerCase(),
      examType: (json['examType'] ?? json['exam_name'] ?? json['exam'])?.toString().trim().toLowerCase(),
      group: json['group']?.toString().trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (roll != null) 'roll': roll,
      if (registration != null) 'registration': registration,
      if (examYear != null) 'examYear': examYear,
      if (board != null) 'board': board,
      if (examType != null) 'examType': examType,
      if (group != null) 'group': group,
    };
  }

  bool get isComplete =>
      (roll?.isNotEmpty ?? false) &&
      (registration?.isNotEmpty ?? false) &&
      (board?.isNotEmpty ?? false) &&
      (examYear?.isNotEmpty ?? false);

  AdmitCardFields copyWith({
    String? roll,
    String? registration,
    String? examYear,
    String? board,
    String? examType,
    String? group,
  }) {
    return AdmitCardFields(
      roll: roll ?? this.roll,
      registration: registration ?? this.registration,
      examYear: examYear ?? this.examYear,
      board: board ?? this.board,
      examType: examType ?? this.examType,
      group: group ?? this.group,
    );
  }
}

class SubjectResult {
  final String code;
  final String name;
  final String grade;
  final double gpa;

  const SubjectResult({
    required this.code,
    required this.name,
    required this.grade,
    required this.gpa,
  });

  factory SubjectResult.fromJson(Map<String, dynamic> json) {
    return SubjectResult(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      grade: json['grade']?.toString() ?? '',
      gpa: (json['gpa'] is num)
          ? (json['gpa'] as num).toDouble()
          : double.tryParse(json['gpa']?.toString() ?? '') ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'name': name,
      'grade': grade,
      'gpa': gpa,
    };
  }
}

class HscResult {
  final String studentName;
  final String roll;
  final String registration;
  final String fatherName;
  final String motherName;
  final String group;
  final double gpa;
  final String grade;
  final String resultStatus; // 'passed' | 'failed'
  final List<SubjectResult> subjects;
  final String board;
  final String examYear;
  final String examType;

  const HscResult({
    required this.studentName,
    required this.roll,
    required this.registration,
    required this.fatherName,
    required this.motherName,
    required this.group,
    required this.gpa,
    required this.grade,
    required this.resultStatus,
    required this.subjects,
    required this.board,
    required this.examYear,
    required this.examType,
  });

  // Backward compatibility getters
  String get name => studentName;
  String? get reg => registration;
  String get year => examYear;
  String get exam => examType;
  String get status => resultStatus;

  bool get isPassed => resultStatus.toLowerCase() == 'passed';

  factory HscResult.fromJson(Map<String, dynamic> json) {
    final subList = (json['subjects'] as List<dynamic>?)
            ?.map((s) => SubjectResult.fromJson(s as Map<String, dynamic>))
            .toList() ??
        [];

    final rawGpa = json['gpa'];
    final parsedGpa = (rawGpa is num)
        ? rawGpa.toDouble()
        : double.tryParse(rawGpa?.toString() ?? '') ?? 0.0;

    return HscResult(
      studentName: (json['studentName'] ?? json['name'] ?? json['student_name'])?.toString() ?? '',
      roll: json['roll']?.toString() ?? '',
      registration: (json['registration'] ?? json['reg'] ?? json['reg_no'])?.toString() ?? '',
      fatherName: (json['fatherName'] ?? json['father_name'] ?? json['fathers_name'])?.toString() ?? '',
      motherName: (json['motherName'] ?? json['mother_name'] ?? json['mothers_name'])?.toString() ?? '',
      group: json['group']?.toString() ?? '',
      gpa: parsedGpa,
      grade: json['grade']?.toString() ?? '',
      resultStatus: (json['resultStatus'] ?? json['status'] ?? 'passed').toString().toLowerCase(),
      subjects: subList,
      board: json['board']?.toString() ?? '',
      examYear: (json['examYear'] ?? json['year'] ?? json['exam_year'])?.toString() ?? '',
      examType: (json['examType'] ?? json['exam'] ?? json['exam_name'])?.toString() ?? 'HSC',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'studentName': studentName,
      'roll': roll,
      'registration': registration,
      'fatherName': fatherName,
      'motherName': motherName,
      'group': group,
      'gpa': gpa,
      'grade': grade,
      'resultStatus': resultStatus,
      'subjects': subjects.map((s) => s.toJson()).toList(),
      'board': board,
      'examYear': examYear,
      'examType': examType,
    };
  }
}

class CaptchaSession {
  final String sessionId;
  final String captchaImage;
  final AdmitCardFields confirmedFields;

  const CaptchaSession({
    required this.sessionId,
    required this.captchaImage,
    required this.confirmedFields,
  });

  // Backward-compat alias
  AdmitCardFields get fields => confirmedFields;

  factory CaptchaSession.fromJson(Map<String, dynamic> json) {
    return CaptchaSession(
      sessionId: json['sessionId']?.toString() ?? '',
      captchaImage: json['captchaImage']?.toString() ?? '',
      confirmedFields: json['confirmedFields'] is Map
          ? AdmitCardFields.fromJson(Map<String, dynamic>.from(json['confirmedFields']))
          : (json['fields'] is Map
              ? AdmitCardFields.fromJson(Map<String, dynamic>.from(json['fields']))
              : const AdmitCardFields()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'captchaImage': captchaImage,
      'confirmedFields': confirmedFields.toJson(),
    };
  }
}

class AdmitCardScanResult {
  final AdmitCardFields found;
  final List<String> missing;
  final bool readyToFetch;
  final String? sessionId;
  final String? captchaImage;
  final AdmitCardFields? confirmedFields;
  final String? sessionError;
  final String? error;

  const AdmitCardScanResult({
    required this.found,
    required this.missing,
    required this.readyToFetch,
    this.sessionId,
    this.captchaImage,
    this.confirmedFields,
    this.sessionError,
    this.error,
  });

  // Backward-compat alias
  AdmitCardFields get fields => confirmedFields ?? found;

  factory AdmitCardScanResult.fromJson(Map<String, dynamic> json) {
    final scanResult = json['scanResult'] as Map<String, dynamic>?;
    final foundMap = scanResult?['found'] as Map<String, dynamic>? ?? {};
    final missingList = (scanResult?['missing'] as List?)?.map((e) => e.toString()).toList() ?? [];

    final foundFields = AdmitCardFields.fromJson(foundMap);
    final ready = json['readyToFetch'] == true || (scanResult?['readyToFetch'] == true);

    final session = json['session'] as Map<String, dynamic>?;
    final confirmed = session?['confirmedFields'] is Map
        ? AdmitCardFields.fromJson(Map<String, dynamic>.from(session!['confirmedFields']))
        : null;

    return AdmitCardScanResult(
      found: foundFields,
      missing: missingList,
      readyToFetch: ready,
      sessionId: session?['sessionId']?.toString(),
      captchaImage: session?['captchaImage']?.toString(),
      confirmedFields: confirmed,
      sessionError: session?['error']?.toString(),
      error: json['error']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'scanResult': {
        'found': found.toJson(),
        'missing': missing,
      },
      'readyToFetch': readyToFetch,
      if (sessionId != null)
        'session': {
          'sessionId': sessionId,
          if (captchaImage != null) 'captchaImage': captchaImage,
          if (confirmedFields != null) 'confirmedFields': confirmedFields!.toJson(),
          if (sessionError != null) 'error': sessionError,
        },
      if (error != null) 'error': error,
    };
  }
}
