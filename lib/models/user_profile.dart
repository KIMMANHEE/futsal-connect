import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

/// Firestore `users/{uid}` 문서에 대응하는 사용자 프로필 모델.
///
/// 주발/포지션은 enum의 name 문자열로 저장하고, 생성 시각은 서버 타임스탬프로
/// 기록한다.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.foot,
    required this.position,
    this.age,
    this.heightCm,
    this.weightKg,
    this.photoUrl,
    this.createdAt,
  });

  final String uid;
  final String name;
  final String email;
  final Foot foot;
  final Position position;
  final int? age;
  final int? heightCm;
  final int? weightKg;

  /// 프로필 사진 다운로드 URL(없으면 null). Storage 업로드 후 별도로 저장된다.
  /// `toMap`에는 포함하지 않아 프로필 수정 저장 시 사진이 지워지지 않는다.
  final String? photoUrl;
  final DateTime? createdAt;

  /// "수비 • 오른발 • 178cm" 형태의 메타 문자열 (값이 있을 때만 조합).
  String get metaLine {
    final parts = <String>[position.label, foot.label];
    if (heightCm != null) parts.add('${heightCm}cm');
    if (age != null) parts.add('$age세');
    return parts.join(' • ');
  }

  /// Firestore 저장용 맵.
  ///
  /// createdAt(가입 시각)은 문서가 없을 때(최초 생성)만 서버 타임스탬프로 기록한다.
  /// 프로필 수정 시에는 기존 profile(createdAt이 채워진 상태)로 저장하므로
  /// merge 업데이트에서 createdAt이 빠져 가입 시각이 보존된다.
  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'foot': foot.name,
        'position': position.name,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        if (createdAt == null) 'createdAt': FieldValue.serverTimestamp(),
      };

  /// Firestore 문서에서 복원. 알 수 없는 enum 값은 기본값으로 대체한다.
  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    Foot parseFoot(Object? v) {
      if (v is String) {
        try {
          return Foot.values.byName(v);
        } catch (_) {}
      }
      return Foot.right;
    }

    Position parsePosition(Object? v) {
      if (v is String) {
        try {
          return Position.values.byName(v);
        } catch (_) {}
      }
      return Position.defender;
    }

    return UserProfile(
      uid: uid,
      name: (map['name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      foot: parseFoot(map['foot']),
      position: parsePosition(map['position']),
      age: (map['age'] as num?)?.toInt(),
      heightCm: (map['heightCm'] as num?)?.toInt(),
      weightKg: (map['weightKg'] as num?)?.toInt(),
      photoUrl: (map['photoUrl'] as String?),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
