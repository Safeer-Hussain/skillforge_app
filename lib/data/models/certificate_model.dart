import 'dart:convert';

/// Persisted model representing a cryptographically signed digital credential.
class CertificateModel {
  final String id;
  final String recipientName;
  final String trackTitle;
  final String difficulty;
  final int scorePercent;
  final int xpEarned;
  final DateTime issuedAt;
  final String hmacSignature;
  final String verificationUri;
  final String? pdfFilePath;
  final bool isPreset;
  final String issuerName;

  const CertificateModel({
    required this.id,
    required this.recipientName,
    required this.trackTitle,
    required this.difficulty,
    required this.scorePercent,
    required this.xpEarned,
    required this.issuedAt,
    required this.hmacSignature,
    required this.verificationUri,
    this.pdfFilePath,
    this.isPreset = false,
    this.issuerName = 'SkillForge Engineering Mastery Authority',
  });

  /// Short uppercase digest segment suitable for compact display badges.
  String get shortSignature {
    if (hmacSignature.length <= 16) return hmacSignature.toUpperCase();
    return hmacSignature.substring(0, 16).toUpperCase();
  }

  /// Safe filename derived from credential ID.
  String get safePdfFileName {
    final sanitized = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return 'SkillForge_${sanitized}_Certificate.pdf';
  }

  CertificateModel copyWith({
    String? id,
    String? recipientName,
    String? trackTitle,
    String? difficulty,
    int? scorePercent,
    int? xpEarned,
    DateTime? issuedAt,
    String? hmacSignature,
    String? verificationUri,
    String? pdfFilePath,
    bool? isPreset,
    String? issuerName,
  }) {
    return CertificateModel(
      id: id ?? this.id,
      recipientName: recipientName ?? this.recipientName,
      trackTitle: trackTitle ?? this.trackTitle,
      difficulty: difficulty ?? this.difficulty,
      scorePercent: scorePercent ?? this.scorePercent,
      xpEarned: xpEarned ?? this.xpEarned,
      issuedAt: issuedAt ?? this.issuedAt,
      hmacSignature: hmacSignature ?? this.hmacSignature,
      verificationUri: verificationUri ?? this.verificationUri,
      pdfFilePath: pdfFilePath ?? this.pdfFilePath,
      isPreset: isPreset ?? this.isPreset,
      issuerName: issuerName ?? this.issuerName,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'recipientName': recipientName,
      'trackTitle': trackTitle,
      'difficulty': difficulty,
      'scorePercent': scorePercent,
      'xpEarned': xpEarned,
      'issuedAt': issuedAt.toUtc().toIso8601String(),
      'hmacSignature': hmacSignature,
      'verificationUri': verificationUri,
      'pdfFilePath': pdfFilePath,
      'isPreset': isPreset ? 1 : 0,
      'issuerName': issuerName,
    };
  }

  factory CertificateModel.fromMap(Map<String, dynamic> map) {
    return CertificateModel(
      id: map['id'] as String,
      recipientName: map['recipientName'] as String,
      trackTitle: map['trackTitle'] as String,
      difficulty: map['difficulty'] as String? ?? 'Senior',
      scorePercent: (map['scorePercent'] as num).toInt(),
      xpEarned: (map['xpEarned'] as num?)?.toInt() ?? 500,
      issuedAt: DateTime.parse(map['issuedAt'] as String).toUtc(),
      hmacSignature: map['hmacSignature'] as String,
      verificationUri: map['verificationUri'] as String,
      pdfFilePath: map['pdfFilePath'] as String?,
      isPreset: (map['isPreset'] as int?) == 1,
      issuerName:
          map['issuerName'] as String? ??
          'SkillForge Engineering Mastery Authority',
    );
  }

  /// Exports canonical JSON metadata for clipboard sharing or external audit.
  String toJsonString() {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'credentialId': id,
      'recipientName': recipientName,
      'trackTitle': trackTitle,
      'difficulty': difficulty,
      'scorePercent': scorePercent,
      'xpEarned': xpEarned,
      'issuedAtUtc': issuedAt.toUtc().toIso8601String(),
      'issuerName': issuerName,
      'algorithm': 'HMAC-SHA256',
      'signature': hmacSignature,
      'verificationUri': verificationUri,
    });
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CertificateModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          recipientName == other.recipientName &&
          trackTitle == other.trackTitle &&
          difficulty == other.difficulty &&
          scorePercent == other.scorePercent &&
          xpEarned == other.xpEarned &&
          issuedAt.toUtc().toIso8601String() ==
              other.issuedAt.toUtc().toIso8601String() &&
          hmacSignature == other.hmacSignature &&
          verificationUri == other.verificationUri &&
          pdfFilePath == other.pdfFilePath &&
          issuerName == other.issuerName;

  @override
  int get hashCode =>
      id.hashCode ^
      recipientName.hashCode ^
      trackTitle.hashCode ^
      scorePercent.hashCode ^
      hmacSignature.hashCode;
}

/// Result produced when verifying a credential hash or scanned QR URI.
class CertificateVerificationResult {
  final bool isValid;
  final String certificateId;
  final String computedSignature;
  final String providedSignature;
  final String reason;

  const CertificateVerificationResult({
    required this.isValid,
    required this.certificateId,
    required this.computedSignature,
    required this.providedSignature,
    required this.reason,
  });
}
