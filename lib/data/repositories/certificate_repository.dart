import 'dart:io';

import 'package:sqflite/sqflite.dart';

import '../../core/utils/certificate_crypto_engine.dart';
import '../../core/utils/certificate_pdf_generator.dart';
import '../../core/utils/qr_code_encoder.dart';
import '../datasources/local_database.dart';
import '../models/certificate_model.dart';

/// Metadata returned after generating and saving a verified PDF certificate.
class CertificateExportOutcome {
  final CertificateModel updatedCertificate;
  final String filePath;
  final int fileSizeBytes;

  const CertificateExportOutcome({
    required this.updatedCertificate,
    required this.filePath,
    required this.fileSizeBytes,
  });
}

/// Offline-first SQLite repository for issuing, verifying, and exporting
/// HMAC-SHA256 signed digital mastery certificates with QR verification hashes.
class CertificateRepository {
  final AppDatabase database;

  CertificateRepository({required this.database});

  Future<Database> _getDb() async {
    final db = await database.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS certificates (
        id TEXT PRIMARY KEY,
        recipientName TEXT,
        trackTitle TEXT,
        difficulty TEXT,
        scorePercent INTEGER,
        xpEarned INTEGER,
        issuedAt TEXT,
        hmacSignature TEXT,
        verificationUri TEXT,
        pdfFilePath TEXT,
        isPreset INTEGER,
        issuerName TEXT
      )
    ''');
    return db;
  }

  /// Loads issued credentials from SQLite, seeding two authenticated presets
  /// on first run so the studio renders valid HMAC-SHA256 proofs immediately.
  Future<List<CertificateModel>> getCertificates() async {
    final db = await _getDb();
    final rows = await db.query(
      'certificates',
      orderBy: 'issuedAt DESC, isPreset DESC',
    );

    if (rows.isEmpty) {
      final seeded = buildSeededCertificates();
      final batch = db.batch();
      for (final cert in seeded) {
        batch.insert(
          'certificates',
          cert.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
      return seeded;
    }

    return rows.map((r) => CertificateModel.fromMap(r)).toList();
  }

  /// Signs and persists a new digital credential record into SQLite.
  Future<CertificateModel> issueAndSaveCertificate({
    required String recipientName,
    required String trackTitle,
    required String difficulty,
    required int scorePercent,
    required int xpEarned,
    DateTime? issuedAt,
    String? customId,
  }) async {
    final cert = CertificateCryptoEngine.issueCertificate(
      recipientName: recipientName,
      trackTitle: trackTitle,
      difficulty: difficulty,
      scorePercent: scorePercent,
      xpEarned: xpEarned,
      issuedAt: issuedAt,
      customId: customId,
      isPreset: false,
    );

    final db = await _getDb();
    await db.insert(
      'certificates',
      cert.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return cert;
  }

  /// Renders a vector PDF 1.4 document with embedded QR verification code,
  /// saves it to local storage, and updates the stored `pdfFilePath`.
  Future<CertificateExportOutcome> exportCertificatePdf(
    CertificateModel certificate, {
    Directory? outputDir,
  }) async {
    final qrMatrix = QrCodeEncoder.encode(certificate.verificationUri);
    final savedFile = await CertificatePdfGenerator.exportToFile(
      certificate,
      qrMatrix,
      outputDir: outputDir,
    );
    final sizeBytes = await savedFile.length();
    final updated = certificate.copyWith(pdfFilePath: savedFile.path);

    final db = await _getDb();
    await db.update(
      'certificates',
      {'pdfFilePath': savedFile.path},
      where: 'id = ?',
      whereArgs: [certificate.id],
    );

    return CertificateExportOutcome(
      updatedCertificate: updated,
      filePath: savedFile.path,
      fileSizeBytes: sizeBytes,
    );
  }

  /// Deletes a user-issued certificate while protecting built-in presets.
  Future<void> deleteCertificate(String id) async {
    final db = await _getDb();
    await db.delete(
      'certificates',
      where: 'id = ? AND isPreset = 0',
      whereArgs: [id],
    );
  }

  /// Builds genuinely signed default mastery certificates.
  List<CertificateModel> buildSeededCertificates() {
    return [
      CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-FLTR2026',
        recipientName: 'Safeer Hussain',
        trackTitle: 'Flutter Engine & RenderObject Internals',
        difficulty: 'Staff/Principal',
        scorePercent: 96,
        xpEarned: 1800,
        issuedAt: DateTime.utc(2026, 12, 27, 9, 0, 0),
        isPreset: true,
      ),
      CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-SYS2026A',
        recipientName: 'Safeer Hussain',
        trackTitle: 'Scalable Distributed Systems & Consensus',
        difficulty: 'Senior',
        scorePercent: 92,
        xpEarned: 1450,
        issuedAt: DateTime.utc(2026, 12, 12, 12, 0, 0),
        isPreset: true,
      ),
    ];
  }
}
