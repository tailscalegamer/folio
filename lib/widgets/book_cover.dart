import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../theme/folio_theme.dart';

class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.book,
    this.width = 96,
    this.height = 142,
    this.showFormatBadge = true,
    this.borderRadius = 10,
  });

  final Book book;
  final double width;
  final double height;
  final bool showFormatBadge;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final primary = Color(book.coverPrimaryHex);
    final accent = Color(book.coverAccentHex);
    final compact = width < 82;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(primary, Colors.white, 0.08)!,
            primary,
            Color.lerp(primary, Colors.black, 0.25)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Subtle book spine crease
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: width * 0.11,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.28),
                      Colors.white.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Artistic motif
            CustomPaint(
              painter: _CoverMotifPainter(motif: book.coverMotif, accent: accent),
            ),
            // Embossed inner frame
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(compact ? 5 : 8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular((borderRadius - 3).clamp(2, 12)),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.38),
                      width: 0.8,
                    ),
                  ),
                ),
              ),
            ),
            // Title & Author
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 9 : 13,
                compact ? 9 : 14,
                compact ? 7 : 10,
                compact ? 8 : 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    book.title,
                    maxLines: compact ? 3 : 4,
                    overflow: TextOverflow.ellipsis,
                    style: FolioTheme.editorialSerif.copyWith(
                      color: const Color(0xFFFFF8EC),
                      fontSize: compact ? 9.5 : (width > 125 ? 15.5 : 11.8),
                      fontWeight: FontWeight.w700,
                      height: 1.12,
                    ),
                  ),
                  Text(
                    book.author.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent.withValues(alpha: 0.92),
                      fontSize: compact ? 6.5 : (width > 125 ? 8.5 : 7.2),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
            if (showFormatBadge && !compact)
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    book.format.icon,
                    size: 11,
                    color: const Color(0xFFFFF8EC),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CoverMotifPainter extends CustomPainter {
  _CoverMotifPainter({required this.motif, required this.accent});

  final CoverMotif motif;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final fill = Paint()
      ..color = accent.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;

    switch (motif) {
      case CoverMotif.arch:
        final rect = Rect.fromLTWH(
          size.width * 0.22,
          size.height * 0.42,
          size.width * 0.56,
          size.height * 0.72,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.28)),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(6),
            Radius.circular(size.width * 0.22),
          ),
          fill,
        );
        break;
      case CoverMotif.botanical:
        final center = Offset(size.width * 0.72, size.height * 0.65);
        for (int i = 0; i < 6; i++) {
          final angle = i * math.pi / 3;
          final dx = math.cos(angle) * size.width * 0.22;
          final dy = math.sin(angle) * size.width * 0.22;
          canvas.drawOval(
            Rect.fromCenter(
              center: center + Offset(dx, dy),
              width: size.width * 0.24,
              height: size.width * 0.11,
            ),
            fill,
          );
        }
        break;
      case CoverMotif.orbit:
        final c = Offset(size.width * 0.65, size.height * 0.62);
        canvas.drawCircle(c, size.width * 0.36, paint);
        canvas.drawCircle(c, size.width * 0.22, paint);
        canvas.drawCircle(c + Offset(-size.width * 0.26, -size.width * 0.1), 3.5, fill);
        canvas.drawCircle(c, size.width * 0.1, fill);
        break;
      case CoverMotif.wave:
        for (int i = 0; i < 4; i++) {
          final y = size.height * (0.58 + i * 0.09);
          final path = Path()..moveTo(0, y);
          path.quadraticBezierTo(size.width * 0.28, y - 10, size.width * 0.55, y);
          path.quadraticBezierTo(size.width * 0.82, y + 10, size.width, y - 2);
          canvas.drawPath(path, paint);
        }
        break;
      case CoverMotif.diamond:
        final c = Offset(size.width * 0.62, size.height * 0.64);
        final r = size.width * 0.32;
        final path = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r, c.dy)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, paint);
        break;
      case CoverMotif.lantern:
        final c = Offset(size.width * 0.58, size.height * 0.64);
        canvas.drawCircle(c, size.width * 0.30, fill);
        canvas.drawCircle(c, size.width * 0.18, paint);
        canvas.drawCircle(c, size.width * 0.06, Paint()..color = accent.withValues(alpha: 0.45));
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _CoverMotifPainter oldDelegate) =>
      oldDelegate.motif != motif || oldDelegate.accent != accent;
}
