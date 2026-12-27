import 'package:flutter/material.dart';

import '../../../core/utils/qr_code_encoder.dart';

/// CustomPainter rendering a crisp vector QR code with a 4-module quiet zone.
class QrCodePainter extends CustomPainter {
  final QrMatrix matrix;
  final Color moduleColor;
  final Color backgroundColor;

  const QrCodePainter({
    required this.matrix,
    required this.moduleColor,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = backgroundColor;
    canvas.drawRect(Offset.zero & size, bgPaint);

    const quietModules = 4;
    final totalModules = matrix.size + quietModules * 2;
    final cellSize = size.shortestSide / totalModules;
    final offsetX = (size.width - cellSize * totalModules) / 2;
    final offsetY = (size.height - cellSize * totalModules) / 2;

    final fgPaint = Paint()
      ..color = moduleColor
      ..isAntiAlias = false;

    for (var r = 0; r < matrix.size; r++) {
      for (var c = 0; c < matrix.size; c++) {
        if (!matrix.modules[r][c]) continue;
        final rect = Rect.fromLTWH(
          offsetX + (c + quietModules) * cellSize,
          offsetY + (r + quietModules) * cellSize,
          cellSize + 0.15, // Avoid subpixel hairline gaps across devices
          cellSize + 0.15,
        );
        canvas.drawRect(rect, fgPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant QrCodePainter oldDelegate) {
    return oldDelegate.matrix != matrix ||
        oldDelegate.moduleColor != moduleColor ||
        oldDelegate.backgroundColor != backgroundColor;
  }
}

/// Theme-aware widget presenting a scannable dark-on-light QR code
/// using strictly dynamic [ColorScheme] tokens (zero hardcoded colors).
class QrCodeWidget extends StatelessWidget {
  final QrMatrix matrix;
  final double size;

  const QrCodeWidget({super.key, required this.matrix, this.size = 132});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paperColor = isDark ? cs.onSurface : cs.surfaceContainer;
    final inkColor = isDark ? cs.surface : cs.onSurface;

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: paperColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: CustomPaint(
        size: Size(size - 8, size - 8),
        painter: QrCodePainter(
          matrix: matrix,
          moduleColor: inkColor,
          backgroundColor: paperColor,
        ),
      ),
    );
  }
}
