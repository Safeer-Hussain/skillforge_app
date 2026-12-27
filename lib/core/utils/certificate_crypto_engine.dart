import 'dart:convert';
import 'dart:typed_data';

import '../../data/models/certificate_model.dart';

/// Pure-Dart FIPS 180-4 SHA-256 and RFC 2104 HMAC-SHA256 engine for
/// client-side certificate signing and tamper-evident URI verification.
class CertificateCryptoEngine {
  /// Default offline device signing key used for deterministic client-side
  /// credential sealing without relying on external cloud KMS infrastructure.
  static const String defaultSigningKey = 'SKILLFORGE-LOCAL-SEAL-KEY-V1';

  /// Base URI host embedded in scannable verification QR codes.
  static const String verificationBaseUri =
      'https://skillforge.safeer.dev/verify';

  static const List<int> _initialHash = [
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];

  static const List<int> _roundConstants = [
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  static int _rotr(int value, int shift) =>
      ((value >>> shift) | (value << (32 - shift))) & 0xffffffff;

  /// Computes a raw 32-byte SHA-256 digest per FIPS 180-4.
  static Uint8List sha256Bytes(List<int> input) {
    final bitLength = input.length * 8;
    final paddedLength = ((input.length + 9 + 63) ~/ 64) * 64;
    final padded = Uint8List(paddedLength);
    padded.setRange(0, input.length, input);
    padded[input.length] = 0x80;

    final lengthView = ByteData.sublistView(padded);
    final highBits = (bitLength ~/ 0x100000000) & 0xffffffff;
    final lowBits = bitLength & 0xffffffff;
    lengthView.setUint32(paddedLength - 8, highBits, Endian.big);
    lengthView.setUint32(paddedLength - 4, lowBits, Endian.big);

    var h0 = _initialHash[0];
    var h1 = _initialHash[1];
    var h2 = _initialHash[2];
    var h3 = _initialHash[3];
    var h4 = _initialHash[4];
    var h5 = _initialHash[5];
    var h6 = _initialHash[6];
    var h7 = _initialHash[7];

    final w = Uint32List(64);
    final chunkData = ByteData.sublistView(padded);

    for (var offset = 0; offset < paddedLength; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = chunkData.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 =
            _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 =
            _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;
      var f = h5;
      var g = h6;
      var h = h7;

      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + _roundConstants[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final digest = Uint8List(32);
    final out = ByteData.sublistView(digest);
    out.setUint32(0, h0, Endian.big);
    out.setUint32(4, h1, Endian.big);
    out.setUint32(8, h2, Endian.big);
    out.setUint32(12, h3, Endian.big);
    out.setUint32(16, h4, Endian.big);
    out.setUint32(20, h5, Endian.big);
    out.setUint32(24, h6, Endian.big);
    out.setUint32(28, h7, Endian.big);
    return digest;
  }

  /// Computes a lowercase hexadecimal SHA-256 digest for UTF-8 text.
  static String sha256Hex(String message) =>
      _bytesToHex(sha256Bytes(utf8.encode(message)));

  /// Computes raw 32-byte HMAC-SHA256 per RFC 2104.
  static Uint8List hmacSha256Bytes(List<int> key, List<int> message) {
    const blockSize = 64;
    var normalizedKey = key.length > blockSize
        ? sha256Bytes(key)
        : Uint8List.fromList(key);

    final keyBlock = Uint8List(blockSize);
    keyBlock.setRange(0, normalizedKey.length, normalizedKey);

    final ipad = Uint8List(blockSize);
    final opad = Uint8List(blockSize);
    for (var i = 0; i < blockSize; i++) {
      ipad[i] = keyBlock[i] ^ 0x36;
      opad[i] = keyBlock[i] ^ 0x5c;
    }

    final innerInput = Uint8List(blockSize + message.length)
      ..setRange(0, blockSize, ipad)
      ..setRange(blockSize, blockSize + message.length, message);
    final innerHash = sha256Bytes(innerInput);

    final outerInput = Uint8List(blockSize + innerHash.length)
      ..setRange(0, blockSize, opad)
      ..setRange(blockSize, blockSize + innerHash.length, innerHash);
    return sha256Bytes(outerInput);
  }

  /// Computes a lowercase 64-char hexadecimal HMAC-SHA256 signature.
  static String hmacSha256Hex(String key, String message) =>
      _bytesToHex(hmacSha256Bytes(utf8.encode(key), utf8.encode(message)));

  /// Constant-time comparison preventing early-exit timing leaks.
  static bool constantTimeEquals(String a, String b) {
    final aUnits = a.toLowerCase().codeUnits;
    final bUnits = b.toLowerCase().codeUnits;
    if (aUnits.length != bUnits.length) return false;
    var diff = 0;
    for (var i = 0; i < aUnits.length; i++) {
      diff |= aUnits[i] ^ bUnits[i];
    }
    return diff == 0;
  }

  /// Canonical serialization bound under the HMAC-SHA256 seal.
  static String buildCanonicalPayload({
    required String id,
    required String recipientName,
    required String trackTitle,
    required String difficulty,
    required int scorePercent,
    required int xpEarned,
    required DateTime issuedAt,
    required String issuerName,
  }) {
    final normalizedDate = issuedAt.toUtc().toIso8601String();
    return [
      id.trim(),
      recipientName.trim(),
      trackTitle.trim(),
      difficulty.trim(),
      scorePercent.toString(),
      xpEarned.toString(),
      normalizedDate,
      issuerName.trim(),
    ].join('|');
  }

  /// Computes the verification URI encoded inside the certificate QR code.
  static String buildVerificationUri({
    required String certificateId,
    required String hmacSignature,
  }) {
    final encodedId = Uri.encodeComponent(certificateId.trim());
    final sig = hmacSignature.trim().toLowerCase();
    return '$verificationBaseUri?id=$encodedId&sig=$sig';
  }

  /// Signs and builds a complete tamper-evident [CertificateModel].
  static CertificateModel issueCertificate({
    required String recipientName,
    required String trackTitle,
    required String difficulty,
    required int scorePercent,
    required int xpEarned,
    DateTime? issuedAt,
    String? customId,
    bool isPreset = false,
    String issuerName = 'SkillForge Engineering Mastery Authority',
    String signingKey = defaultSigningKey,
  }) {
    final timestamp = (issuedAt ?? DateTime.now()).toUtc();
    final safeScore = scorePercent.clamp(0, 100);
    final seedDigest = sha256Hex(
      '${recipientName.trim()}|${trackTitle.trim()}|${timestamp.toIso8601String()}',
    );
    final certId =
        customId ?? 'SF-CERT-${seedDigest.substring(0, 8).toUpperCase()}';

    final canonical = buildCanonicalPayload(
      id: certId,
      recipientName: recipientName,
      trackTitle: trackTitle,
      difficulty: difficulty,
      scorePercent: safeScore,
      xpEarned: xpEarned,
      issuedAt: timestamp,
      issuerName: issuerName,
    );
    final signature = hmacSha256Hex(signingKey, canonical);
    final uri = buildVerificationUri(
      certificateId: certId,
      hmacSignature: signature,
    );

    return CertificateModel(
      id: certId,
      recipientName: recipientName.trim(),
      trackTitle: trackTitle.trim(),
      difficulty: difficulty.trim(),
      scorePercent: safeScore,
      xpEarned: xpEarned,
      issuedAt: timestamp,
      hmacSignature: signature,
      verificationUri: uri,
      isPreset: isPreset,
      issuerName: issuerName,
    );
  }

  /// Recomputes the HMAC-SHA256 seal for [certificate] and checks [input]
  /// (either a raw hex signature or a full scanned verification URI).
  static CertificateVerificationResult verifyCertificate(
    CertificateModel certificate, {
    String? uriOrSignature,
    String signingKey = defaultSigningKey,
  }) {
    final canonical = buildCanonicalPayload(
      id: certificate.id,
      recipientName: certificate.recipientName,
      trackTitle: certificate.trackTitle,
      difficulty: certificate.difficulty,
      scorePercent: certificate.scorePercent,
      xpEarned: certificate.xpEarned,
      issuedAt: certificate.issuedAt,
      issuerName: certificate.issuerName,
    );
    final computed = hmacSha256Hex(signingKey, canonical);

    final rawInput = (uriOrSignature ?? certificate.hmacSignature).trim();
    if (rawInput.isEmpty) {
      return CertificateVerificationResult(
        isValid: false,
        certificateId: certificate.id,
        computedSignature: computed,
        providedSignature: '',
        reason: 'No signature or verification URI was supplied.',
      );
    }

    var candidateSig = rawInput;
    var providedId = certificate.id;

    final parsedUri = Uri.tryParse(rawInput);
    if (parsedUri != null && parsedUri.hasScheme) {
      final querySig = parsedUri.queryParameters['sig'];
      final queryId = parsedUri.queryParameters['id'];
      if (querySig == null || querySig.trim().isEmpty) {
        return CertificateVerificationResult(
          isValid: false,
          certificateId: queryId ?? certificate.id,
          computedSignature: computed,
          providedSignature: '',
          reason: 'Verification URI is missing the required sig parameter.',
        );
      }
      candidateSig = querySig.trim();
      if (queryId != null && queryId.trim().isNotEmpty) {
        providedId = queryId.trim();
      }
      if (providedId != certificate.id) {
        return CertificateVerificationResult(
          isValid: false,
          certificateId: providedId,
          computedSignature: computed,
          providedSignature: candidateSig.toLowerCase(),
          reason:
              'Credential ID mismatch: URI references $providedId instead of ${certificate.id}.',
        );
      }
    }

    final normalizedCandidate = candidateSig.toLowerCase();
    final isMatch = constantTimeEquals(computed, normalizedCandidate);
    final matchesStored = constantTimeEquals(
      certificate.hmacSignature,
      normalizedCandidate,
    );

    if (isMatch && matchesStored) {
      return CertificateVerificationResult(
        isValid: true,
        certificateId: certificate.id,
        computedSignature: computed,
        providedSignature: normalizedCandidate,
        reason: 'HMAC-SHA256 seal verified. Credential payload is authentic.',
      );
    }

    if (!isMatch) {
      return CertificateVerificationResult(
        isValid: false,
        certificateId: certificate.id,
        computedSignature: computed,
        providedSignature: normalizedCandidate,
        reason: 'Signature verification failed. Payload or digest has been altered.',
      );
    }

    return CertificateVerificationResult(
      isValid: false,
      certificateId: certificate.id,
      computedSignature: computed,
      providedSignature: normalizedCandidate,
      reason: 'Stored certificate signature does not match recomputed digest.',
    );
  }

  static String _bytesToHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
