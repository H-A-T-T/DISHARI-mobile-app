class UserProfile {
  final int? id;
  final String fullName;
  final String phone;
  final String? email;
  final String citizenId;
  final String? district;
  final String? nid;
  final String? occupation;

  UserProfile({
    this.id,
    required this.fullName,
    required this.phone,
    this.email,
    required this.citizenId,
    this.district,
    this.nid,
    this.occupation,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      fullName: json['full_name'] ?? json['fullName'] ?? '',
      phone: json['phone'] ?? '',
      email: json['email'],
      citizenId: json['citizen_id'] ?? json['citizenId'] ?? 'BD-USER-782',
      district: json['district']?.toString(),
      nid: json['nid']?.toString() ?? json['id_number']?.toString() ?? json['nid_number']?.toString(),
      occupation: json['occupation']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'phone': phone,
      'email': email,
      'citizen_id': citizenId,
      if (district != null) 'district': district,
      if (nid != null) 'nid': nid,
      if (occupation != null) 'occupation': occupation,
    };
  }

  UserProfile copyWith({
    int? id,
    String? fullName,
    String? phone,
    String? email,
    String? citizenId,
    String? district,
    String? nid,
    String? occupation,
  }) {
    return UserProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      citizenId: citizenId ?? this.citizenId,
      district: district ?? this.district,
      nid: nid ?? this.nid,
      occupation: occupation ?? this.occupation,
    );
  }
}

