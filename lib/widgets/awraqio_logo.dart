import 'package:material_ui/material_ui.dart';

/// Canonical Awraqio brand colors from the uploaded splash spec & SVG.
class AwraqioBrand {
  static const Color splashBg = Color(0xFF0E2D1D);
  static const Color iconBg = Color(0xFF19432D);
  static const Color markWhite = Color(0xFFFFFFFF);
  static const Color taglineSage = Color(0xFFB8C9BF);
  static const Color facetPageEdge = Color(0xFFDCE6E0);
  static const Color facetTopPlane = Color(0xFFB8C9BF);
}

/// Crisp vector-exact static Awraqio emblem drawn natively via [CustomPainter]
/// matching the silhouette and proportions of `assets/logo/awraqio_logo.svg`.
class AwraqioLogo extends StatelessWidget {
  const AwraqioLogo({
    super.key,
    this.size = 32,
    this.color = AwraqioBrand.markWhite,
    this.backgroundColor,
    this.borderRadius = 8,
  });

  final double size;
  final Color color;
  final Color? backgroundColor;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final mark = CustomPaint(
      size: Size(size * (240 / 190), size),
      painter: _AwraqioMarkPainter(color: color),
    );
    if (backgroundColor == null) return mark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      padding: EdgeInsets.all(size * 0.16),
      alignment: Alignment.center,
      child: CustomPaint(
        size: Size.square(size * 0.68),
        painter: _AwraqioMarkPainter(color: color),
      ),
    );
  }
}

/// Shared normalized geometry (`240 x 190`) derived from `logo-zz6efe.svg`.
class AwraqioGeometry {
  static const Size viewBox = Size(240, 190);
  static const double shelfTop = 152;
  static const double shelfHeight = 16;
  static const double shelfLeft = 18;
  static const double shelfRight = 222;

  // Ascending vertical spines flush on `shelfTop`.
  static const Rect book1 = Rect.fromLTWH(32, 92, 30, 60); // ~0.42x max
  static const Rect book2 = Rect.fromLTWH(70, 56, 30, 96); // ~0.66x max
  static const Rect book3 = Rect.fromLTWH(108, 18, 30, 134); // ~0.92x max

  static Path ribbonBridgePath() {
    // Sweeps right from book_3's upper-right shoulder and drops into a V-notched ribbon.
    return Path()
      ..moveTo(132, 24)
      ..cubicTo(156, 20, 169, 34, 169, 54)
      ..lineTo(169, 98)
      ..lineTo(159, 86)
      ..lineTo(149, 98)
      ..lineTo(149, 52)
      ..cubicTo(149, 41, 143, 35, 132, 35);
  }

  static Path rightEdgePath() {
    return Path()
      ..moveTo(178, 34)
      ..quadraticBezierTo(188, 39, 188, 52)
      ..lineTo(188, 108);
  }

  static Path checkmarkPath() {
    return Path()
      ..moveTo(156, 120)
      ..lineTo(174, 138)
      ..lineTo(212, 96);
  }
}

class _AwraqioMarkPainter extends CustomPainter {
  _AwraqioMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / AwraqioGeometry.viewBox.width;
    final scaleY = size.height / AwraqioGeometry.viewBox.height;
    final scale = scaleX < scaleY ? scaleX : scaleY;
    final dx = (size.width - AwraqioGeometry.viewBox.width * scale) / 2;
    final dy = (size.height - AwraqioGeometry.viewBox.height * scale) / 2;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Shelf baseline
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(
          AwraqioGeometry.shelfLeft,
          AwraqioGeometry.shelfTop,
          AwraqioGeometry.shelfRight,
          AwraqioGeometry.shelfTop + AwraqioGeometry.shelfHeight,
        ),
        const Radius.circular(6),
      ),
      fill,
    );

    // Three ascending spines (rounded top, flush bottom)
    for (final rect in const [
      AwraqioGeometry.book1,
      AwraqioGeometry.book2,
      AwraqioGeometry.book3,
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(7),
          topRight: const Radius.circular(7),
        ),
        fill,
      );
    }

    // Hanging V-notched ribbon bridge
    final ribbon = AwraqioGeometry.ribbonBridgePath()..close();
    canvas.drawPath(ribbon, fill);

    // Outer right vertical edge
    final edgePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(AwraqioGeometry.rightEdgePath(), edgePaint);

    // Bold rounded checkmark separated by negative space
    final checkPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(AwraqioGeometry.checkmarkPath(), checkPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AwraqioMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
