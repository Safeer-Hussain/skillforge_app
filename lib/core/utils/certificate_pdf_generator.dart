import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../data/models/certificate_model.dart';
import 'qr_code_encoder.dart';

/// Pure-Dart vector PDF 1.4 generator producing A4-landscape engineering
/// mastery certificates embedding an HMAC-SHA256 seal and scannable QR code.
class CertificatePdfGenerator {
  static const double pageWidth = 842.0; // A4 Landscape width (pt)
  static const double pageHeight = 595.0; // A4 Landscape height (pt)

  /// Generates valid binary PDF 1.4 bytes with an accurate xref table.
  static Uint8List generateBytes(
    CertificateModel certificate,
    QrMatrix qrMatrix,
  ) {
    final contentStream = _buildContentStream(certificate, qrMatrix);
    final contentBytes = latin1.encode(contentStream);

    final objects = <String>[
      // 1: Catalog
      '<< /Type /Catalog /Pages 2 0 R >>',
      // 2: Pages
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      // 3: Page
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageWidth.toInt()} ${pageHeight.toInt()}] '
          '/Resources << /Font << /F1 4 0 R /F2 5 0 R /F3 6 0 R >> >> '
          '/Contents 7 0 R >>',
      // 4: Helvetica Bold
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>',
      // 5: Helvetica Regular
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
      // 6: Courier Regular (monospace for cryptographic digests)
      '<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>',
      // 7: Page Content Stream
      '<< /Length ${contentBytes.length} >>\nstream\n$contentStream\nendstream',
      // 8: PDF Document Info Metadata
      '<< /Title (${_escapePdfText("SkillForge Certificate - ${certificate.trackTitle}")}) '
          '/Author (${_escapePdfText(certificate.issuerName)}) '
          '/Subject (${_escapePdfText("Verified Credential ${certificate.id} for ${certificate.recipientName}")}) '
          '/Keywords (${_escapePdfText("HMAC-SHA256:${certificate.hmacSignature} URI:${certificate.verificationUri}")}) '
          '/Creator (SkillForge PDF Certificate Engine v1.0) >>',
    ];

    final builder = BytesBuilder(copy: false);
    builder.add(latin1.encode('%PDF-1.4\n'));
    // Binary comment marker per PDF 1.4 specification
    builder.add([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    final offsets = <int>[0]; // Object 0 free entry
    for (var i = 0; i < objects.length; i++) {
      offsets.add(builder.length);
      builder.add(latin1.encode('${i + 1} 0 obj\n${objects[i]}\nendobj\n'));
    }

    final xrefOffset = builder.length;
    builder.add(latin1.encode('xref\n0 ${objects.length + 1}\n'));
    builder.add(latin1.encode('0000000000 65535 f \n'));
    for (var i = 1; i < offsets.length; i++) {
      final padded = offsets[i].toString().padLeft(10, '0');
      builder.add(latin1.encode('$padded 00000 n \n'));
    }

    builder.add(
      latin1.encode(
        'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R /Info 8 0 R >>\n'
        'startxref\n$xrefOffset\n%%EOF\n',
      ),
    );

    return builder.takeBytes();
  }

  /// Writes the generated PDF bytes to disk and returns the saved [File].
  static Future<File> exportToFile(
    CertificateModel certificate,
    QrMatrix qrMatrix, {
    Directory? outputDir,
  }) async {
    final targetDir = outputDir ?? await _resolveDefaultOutputDirectory();
    if (!targetDir.existsSync()) {
      await targetDir.create(recursive: true);
    }

    final bytes = generateBytes(certificate, qrMatrix);
    final filePath = p.join(targetDir.path, certificate.safePdfFileName);
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<Directory> _resolveDefaultOutputDirectory() async {
    try {
      final dbDir = await getDatabasesPath();
      if (dbDir.isNotEmpty) {
        final appParent = Directory(dbDir).parent;
        return Directory(p.join(appParent.path, 'certificates'));
      }
    } catch (_) {
      // Fallback for desktop / unit test environments without sqflite plugin channel
    }
    return Directory(
      p.join(Directory.systemTemp.path, 'skillforge_certificates'),
    );
  }

  static String _buildContentStream(
    CertificateModel certificate,
    QrMatrix qrMatrix,
  ) {
    final buf = StringBuffer();

    // Background obsidian-tinted light paper canvas
    buf.writeln('0.97 0.98 0.99 rg');
    buf.writeln('0 0 842 595 re f');

    // Top dark slate header banner
    buf.writeln('0.06 0.09 0.16 rg');
    buf.writeln('0 492 842 103 re f');

    // Emerald accent stripe under header
    buf.writeln('0.06 0.73 0.51 rg');
    buf.writeln('0 486 842 6 re f');

    // Outer & inner decorative borders
    buf.writeln('0.06 0.09 0.16 RG 2.2 w');
    buf.writeln('24 24 794 547 re S');
    buf.writeln('0.06 0.73 0.51 RG 1.1 w');
    buf.writeln('32 32 778 531 re S');

    // Header brand title & seal badge
    _drawText(
      buf,
      font: 'F1',
      size: 26,
      x: 56,
      y: 542,
      r: 0.95,
      g: 0.97,
      b: 0.99,
      text: 'SKILLFORGE',
    );
    _drawText(
      buf,
      font: 'F2',
      size: 11,
      x: 56,
      y: 520,
      r: 0.58,
      g: 0.64,
      b: 0.72,
      text: 'VERIFIED TECHNICAL MASTERY CREDENTIAL  |  CLIENT-SIDE HMAC-SHA256 SEAL',
    );

    // Top-right gold tier badge box
    buf.writeln('0.96 0.62 0.04 rg');
    buf.writeln('628 518 164 40 re f');
    _drawText(
      buf,
      font: 'F1',
      size: 10,
      x: 644,
      y: 541,
      r: 0.06,
      g: 0.09,
      b: 0.16,
      text: 'CERTIFICATION TIER',
    );
    _drawText(
      buf,
      font: 'F1',
      size: 12,
      x: 644,
      y: 526,
      r: 0.06,
      g: 0.09,
      b: 0.16,
      text: certificate.difficulty.toUpperCase(),
    );

    // Main certificate body (left column)
    _drawText(
      buf,
      font: 'F1',
      size: 11,
      x: 56,
      y: 448,
      r: 0.02,
      g: 0.47,
      b: 0.34,
      text: 'CERTIFICATE OF ENGINEERING ACHIEVEMENT',
    );

    _drawText(
      buf,
      font: 'F2',
      size: 13,
      x: 56,
      y: 420,
      r: 0.39,
      g: 0.45,
      b: 0.55,
      text: 'This certifies that',
    );

    _drawText(
      buf,
      font: 'F1',
      size: 32,
      x: 56,
      y: 380,
      r: 0.06,
      g: 0.09,
      b: 0.16,
      text: certificate.recipientName,
    );

    // Underline under recipient name
    buf.writeln('0.06 0.73 0.51 RG 1.5 w');
    buf.writeln('56 368 m 540 368 l S');

    _drawText(
      buf,
      font: 'F2',
      size: 13,
      x: 56,
      y: 338,
      r: 0.39,
      g: 0.45,
      b: 0.55,
      text: 'has successfully completed the technical mastery benchmark for',
    );

    _drawText(
      buf,
      font: 'F1',
      size: 20,
      x: 56,
      y: 306,
      r: 0.06,
      g: 0.09,
      b: 0.16,
      text: _truncate(certificate.trackTitle, 44),
    );

    // Metrics strip cards
    _drawMetricBox(
      buf,
      x: 56,
      y: 232,
      w: 150,
      h: 54,
      label: 'ASSESSMENT SCORE',
      value: '${certificate.scorePercent}% PASS',
    );
    _drawMetricBox(
      buf,
      x: 222,
      y: 232,
      w: 150,
      h: 54,
      label: 'XP AWARDED',
      value: '+${certificate.xpEarned} XP',
    );
    _drawMetricBox(
      buf,
      x: 388,
      y: 232,
      w: 152,
      h: 54,
      label: 'ISSUED DATE (UTC)',
      value: _formatDate(certificate.issuedAt),
    );

    // Cryptographic seal panel
    buf.writeln('0.93 0.95 0.97 rg');
    buf.writeln('56 72 484 128 re f');
    buf.writeln('0.79 0.84 0.88 RG 0.8 w');
    buf.writeln('56 72 484 128 re S');

    _drawText(
      buf,
      font: 'F1',
      size: 9.5,
      x: 70,
      y: 180,
      r: 0.02,
      g: 0.47,
      b: 0.34,
      text: 'CRYPTOGRAPHIC VERIFICATION SEAL (HMAC-SHA256)',
    );
    _drawText(
      buf,
      font: 'F3',
      size: 9,
      x: 70,
      y: 160,
      r: 0.06,
      g: 0.09,
      b: 0.16,
      text: 'Credential ID: ${certificate.id}',
    );

    final sig = certificate.hmacSignature.toUpperCase();
    final sigLine1 = sig.length > 32 ? sig.substring(0, 32) : sig;
    final sigLine2 = sig.length > 32 ? sig.substring(32) : '';

    _drawText(
      buf,
      font: 'F3',
      size: 8.5,
      x: 70,
      y: 141,
      r: 0.12,
      g: 0.16,
      b: 0.23,
      text: 'Digest [1/2]: $sigLine1',
    );
    if (sigLine2.isNotEmpty) {
      _drawText(
        buf,
        font: 'F3',
        size: 8.5,
        x: 70,
        y: 126,
        r: 0.12,
        g: 0.16,
        b: 0.23,
        text: 'Digest [2/2]: $sigLine2',
      );
    }

    _drawText(
      buf,
      font: 'F2',
      size: 7.5,
      x: 70,
      y: 102,
      r: 0.39,
      g: 0.45,
      b: 0.55,
      text: 'Verification URI:',
    );
    _drawText(
      buf,
      font: 'F3',
      size: 6.5,
      x: 70,
      y: 88,
      r: 0.06,
      g: 0.09,
      b: 0.16,
      text: _truncate(certificate.verificationUri, 84),
    );

    // Vector Verified Seal Emblem (top-right above QR)
    _drawVectorSeal(buf, cx: 682, cy: 382, radius: 52);
    _drawText(
      buf,
      font: 'F1',
      size: 9,
      x: 640,
      y: 312,
      r: 0.02,
      g: 0.47,
      b: 0.34,
      text: 'AUTHENTICATED SEAL',
    );

    // QR Code panel (right column)
    const qrBoxSize = 186.0;
    const qrBoxX = 590.0;
    const qrBoxY = 98.0;
    buf.writeln('1 1 1 rg');
    buf.writeln('$qrBoxX $qrBoxY $qrBoxSize $qrBoxSize re f');
    buf.writeln('0.06 0.09 0.16 RG 1.0 w');
    buf.writeln('$qrBoxX $qrBoxY $qrBoxSize $qrBoxSize re S');

    // Render QR modules inside 4-module quiet zone
    const quietModules = 4;
    final totalModules = qrMatrix.size + quietModules * 2;
    final moduleSize = qrBoxSize / totalModules;

    buf.writeln('0 0 0 rg');
    for (var r = 0; r < qrMatrix.size; r++) {
      for (var c = 0; c < qrMatrix.size; c++) {
        if (!qrMatrix.modules[r][c]) continue;
        final x = qrBoxX + (c + quietModules) * moduleSize;
        final y = qrBoxY + qrBoxSize - (r + quietModules + 1) * moduleSize;
        buf.writeln(
          '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} '
          '${moduleSize.toStringAsFixed(2)} ${moduleSize.toStringAsFixed(2)} re f',
        );
      }
    }

    _drawText(
      buf,
      font: 'F1',
      size: 8.5,
      x: 616,
      y: 78,
      r: 0.06,
      g: 0.09,
      b: 0.16,
      text: 'SCAN QR TO VERIFY HMAC SEAL',
    );

    // Footer authority line
    _drawText(
      buf,
      font: 'F2',
      size: 8.5,
      x: 56,
      y: 44,
      r: 0.39,
      g: 0.45,
      b: 0.55,
      text:
          'Issued by ${certificate.issuerName}  |  Algorithm: RFC 2104 HMAC-SHA256',
    );

    return buf.toString();
  }

  static void _drawMetricBox(
    StringBuffer buf, {
    required double x,
    required double y,
    required double w,
    required double h,
    required String label,
    required String value,
  }) {
    buf.writeln('1 1 1 rg');
    buf.writeln('$x $y $w $h re f');
    buf.writeln('0.79 0.84 0.88 RG 0.8 w');
    buf.writeln('$x $y $w $h re S');
    _drawText(
      buf,
      font: 'F1',
      size: 7.5,
      x: x + 12,
      y: y + 36,
      r: 0.39,
      g: 0.45,
      b: 0.55,
      text: label,
    );
    _drawText(
      buf,
      font: 'F1',
      size: 13.5,
      x: x + 12,
      y: y + 14,
      r: 0.02,
      g: 0.47,
      b: 0.34,
      text: value,
    );
  }

  static void _drawVectorSeal(
    StringBuffer buf, {
    required double cx,
    required double cy,
    required double radius,
  }) {
    // Draw clean octagonal vector seal emblem
    final outer = radius;
    final inner = radius * 0.78;
    buf.writeln('0.06 0.09 0.16 rg');
    _drawOctagon(buf, cx, cy, outer);
    buf.writeln('f');

    buf.writeln('0.06 0.73 0.51 RG 2.0 w');
    _drawOctagon(buf, cx, cy, inner);
    buf.writeln('S');

    // Emerald checkmark vector stroke inside seal
    buf.writeln('0.06 0.73 0.51 RG 4.2 w 1 J 1 j');
    buf.writeln(
      '${(cx - 18).toStringAsFixed(1)} ${(cy - 2).toStringAsFixed(1)} m '
      '${(cx - 4).toStringAsFixed(1)} ${(cy - 16).toStringAsFixed(1)} l '
      '${(cx + 20).toStringAsFixed(1)} ${(cy + 14).toStringAsFixed(1)} l S',
    );
    buf.writeln('0 J 0 j');
  }

  static void _drawOctagon(StringBuffer buf, double cx, double cy, double r) {
    // Precomputed octagon vertices (0, 45, 90... degrees rotated by 22.5 deg)
    const cosVals = [
      0.9239,
      0.3827,
      -0.3827,
      -0.9239,
      -0.9239,
      -0.3827,
      0.3827,
      0.9239,
    ];
    const sinVals = [
      0.3827,
      0.9239,
      0.9239,
      0.3827,
      -0.3827,
      -0.9239,
      -0.9239,
      -0.3827,
    ];
    for (var i = 0; i < 8; i++) {
      final px = (cx + r * cosVals[i]).toStringAsFixed(2);
      final py = (cy + r * sinVals[i]).toStringAsFixed(2);
      buf.writeln('$px $py ${i == 0 ? "m" : "l"}');
    }
    buf.writeln('h');
  }

  static void _drawText(
    StringBuffer buf, {
    required String font,
    required double size,
    required double x,
    required double y,
    required double r,
    required double g,
    required double b,
    required String text,
  }) {
    buf.writeln('BT');
    buf.writeln('/$font $size Tf');
    buf.writeln('$r $g $b rg');
    buf.writeln('1 0 0 1 $x $y Tm');
    buf.writeln('(${_escapePdfText(text)}) Tj');
    buf.writeln('ET');
  }

  static String _escapePdfText(String input) {
    final ascii = input.replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return ascii
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }

  static String _truncate(String value, int maxLen) {
    if (value.length <= maxLen) return value;
    return '${value.substring(0, maxLen - 3)}...';
  }

  static String _formatDate(DateTime date) {
    final utc = date.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';
  }
}
