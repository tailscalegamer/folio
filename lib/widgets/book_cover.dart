import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../theme/folio_theme.dart';

/// Displays the book's cover from:
/// - `data:image/...;base64,...` (picked from phone gallery/camera, offline-safe)
/// - `http(s)://...` (Open Library, AniList, Google Books, or user URL)
/// - quiet cloth-bound typographic fallback when null or unavailable.
class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.book,
    this.width = 96,
    this.height = 144,
    this.showFormatBadge = true,
    this.borderRadius = FolioRadius.sm,
  });

  final Book book;
  final double width;
  final double height;
  final bool showFormatBadge;
  final double borderRadius;

  static Uint8List? _decodeDataUri(String url) {
    if (!url.startsWith('data:image/')) return null;
    final commaIdx = url.indexOf(',');
    if (commaIdx == -1 || commaIdx + 1 >= url.length) return null;
    try {
      return base64Decode(url.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final primary = Color(book.coverPrimaryHex);
    final compact = width < 82;
    final rawUrl = book.coverUrl?.trim() ?? '';
    final memoryBytes = rawUrl.isNotEmpty ? _decodeDataUri(rawUrl) : null;
    final isNetworkUrl = rawUrl.startsWith('http://') || rawUrl.startsWith('https://');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      image: true,
      label: '${book.title} cover',
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          color: primary,
          border: Border.all(
            color: c.ink.withValues(alpha: isDark ? 0.14 : 0.06),
            width: 0.75,
          ),
          boxShadow: isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : [
                  BoxShadow(
                    color: const Color(0xFF1C1A17).withValues(alpha: 0.10),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: const Color(0xFF1C1A17).withValues(alpha: 0.05),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (memoryBytes != null)
                Image.memory(
                  memoryBytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => _FallbackCover(
                    book: book,
                    compact: compact,
                    borderRadius: borderRadius,
                  ),
                )
              else if (isNetworkUrl)
                Image.network(
                  rawUrl,
                  fit: BoxFit.cover,
                  frameBuilder: (context, child, frame, wasSync) {
                    if (wasSync) return child;
                    return AnimatedOpacity(
                      opacity: frame == null ? 0 : 1,
                      duration: FolioMotion.duration(context, FolioMotion.normal),
                      curve: FolioMotion.curve,
                      child: child,
                    );
                  },
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return _FallbackCover(
                      book: book,
                      compact: compact,
                      borderRadius: borderRadius,
                    );
                  },
                  errorBuilder: (_, _, _) => _FallbackCover(
                    book: book,
                    compact: compact,
                    borderRadius: borderRadius,
                  ),
                )
              else
                _FallbackCover(
                  book: book,
                  compact: compact,
                  borderRadius: borderRadius,
                ),

              // Subtle neutral spine crease for cloth-bound tactile realism.
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: (width * 0.07).clamp(4, 10),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.18),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              if (showFormatBadge && !compact)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xCC1A1917),
                      borderRadius: BorderRadius.circular(FolioRadius.xs),
                    ),
                    child: Icon(
                      book.format.icon,
                      size: 12,
                      color: const Color(0xFFF6F5F1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackCover extends StatelessWidget {
  const _FallbackCover({
    required this.book,
    required this.compact,
    required this.borderRadius,
  });

  final Book book;
  final bool compact;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final primary = Color(book.coverPrimaryHex);
    final accent = Color(book.coverAccentHex);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: primary,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _CoverMotifPainter(motif: book.coverMotif, accent: accent),
          ),
          Padding(
            padding: EdgeInsets.all(compact ? 4 : 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  (borderRadius - 2).clamp(2, 8),
                ),
                border: Border.all(
                  color: const Color(0xFFF6F5F1).withValues(alpha: 0.2),
                  width: 0.75,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : 12,
              compact ? 8 : 12,
              compact ? 6 : 10,
              compact ? 6 : 12,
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
                    color: const Color(0xFFF6F5F1),
                    fontSize: compact ? 10 : 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.15,
                  ),
                ),
                Text(
                  book.author,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFFF6F5F1).withValues(alpha: 0.78),
                    fontSize: compact ? 8 : 9.5,
                    fontWeight: FontWeight.w400,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ],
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
    final stroke = Paint()
      ..color = accent.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    switch (motif) {
      case CoverMotif.arch:
        final rect = Rect.fromLTWH(
          size.width * 0.24,
          size.height * 0.44,
          size.width * 0.52,
          size.height * 0.68,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.26)),
          stroke,
        );
        break;
      case CoverMotif.botanical:
        final center = Offset(size.width * 0.72, size.height * 0.66);
        for (int i = 0; i < 6; i++) {
          final angle = i * math.pi / 3;
          canvas.drawOval(
            Rect.fromCenter(
              center: center +
                  Offset(
                    math.cos(angle) * size.width * 0.2,
                    math.sin(angle) * size.width * 0.2,
                  ),
              width: size.width * 0.2,
              height: size.width * 0.09,
            ),
            stroke,
          );
        }
        break;
      case CoverMotif.orbit:
        final c = Offset(size.width * 0.66, size.height * 0.64);
        canvas.drawCircle(c, size.width * 0.34, stroke);
        canvas.drawCircle(c, size.width * 0.18, stroke);
        break;
      case CoverMotif.wave:
        for (int i = 0; i < 3; i++) {
          final y = size.height * (0.6 + i * 0.1);
          final path = Path()
            ..moveTo(0, y)
            ..quadraticBezierTo(size.width * 0.28, y - 8, size.width * 0.55, y)
            ..quadraticBezierTo(size.width * 0.82, y + 8, size.width, y - 2);
          canvas.drawPath(path, stroke);
        }
        break;
      case CoverMotif.diamond:
        final c = Offset(size.width * 0.64, size.height * 0.66);
        final r = size.width * 0.28;
        final path = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r, c.dy)
          ..close();
        canvas.drawPath(path, stroke);
        break;
      case CoverMotif.lantern:
        final c = Offset(size.width * 0.6, size.height * 0.66);
        canvas.drawCircle(c, size.width * 0.26, stroke);
        canvas.drawCircle(c, size.width * 0.12, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _CoverMotifPainter oldDelegate) =>
      oldDelegate.motif != motif || oldDelegate.accent != accent;
}
