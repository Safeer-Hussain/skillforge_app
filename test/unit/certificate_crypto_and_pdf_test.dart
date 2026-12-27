import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:skill_forge_app/core/utils/certificate_crypto_engine.dart';
import 'package:skill_forge_app/core/utils/certificate_pdf_generator.dart';
import 'package:skill_forge_app/core/utils/qr_code_encoder.dart';
import 'package:skill_forge_app/data/models/certificate_model.dart';
import 'package:skill_forge_app/data/repositories/certificate_repository.dart';
import 'package:skill_forge_app/presentation/certificates/cubit/certificate_cubit.dart';

class MockCertificateRepository extends Mock implements CertificateRepository {}

class FakeCertificateModel extends Fake implements CertificateModel {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeCertificateModel());
  });

  group('CertificateCryptoEngine FIPS 180-4 & RFC 4231 Tests', () {
    test('SHA-256 matches official NIST test vectors', () {
      expect(
        CertificateCryptoEngine.sha256Hex(''),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        CertificateCryptoEngine.sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('HMAC-SHA256 matches official RFC 4231 Test Case 2', () {
      expect(
        CertificateCryptoEngine.hmacSha256Hex(
          'Jefe',
          'what do ya want for nothing?',
        ),
        '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
      );
    });

    test('HMAC-SHA256 handles keys longer than 64-byte block size', () {
      final longKey = 'k' * 131;
      final digest = CertificateCryptoEngine.hmacSha256Hex(
        longKey,
        'SkillForge long-key verification payload',
      );
      expect(digest.length, 64);
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(digest), true);
    });

    test('Issues certificate and detects tampering on verification', () {
      final cert = CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-TEST01',
        recipientName: 'Safeer Hussain',
        trackTitle: 'Flutter Engine Internals',
        difficulty: 'Staff/Principal',
        scorePercent: 95,
        xpEarned: 1800,
        issuedAt: DateTime.utc(2026, 12, 27, 10, 0, 0),
      );

      // Authentic raw signature & URI
      expect(CertificateCryptoEngine.verifyCertificate(cert).isValid, true);
      expect(
        CertificateCryptoEngine.verifyCertificate(
          cert,
          uriOrSignature: cert.verificationUri,
        ).isValid,
        true,
      );

      // Tampered digest fails
      final tamperedSig =
          '${cert.hmacSignature.substring(0, 63)}'
          '${cert.hmacSignature.endsWith('0') ? '1' : '0'}';
      final tamperedSigRes = CertificateCryptoEngine.verifyCertificate(
        cert,
        uriOrSignature: tamperedSig,
      );
      expect(tamperedSigRes.isValid, false);

      // Tampered credential payload fails even with original signature
      final alteredCert = cert.copyWith(scorePercent: 100);
      expect(
        CertificateCryptoEngine.verifyCertificate(alteredCert).isValid,
        false,
      );

      // Mismatched URI ID fails
      final wrongIdUri = cert.verificationUri.replaceFirst(
        'SF-CERT-TEST01',
        'SF-CERT-FAKE99',
      );
      expect(
        CertificateCryptoEngine.verifyCertificate(
          cert,
          uriOrSignature: wrongIdUri,
        ).isValid,
        false,
      );

      // Missing sig parameter fails
      expect(
        CertificateCryptoEngine.verifyCertificate(
          cert,
          uriOrSignature:
              'https://skillforge.safeer.dev/verify?id=SF-CERT-TEST01',
        ).isValid,
        false,
      );
    });
  });

  group('QrCodeEncoder ISO/IEC 18004 Tests', () {
    test(
      'Encodes short payload into Version 1 (21x21) with valid patterns',
      () {
        final qr = QrCodeEncoder.encode('HELLO');
        expect(qr.version, 1);
        expect(qr.size, 21);

        // Top-left 7x7 finder corners & center
        expect(qr.isDark(0, 0), true);
        expect(qr.isDark(0, 6), true);
        expect(qr.isDark(6, 0), true);
        expect(qr.isDark(3, 3), true);
        expect(qr.isDark(1, 1), false);

        // Mandatory dark module at (size - 8, 8)
        expect(qr.isDark(qr.size - 8, 8), true);

        // Horizontal timing pattern on row 6 alternates dark/light
        for (var c = 8; c < qr.size - 8; c++) {
          expect(qr.isDark(6, c), c.isEven);
        }
      },
    );

    test('Encodes full HMAC verification URI cleanly into QR Version 7-10', () {
      final cert = CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-FLTR2026',
        recipientName: 'Safeer Hussain',
        trackTitle: 'Flutter Engine & RenderObject Internals',
        difficulty: 'Staff/Principal',
        scorePercent: 96,
        xpEarned: 1800,
        issuedAt: DateTime.utc(2026, 12, 27, 9, 0, 0),
      );

      final qr = QrCodeEncoder.encode(cert.verificationUri);
      expect(qr.version, greaterThanOrEqualTo(7));
      expect(qr.version, lessThanOrEqualTo(10));
      expect(qr.size, 17 + 4 * qr.version);
      expect(qr.isDark(qr.size - 8, 8), true);
      expect(qr.isDark(0, qr.size - 1), true); // Top-right finder outer corner
      expect(qr.isDark(qr.size - 1, 0), true); // Bottom-left finder corner
    });

    test('Throws ArgumentError when payload exceeds Version 10 capacity', () {
      expect(
        () => QrCodeEncoder.encode('X' * 500),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('CertificatePdfGenerator PDF 1.4 Tests', () {
    test('Produces valid binary PDF 1.4 bytes with accurate xref offset', () {
      final cert = CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-PDFTEST',
        recipientName: 'Safeer Hussain',
        trackTitle: 'Distributed Consensus (Raft & Paxos)',
        difficulty: 'Senior',
        scorePercent: 94,
        xpEarned: 1500,
        issuedAt: DateTime.utc(2026, 12, 27, 10, 30, 0),
      );
      final qr = QrCodeEncoder.encode(cert.verificationUri);
      final bytes = CertificatePdfGenerator.generateBytes(cert, qr);
      final pdfText = latin1.decode(bytes);

      expect(pdfText.startsWith('%PDF-1.4\n'), true);
      expect(pdfText.trimRight().endsWith('%%EOF'), true);
      expect(pdfText.contains('SF-CERT-PDFTEST'), true);
      expect(
        pdfText.contains(cert.hmacSignature.toUpperCase().substring(0, 32)),
        true,
      );
      expect(pdfText.contains(cert.verificationUri), true);
      expect(pdfText.contains('/Type /Catalog'), true);
      expect(pdfText.contains('/Type /Page'), true);

      // Verify startxref points directly to 'xref' keyword
      final startXrefMatch = RegExp(r'startxref\n(\d+)\n%%EOF')
          .firstMatch(pdfText);
      expect(startXrefMatch, isNotNull);
      final xrefOffset = int.parse(startXrefMatch!.group(1)!);
      expect(pdfText.substring(xrefOffset, xrefOffset + 4), 'xref');
    });

    test('Exports PDF artifact to filesystem cleanly', () async {
      final tempDir = await Directory.systemTemp.createTemp('sf_cert_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final cert = CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-FILE01',
        recipientName: 'Safeer Hussain',
        trackTitle: 'Clean Architecture Mastery',
        difficulty: 'Senior',
        scorePercent: 92,
        xpEarned: 1200,
        issuedAt: DateTime.utc(2026, 12, 27),
      );
      final qr = QrCodeEncoder.encode(cert.verificationUri);
      final saved = await CertificatePdfGenerator.exportToFile(
        cert,
        qr,
        outputDir: tempDir,
      );

      expect(saved.existsSync(), true);
      expect(await saved.length(), greaterThan(1000));
    });
  });

  group('CertificateModel & CertificateCubit Tests', () {
    late MockCertificateRepository mockRepo;
    late CertificateModel presetCert;

    setUp(() {
      mockRepo = MockCertificateRepository();
      presetCert = CertificateCryptoEngine.issueCertificate(
        customId: 'SF-CERT-PRESET1',
        recipientName: 'Safeer Hussain',
        trackTitle: 'Flutter Engine Pipeline',
        difficulty: 'Staff/Principal',
        scorePercent: 96,
        xpEarned: 1800,
        issuedAt: DateTime.utc(2026, 12, 27, 9, 0, 0),
        isPreset: true,
      );

      when(() => mockRepo.getCertificates())
          .thenAnswer((_) async => [presetCert]);
      when(() => mockRepo.deleteCertificate(any())).thenAnswer((_) async {});
    });

    test('CertificateModel serializes toMap/fromMap and JSON string', () {
      final restored = CertificateModel.fromMap(presetCert.toMap());
      expect(restored, equals(presetCert));

      final decodedJson =
          jsonDecode(presetCert.toJsonString()) as Map<String, dynamic>;
      expect(decodedJson['algorithm'], 'HMAC-SHA256');
      expect(decodedJson['signature'], presetCert.hmacSignature);
      expect(decodedJson['verificationUri'], presetCert.verificationUri);
    });

    test(
      'CertificateCubit loads, issues, verifies, exports & deletes',
      () async {
        final issuedCert = CertificateCryptoEngine.issueCertificate(
          customId: 'SF-CERT-NEW001',
          recipientName: 'Safeer Hussain',
          trackTitle: 'Applied LLM Systems',
          difficulty: 'Senior',
          scorePercent: 91,
          xpEarned: 1400,
          issuedAt: DateTime.utc(2026, 12, 27, 11, 0, 0),
        );

        when(
          () => mockRepo.issueAndSaveCertificate(
            recipientName: any(named: 'recipientName'),
            trackTitle: any(named: 'trackTitle'),
            difficulty: any(named: 'difficulty'),
            scorePercent: any(named: 'scorePercent'),
            xpEarned: any(named: 'xpEarned'),
            issuedAt: any(named: 'issuedAt'),
            customId: any(named: 'customId'),
          ),
        ).thenAnswer((_) async => issuedCert);

        when(
          () => mockRepo.exportCertificatePdf(
            any(),
            outputDir: any(named: 'outputDir'),
          ),
        ).thenAnswer(
          (_) async => CertificateExportOutcome(
            updatedCertificate: issuedCert.copyWith(
              pdfFilePath: '/tmp/SF-CERT-NEW001.pdf',
            ),
            filePath: '/tmp/SF-CERT-NEW001.pdf',
            fileSizeBytes: 24576,
          ),
        );

        final cubit = CertificateCubit(repository: mockRepo);
        await Future.delayed(Duration.zero);

        expect(cubit.state.certificates.length, 1);
        expect(cubit.state.selectedQrMatrix, isNotNull);

        final created = await cubit.issueCertificate(
          recipientName: 'Safeer Hussain',
          trackTitle: 'Applied LLM Systems',
          difficulty: 'Senior',
          scorePercent: 91,
          xpEarned: 1400,
        );
        expect(created, isNotNull);
        expect(cubit.state.certificates.length, 2);
        expect(cubit.state.selectedCertificate?.id, 'SF-CERT-NEW001');

        cubit.verifyInput(issuedCert.verificationUri);
        expect(cubit.state.verificationResult?.isValid, true);

        cubit.verifyInput('invalid_hash_value');
        expect(cubit.state.verificationResult?.isValid, false);

        cubit.clearVerification();
        expect(cubit.state.verificationResult, isNull);

        final outcome = await cubit.exportSelectedPdf();
        expect(outcome?.fileSizeBytes, 24576);
        expect(cubit.state.lastExportedPath, '/tmp/SF-CERT-NEW001.pdf');

        await cubit.deleteCertificate('SF-CERT-NEW001');
        expect(cubit.state.certificates.length, 1);
        expect(cubit.state.selectedCertificate?.id, 'SF-CERT-PRESET1');

        await cubit.close();
      },
    );
  });
}
