import 'dart:convert';
import 'dart:typed_data';

/// Error correction tier for ISO/IEC 18004 QR Code encoding.
enum QrErrorCorrectionLevel {
  low(1), // ~7% recovery
  medium(0); // ~15% recovery

  final int formatBits;
  const QrErrorCorrectionLevel(this.formatBits);
}

/// Immutable QR matrix ready for Flutter canvas painting or PDF vector output.
class QrMatrix {
  final int version;
  final int size;
  final QrErrorCorrectionLevel errorCorrectionLevel;
  final int maskPattern;
  final List<List<bool>> modules;

  const QrMatrix({
    required this.version,
    required this.size,
    required this.errorCorrectionLevel,
    required this.maskPattern,
    required this.modules,
  });

  bool isDark(int row, int col) {
    if (row < 0 || row >= size || col < 0 || col >= size) return false;
    return modules[row][col];
  }
}

class _QrVersionSpec {
  final int version;
  final int totalCodewords;
  final int ecPerBlock;
  final int group1Blocks;
  final int group1Data;
  final int group2Blocks;
  final int group2Data;
  final List<int> alignmentCenters;

  const _QrVersionSpec({
    required this.version,
    required this.totalCodewords,
    required this.ecPerBlock,
    required this.group1Blocks,
    required this.group1Data,
    this.group2Blocks = 0,
    this.group2Data = 0,
    this.alignmentCenters = const [],
  });

  int get totalDataCodewords =>
      group1Blocks * group1Data + group2Blocks * group2Data;
}

/// Pure-Dart ISO/IEC 18004 QR Code encoder (Byte mode, Versions 1-10, ECC L/M)
/// with Reed-Solomon GF(256) error correction and optimal mask selection.
class QrCodeEncoder {
  static const Map<int, _QrVersionSpec> _specsMedium = {
    1: _QrVersionSpec(
      version: 1,
      totalCodewords: 26,
      ecPerBlock: 10,
      group1Blocks: 1,
      group1Data: 16,
    ),
    2: _QrVersionSpec(
      version: 2,
      totalCodewords: 44,
      ecPerBlock: 16,
      group1Blocks: 1,
      group1Data: 28,
      alignmentCenters: [6, 18],
    ),
    3: _QrVersionSpec(
      version: 3,
      totalCodewords: 70,
      ecPerBlock: 26,
      group1Blocks: 1,
      group1Data: 44,
      alignmentCenters: [6, 22],
    ),
    4: _QrVersionSpec(
      version: 4,
      totalCodewords: 100,
      ecPerBlock: 18,
      group1Blocks: 2,
      group1Data: 32,
      alignmentCenters: [6, 26],
    ),
    5: _QrVersionSpec(
      version: 5,
      totalCodewords: 134,
      ecPerBlock: 24,
      group1Blocks: 2,
      group1Data: 43,
      alignmentCenters: [6, 30],
    ),
    6: _QrVersionSpec(
      version: 6,
      totalCodewords: 172,
      ecPerBlock: 16,
      group1Blocks: 4,
      group1Data: 27,
      alignmentCenters: [6, 34],
    ),
    7: _QrVersionSpec(
      version: 7,
      totalCodewords: 196,
      ecPerBlock: 18,
      group1Blocks: 4,
      group1Data: 31,
      alignmentCenters: [6, 22, 38],
    ),
    8: _QrVersionSpec(
      version: 8,
      totalCodewords: 242,
      ecPerBlock: 22,
      group1Blocks: 2,
      group1Data: 38,
      group2Blocks: 2,
      group2Data: 39,
      alignmentCenters: [6, 24, 42],
    ),
    9: _QrVersionSpec(
      version: 9,
      totalCodewords: 292,
      ecPerBlock: 22,
      group1Blocks: 3,
      group1Data: 36,
      group2Blocks: 2,
      group2Data: 37,
      alignmentCenters: [6, 26, 46],
    ),
    10: _QrVersionSpec(
      version: 10,
      totalCodewords: 346,
      ecPerBlock: 26,
      group1Blocks: 4,
      group1Data: 43,
      group2Blocks: 1,
      group2Data: 44,
      alignmentCenters: [6, 28, 50],
    ),
  };

  static const Map<int, _QrVersionSpec> _specsLow = {
    1: _QrVersionSpec(
      version: 1,
      totalCodewords: 26,
      ecPerBlock: 7,
      group1Blocks: 1,
      group1Data: 19,
    ),
    2: _QrVersionSpec(
      version: 2,
      totalCodewords: 44,
      ecPerBlock: 10,
      group1Blocks: 1,
      group1Data: 34,
      alignmentCenters: [6, 18],
    ),
    3: _QrVersionSpec(
      version: 3,
      totalCodewords: 70,
      ecPerBlock: 15,
      group1Blocks: 1,
      group1Data: 55,
      alignmentCenters: [6, 22],
    ),
    4: _QrVersionSpec(
      version: 4,
      totalCodewords: 100,
      ecPerBlock: 20,
      group1Blocks: 1,
      group1Data: 80,
      alignmentCenters: [6, 26],
    ),
    5: _QrVersionSpec(
      version: 5,
      totalCodewords: 134,
      ecPerBlock: 26,
      group1Blocks: 1,
      group1Data: 108,
      alignmentCenters: [6, 30],
    ),
    6: _QrVersionSpec(
      version: 6,
      totalCodewords: 172,
      ecPerBlock: 18,
      group1Blocks: 2,
      group1Data: 68,
      alignmentCenters: [6, 34],
    ),
    7: _QrVersionSpec(
      version: 7,
      totalCodewords: 196,
      ecPerBlock: 20,
      group1Blocks: 2,
      group1Data: 78,
      alignmentCenters: [6, 22, 38],
    ),
    8: _QrVersionSpec(
      version: 8,
      totalCodewords: 242,
      ecPerBlock: 24,
      group1Blocks: 2,
      group1Data: 97,
      alignmentCenters: [6, 24, 42],
    ),
    9: _QrVersionSpec(
      version: 9,
      totalCodewords: 292,
      ecPerBlock: 30,
      group1Blocks: 2,
      group1Data: 116,
      alignmentCenters: [6, 26, 46],
    ),
    10: _QrVersionSpec(
      version: 10,
      totalCodewords: 346,
      ecPerBlock: 18,
      group1Blocks: 2,
      group1Data: 68,
      group2Blocks: 2,
      group2Data: 69,
      alignmentCenters: [6, 28, 50],
    ),
  };

  static final List<int> _gfExp = _buildGfExp();
  static final List<int> _gfLog = _buildGfLog(_gfExp);

  static List<int> _buildGfExp() {
    final exp = List<int>.filled(512, 0);
    var value = 1;
    for (var i = 0; i < 255; i++) {
      exp[i] = value;
      value <<= 1;
      if (value >= 256) value ^= 0x11d;
    }
    for (var i = 255; i < 512; i++) {
      exp[i] = exp[i - 255];
    }
    return exp;
  }

  static List<int> _buildGfLog(List<int> exp) {
    final log = List<int>.filled(256, 0);
    for (var i = 0; i < 255; i++) {
      log[exp[i]] = i;
    }
    return log;
  }

  static int _gfMul(int a, int b) {
    if (a == 0 || b == 0) return 0;
    return _gfExp[_gfLog[a] + _gfLog[b]];
  }

  /// Encodes UTF-8 [data] into the smallest fitting QR Code (Versions 1-10).
  static QrMatrix encode(
    String data, {
    QrErrorCorrectionLevel eccLevel = QrErrorCorrectionLevel.medium,
  }) {
    final bytes = utf8.encode(data);
    final table = eccLevel == QrErrorCorrectionLevel.low
        ? _specsLow
        : _specsMedium;

    _QrVersionSpec? selected;
    for (var version = 1; version <= 10; version++) {
      final spec = table[version]!;
      final lengthBits = version <= 9 ? 8 : 16;
      final totalBitsNeeded = 4 + lengthBits + bytes.length * 8;
      if (totalBitsNeeded <= spec.totalDataCodewords * 8) {
        selected = spec;
        break;
      }
    }

    if (selected == null) {
      throw ArgumentError(
        'QR payload length (${bytes.length} bytes) exceeds Version 10 capacity.',
      );
    }

    final dataCodewords = _buildDataCodewords(bytes, selected);
    final finalStream = _interleaveBlocks(dataCodewords, selected);
    final size = 17 + 4 * selected.version;

    // Build base function matrix & reserved mask
    final baseModules = List.generate(
      size,
      (_) => List<bool>.filled(size, false),
    );
    final isFunction = List.generate(
      size,
      (_) => List<bool>.filled(size, false),
    );
    _placeFunctionPatterns(baseModules, isFunction, selected);
    _placeDataBits(baseModules, isFunction, finalStream);

    // Evaluate all 8 mask patterns and select the lowest ISO penalty score.
    var bestMask = 0;
    var bestPenalty = 1 << 30;
    late List<List<bool>> bestGrid;

    for (var mask = 0; mask < 8; mask++) {
      final candidate = List.generate(
        size,
        (r) => List<bool>.from(baseModules[r]),
      );
      _applyMask(candidate, isFunction, mask);
      _placeFormatInfo(candidate, eccLevel, mask);
      if (selected.version >= 7) {
        _placeVersionInfo(candidate, selected.version);
      }
      final penalty = _calculatePenalty(candidate);
      if (penalty < bestPenalty) {
        bestPenalty = penalty;
        bestMask = mask;
        bestGrid = candidate;
      }
    }

    return QrMatrix(
      version: selected.version,
      size: size,
      errorCorrectionLevel: eccLevel,
      maskPattern: bestMask,
      modules: bestGrid,
    );
  }

  static Uint8List _buildDataCodewords(List<int> bytes, _QrVersionSpec spec) {
    final bits = <int>[];
    void appendBits(int value, int count) {
      for (var i = count - 1; i >= 0; i--) {
        bits.add((value >>> i) & 1);
      }
    }

    // Byte mode indicator (0100)
    appendBits(0x4, 4);
    final lengthBits = spec.version <= 9 ? 8 : 16;
    appendBits(bytes.length, lengthBits);
    for (final byte in bytes) {
      appendBits(byte, 8);
    }

    final maxBits = spec.totalDataCodewords * 8;
    // Terminator up to 4 zero bits
    final terminatorLen = (maxBits - bits.length).clamp(0, 4);
    for (var i = 0; i < terminatorLen; i++) {
      bits.add(0);
    }

    // Pad to byte boundary
    while (bits.length % 8 != 0) {
      bits.add(0);
    }

    final codewords = Uint8List(spec.totalDataCodewords);
    var byteIdx = 0;
    for (var i = 0; i < bits.length; i += 8) {
      var val = 0;
      for (var j = 0; j < 8; j++) {
        val = (val << 1) | bits[i + j];
      }
      codewords[byteIdx++] = val;
    }

    // Alternate pad codewords 0xEC and 0x11
    var padToggle = true;
    while (byteIdx < spec.totalDataCodewords) {
      codewords[byteIdx++] = padToggle ? 0xEC : 0x11;
      padToggle = !padToggle;
    }

    return codewords;
  }

  static List<int> _interleaveBlocks(
    Uint8List dataCodewords,
    _QrVersionSpec spec,
  ) {
    final dataBlocks = <List<int>>[];
    final eccBlocks = <List<int>>[];
    var offset = 0;

    for (var b = 0; b < spec.group1Blocks; b++) {
      final block = dataCodewords.sublist(offset, offset + spec.group1Data);
      offset += spec.group1Data;
      dataBlocks.add(block);
      eccBlocks.add(_computeReedSolomon(block, spec.ecPerBlock));
    }

    for (var b = 0; b < spec.group2Blocks; b++) {
      final block = dataCodewords.sublist(offset, offset + spec.group2Data);
      offset += spec.group2Data;
      dataBlocks.add(block);
      eccBlocks.add(_computeReedSolomon(block, spec.ecPerBlock));
    }

    final output = <int>[];
    final maxDataLen = dataBlocks.fold<int>(
      0,
      (prev, block) => block.length > prev ? block.length : prev,
    );
    for (var i = 0; i < maxDataLen; i++) {
      for (final block in dataBlocks) {
        if (i < block.length) output.add(block[i]);
      }
    }
    for (var i = 0; i < spec.ecPerBlock; i++) {
      for (final block in eccBlocks) {
        output.add(block[i]);
      }
    }

    return output;
  }

  static List<int> _computeReedSolomon(List<int> data, int eccCount) {
    var generator = <int>[1];
    for (var i = 0; i < eccCount; i++) {
      final next = List<int>.filled(generator.length + 1, 0);
      final root = _gfExp[i];
      for (var j = 0; j < generator.length; j++) {
        next[j] ^= generator[j];
        next[j + 1] ^= _gfMul(generator[j], root);
      }
      generator = next;
    }

    final remainder = List<int>.filled(eccCount, 0, growable: true);
    for (final byte in data) {
      final factor = byte ^ remainder[0];
      remainder.removeAt(0);
      remainder.add(0);
      if (factor != 0) {
        for (var i = 0; i < eccCount; i++) {
          remainder[i] ^= _gfMul(generator[i + 1], factor);
        }
      }
    }
    return remainder;
  }

  static void _placeFunctionPatterns(
    List<List<bool>> modules,
    List<List<bool>> isFunction,
    _QrVersionSpec spec,
  ) {
    final size = modules.length;

    void setFn(int r, int c, bool dark) {
      if (r < 0 || r >= size || c < 0 || c >= size) return;
      modules[r][c] = dark;
      isFunction[r][c] = true;
    }

    void drawFinder(int topR, int leftC) {
      for (var dr = -1; dr <= 7; dr++) {
        for (var dc = -1; dc <= 7; dc++) {
          final inBounds = dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6;
          if (!inBounds) {
            setFn(topR + dr, leftC + dc, false);
          } else {
            final isOuter = dr == 0 || dr == 6 || dc == 0 || dc == 6;
            final isCenter = dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4;
            setFn(topR + dr, leftC + dc, isOuter || isCenter);
          }
        }
      }
    }

    // Three finder patterns + separators
    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    // Alignment patterns
    final centers = spec.alignmentCenters;
    for (final cr in centers) {
      for (final cc in centers) {
        final overlapsTopLeft = cr <= 8 && cc <= 8;
        final overlapsTopRight = cr <= 8 && cc >= size - 9;
        final overlapsBottomLeft = cr >= size - 9 && cc <= 8;
        if (overlapsTopLeft || overlapsTopRight || overlapsBottomLeft) {
          continue;
        }
        for (var dr = -2; dr <= 2; dr++) {
          for (var dc = -2; dc <= 2; dc++) {
            final dist = dr.abs() > dc.abs() ? dr.abs() : dc.abs();
            setFn(cr + dr, cc + dc, dist != 1);
          }
        }
      }
    }

    // Timing patterns
    for (var i = 8; i < size - 8; i++) {
      final dark = i.isEven;
      if (!isFunction[6][i]) setFn(6, i, dark);
      if (!isFunction[i][6]) setFn(i, 6, dark);
    }

    // Dark module & reserve format info strips
    setFn(size - 8, 8, true);
    for (var i = 0; i <= 8; i++) {
      if (!isFunction[8][i]) setFn(8, i, false);
      if (!isFunction[i][8]) setFn(i, 8, false);
    }
    for (var i = size - 8; i < size; i++) {
      if (!isFunction[8][i]) setFn(8, i, false);
    }
    for (var i = size - 7; i < size; i++) {
      if (!isFunction[i][8]) setFn(i, 8, false);
    }

    // Reserve version info blocks for versions >= 7
    if (spec.version >= 7) {
      for (var i = 0; i < 6; i++) {
        for (var j = 0; j < 3; j++) {
          setFn(i, size - 11 + j, false);
          setFn(size - 11 + j, i, false);
        }
      }
    }
  }

  static void _placeDataBits(
    List<List<bool>> modules,
    List<List<bool>> isFunction,
    List<int> codewords,
  ) {
    final size = modules.length;
    final totalBits = codewords.length * 8;
    var bitIndex = 0;
    var upward = true;

    for (var rightCol = size - 1; rightCol >= 1; rightCol -= 2) {
      if (rightCol == 6) rightCol--; // Skip vertical timing column
      for (var step = 0; step < size; step++) {
        final row = upward ? (size - 1 - step) : step;
        for (var colOffset = 0; colOffset < 2; colOffset++) {
          final col = rightCol - colOffset;
          if (isFunction[row][col]) continue;
          var dark = false;
          if (bitIndex < totalBits) {
            final byte = codewords[bitIndex >>> 3];
            dark = ((byte >>> (7 - (bitIndex & 7))) & 1) == 1;
            bitIndex++;
          }
          modules[row][col] = dark;
        }
      }
      upward = !upward;
    }
  }

  static void _applyMask(
    List<List<bool>> modules,
    List<List<bool>> isFunction,
    int mask,
  ) {
    final size = modules.length;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (isFunction[r][c]) continue;
        final invert = switch (mask) {
          0 => (r + c) % 2 == 0,
          1 => r % 2 == 0,
          2 => c % 3 == 0,
          3 => (r + c) % 3 == 0,
          4 => ((r ~/ 2) + (c ~/ 3)) % 2 == 0,
          5 => ((r * c) % 2) + ((r * c) % 3) == 0,
          6 => (((r * c) % 2) + ((r * c) % 3)) % 2 == 0,
          _ => (((r + c) % 2) + ((r * c) % 3)) % 2 == 0,
        };
        if (invert) modules[r][c] = !modules[r][c];
      }
    }
  }

  static void _placeFormatInfo(
    List<List<bool>> modules,
    QrErrorCorrectionLevel eccLevel,
    int mask,
  ) {
    final size = modules.length;
    final data = (eccLevel.formatBits << 3) | mask;
    var rem = data << 10;
    for (var i = 14; i >= 10; i--) {
      if (((rem >>> i) & 1) == 1) {
        rem ^= 0x537 << (i - 10);
      }
    }
    final formatBits = ((data << 10) | rem) ^ 0x5412;

    bool bitAt(int index) => ((formatBits >>> (14 - index)) & 1) == 1;

    // Top-left horizontal & vertical strips (skipping timing index 6)
    const tlCoords = [
      [8, 0],
      [8, 1],
      [8, 2],
      [8, 3],
      [8, 4],
      [8, 5],
      [8, 7],
      [8, 8],
      [7, 8],
      [5, 8],
      [4, 8],
      [3, 8],
      [2, 8],
      [1, 8],
      [0, 8],
    ];
    for (var i = 0; i < 15; i++) {
      modules[tlCoords[i][0]][tlCoords[i][1]] = bitAt(i);
    }

    // Bottom-left vertical strip (bits 0..6) & top-right horizontal strip (bits 7..14)
    for (var i = 0; i < 7; i++) {
      modules[size - 1 - i][8] = bitAt(i);
    }
    for (var i = 7; i < 15; i++) {
      modules[8][size - 15 + i] = bitAt(i);
    }
    modules[size - 8][8] = true; // Mandatory dark module
  }

  static void _placeVersionInfo(List<List<bool>> modules, int version) {
    final size = modules.length;
    var rem = version << 12;
    for (var i = 17; i >= 12; i--) {
      if (((rem >>> i) & 1) == 1) {
        rem ^= 0x1F25 << (i - 12);
      }
    }
    final versionBits = (version << 12) | rem;

    for (var i = 0; i < 18; i++) {
      final dark = ((versionBits >>> i) & 1) == 1;
      final a = size - 11 + (i % 3);
      final b = i ~/ 3;
      modules[a][b] = dark;
      modules[b][a] = dark;
    }
  }

  static int _calculatePenalty(List<List<bool>> modules) {
    final size = modules.length;
    var penalty = 0;

    // Rule 1: Runs of >= 5 identical modules in rows and columns
    for (var r = 0; r < size; r++) {
      var runColor = modules[r][0];
      var runLen = 1;
      for (var c = 1; c < size; c++) {
        if (modules[r][c] == runColor) {
          runLen++;
        } else {
          if (runLen >= 5) penalty += 3 + (runLen - 5);
          runColor = modules[r][c];
          runLen = 1;
        }
      }
      if (runLen >= 5) penalty += 3 + (runLen - 5);
    }

    for (var c = 0; c < size; c++) {
      var runColor = modules[0][c];
      var runLen = 1;
      for (var r = 1; r < size; r++) {
        if (modules[r][c] == runColor) {
          runLen++;
        } else {
          if (runLen >= 5) penalty += 3 + (runLen - 5);
          runColor = modules[r][c];
          runLen = 1;
        }
      }
      if (runLen >= 5) penalty += 3 + (runLen - 5);
    }

    // Rule 2: 2x2 uniform blocks
    for (var r = 0; r < size - 1; r++) {
      for (var c = 0; c < size - 1; c++) {
        final v = modules[r][c];
        if (v == modules[r][c + 1] &&
            v == modules[r + 1][c] &&
            v == modules[r + 1][c + 1]) {
          penalty += 3;
        }
      }
    }

    // Rule 3: Finder-like patterns
    const patternA = [
      true,
      false,
      true,
      true,
      true,
      false,
      true,
      false,
      false,
      false,
      false,
    ];
    const patternB = [
      false,
      false,
      false,
      false,
      true,
      false,
      true,
      true,
      true,
      false,
      true,
    ];

    bool matches(List<bool> seq, int start, List<bool> target) {
      for (var i = 0; i < target.length; i++) {
        if (seq[start + i] != target[i]) return false;
      }
      return true;
    }

    for (var r = 0; r < size; r++) {
      for (var c = 0; c <= size - 11; c++) {
        if (matches(modules[r], c, patternA) ||
            matches(modules[r], c, patternB)) {
          penalty += 40;
        }
      }
    }

    for (var c = 0; c < size; c++) {
      final col = List<bool>.generate(size, (r) => modules[r][c]);
      for (var r = 0; r <= size - 11; r++) {
        if (matches(col, r, patternA) || matches(col, r, patternB)) {
          penalty += 40;
        }
      }
    }

    // Rule 4: Balance of dark modules
    var darkCount = 0;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (modules[r][c]) darkCount++;
      }
    }
    final total = size * size;
    final pct = (darkCount * 100) / total;
    final prev5 = ((pct / 5).floor() * 5 - 50).abs() ~/ 5;
    final next5 = ((pct / 5).ceil() * 5 - 50).abs() ~/ 5;
    penalty += (prev5 < next5 ? prev5 : next5) * 10;

    return penalty;
  }
}
