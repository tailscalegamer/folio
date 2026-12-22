import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/folio_theme.dart';
import 'awraqio_logo.dart';

/// Centralized timing config for the Awraqio 2.5D -> 2D splash choreography.
/// Adjust [speedMultiplier] (e.g. 0.8 faster, 1.2 slower) to tune globally.
class AwraqioSplashTiming {
  static const double speedMultiplier = 1.65;
  static const int totalCoreMs = 2100;
  static const int defaultHoldMs = 1200;
  static const int reducedMotionMs = 450;
  static const int exitFadeMs = 420;

  // Primary Swiss editorial deceleration curve (zero rubbery bounce).
  static const Curve easeOutEditorial = Cubic(0.22, 1.0, 0.36, 1.0);
  // Tight focal settle for the completion checkmark only.
  static const Curve checkmarkPop = Cubic(0.34, 1.32, 0.64, 1.0);

  static Duration scaled(int ms) =>
      Duration(milliseconds: (ms * speedMultiplier).round());

  static double progress(int elapsedMs, int startMs, int endMs) {
    if (elapsedMs <= startMs) return 0;
    if (elapsedMs >= endMs) return 1;
    return (elapsedMs - startMs) / (endMs - startMs);
  }
}

/// Minimalist, GPU-friendly 2.5D-to-2D animated splash screen for Awraqio.
/// Uses existing app typography (`FolioTheme.editorialSerif` + body sans) and
/// honors `MediaQuery.disableAnimationsOf(context)`.
class AwraqioSplashScreen extends StatefulWidget {
  const AwraqioSplashScreen({
    super.key,
    required this.onComplete,
    this.autoPlay = true,
    this.holdMs = AwraqioSplashTiming.defaultHoldMs,
    this.skipOnTap = true,
  });

  final VoidCallback onComplete;
  final bool autoPlay;
  final int holdMs;
  final bool skipOnTap;

  @override
  State<AwraqioSplashScreen> createState() => _AwraqioSplashScreenState();
}

class _AwraqioSplashScreenState extends State<AwraqioSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _holdTimer;
  bool _completed = false;
  bool _reducedMotion = false;
  bool _started = false;

  int get _coreDurationMs => _reducedMotion
      ? AwraqioSplashTiming.reducedMotionMs
      : (AwraqioSplashTiming.totalCoreMs * AwraqioSplashTiming.speedMultiplier)
          .round();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: (AwraqioSplashTiming.totalCoreMs *
                AwraqioSplashTiming.speedMultiplier)
            .round(),
      ),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _scheduleComplete();
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!_started) {
      _started = true;
      _reducedMotion = reduce;
      _controller.duration = Duration(milliseconds: _coreDurationMs);
      if (widget.autoPlay) {
        _controller.forward();
      }
    }
  }

  void _scheduleComplete() {
    if (_completed || !mounted) return;
    final hold = _reducedMotion ? 320 : widget.holdMs;
    _holdTimer?.cancel();
    _holdTimer = Timer(Duration(milliseconds: hold), _finish);
  }

  void _finish() {
    if (_completed || !mounted) return;
    _completed = true;
    _holdTimer?.cancel();
    widget.onComplete();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final emblemWidth = math.min(screenWidth * 0.46, 180.0);
    final emblemHeight = emblemWidth * (190 / 240);

    final baseWordmarkStyle = FolioTheme.editorialSerif.copyWith(
      color: AwraqioBrand.markWhite,
      fontSize: 30,
      fontWeight: FontWeight.w500,
      height: 1.15,
      decoration: TextDecoration.none,
    );

    final baseTaglineStyle = (Theme.of(context).textTheme.labelSmall ??
            const TextStyle(fontSize: 12))
        .copyWith(
      color: AwraqioBrand.taglineSage,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      letterSpacing: 1.9,
      height: 1.45,
      decoration: TextDecoration.none,
    );

    return Material(
      type: MaterialType.canvas,
      color: AwraqioBrand.splashBg,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.skipOnTap ? _finish : null,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  if (_reducedMotion) {
                    return Opacity(
                      opacity: Curves.easeOut.transform(_controller.value),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: emblemWidth,
                            height: emblemHeight,
                            child: CustomPaint(
                              painter: _SplashEmblemPainter(
                                elapsedMs: AwraqioSplashTiming.totalCoreMs,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text('Awraqio', style: baseWordmarkStyle),
                          const SizedBox(height: 8),
                          Text(
                            'KEEP THE PAGES.',
                            textAlign: TextAlign.center,
                            style: baseTaglineStyle,
                          ),
                          Text(
                            'SHARE THE SHELF.',
                            textAlign: TextAlign.center,
                            style: baseTaglineStyle,
                          ),
                        ],
                      ),
                    );
                  }

                  final elapsedMs =
                      (_controller.value * AwraqioSplashTiming.totalCoreMs)
                          .round();

                  // Stage 4: lockup lift + editorial wordmark & clipped tagline reveal.
                  final liftT = AwraqioSplashTiming.easeOutEditorial.transform(
                    AwraqioSplashTiming.progress(elapsedMs, 1440, 2020),
                  );
                  final wordmarkT =
                      AwraqioSplashTiming.easeOutEditorial.transform(
                    AwraqioSplashTiming.progress(elapsedMs, 1480, 1980),
                  );
                  final wordmarkOpacity =
                      AwraqioSplashTiming.progress(elapsedMs, 1480, 1680);
                  final line1T = AwraqioSplashTiming.easeOutEditorial.transform(
                    AwraqioSplashTiming.progress(elapsedMs, 1630, 1990),
                  );
                  final line2T = AwraqioSplashTiming.easeOutEditorial.transform(
                    AwraqioSplashTiming.progress(elapsedMs, 1700, 2060),
                  );

                  final lockupY = 24.0 * (1.0 - liftT);
                  final wordmarkTracking = 2.4 - (2.1 * wordmarkT);

                  return Transform.translate(
                    offset: Offset(0, lockupY),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: emblemWidth,
                          height: emblemHeight,
                          child: _AnimatedEmblem(
                            elapsedMs: elapsedMs,
                            width: emblemWidth,
                            height: emblemHeight,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ClipRect(
                          child: Transform.translate(
                            offset: Offset(0, 38 * (1 - wordmarkT)),
                            child: Opacity(
                              opacity: wordmarkOpacity.clamp(0.0, 1.0),
                              child: Text(
                                'Awraqio',
                                style: baseWordmarkStyle.copyWith(
                                  letterSpacing: wordmarkTracking,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRect(
                          child: Transform.translate(
                            offset: Offset(0, 20 * (1 - line1T)),
                            child: Text(
                              'KEEP THE PAGES.',
                              textAlign: TextAlign.center,
                              style: baseTaglineStyle,
                            ),
                          ),
                        ),
                        ClipRect(
                          child: Transform.translate(
                            offset: Offset(0, 20 * (1 - line2T)),
                            child: Text(
                              'SHARE THE SHELF.',
                              textAlign: TextAlign.center,
                              style: baseTaglineStyle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Combines the flat baseline/ribbon/edge/check painter with three 2.5D-to-2D
/// perspective-transformed book prisms that visibly cross paths while sorting.
class _AnimatedEmblem extends StatelessWidget {
  const _AnimatedEmblem({
    required this.elapsedMs,
    required this.width,
    required this.height,
  });

  final int elapsedMs;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final sx = width / AwraqioGeometry.viewBox.width;
    final sy = height / AwraqioGeometry.viewBox.height;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Stage 0 shelf + Stage 2 ribbon/edge + Stage 3 checkmark
        Positioned.fill(
          child: CustomPaint(
            painter: _SplashEmblemPainter(
              elapsedMs: elapsedMs,
              drawBooks: false,
            ),
          ),
        ),
        // Stage 1: book_3 enters FIRST from left arcing right across center
        _PrismBook(
          elapsedMs: elapsedMs,
          startMs: 140,
          endMs: 1020,
          rect: AwraqioGeometry.book3,
          sx: sx,
          sy: sy,
          startDx: -120,
          startDy: -20,
          startRotX: 0,
          startRotY: -36 * math.pi / 180,
          startRotZ: -12 * math.pi / 180,
          startScale: 1.0,
        ),
        // book_1 enters from upper-right gliding left past book_3 to slot 1
        _PrismBook(
          elapsedMs: elapsedMs,
          startMs: 200,
          endMs: 760,
          rect: AwraqioGeometry.book1,
          sx: sx,
          sy: sy,
          startDx: 118,
          startDy: -30,
          startRotX: 0,
          startRotY: 42 * math.pi / 180,
          startRotZ: 10 * math.pi / 180,
          startScale: 1.0,
        ),
        // book_2 drops from top-center-right into slot 2
        _PrismBook(
          elapsedMs: elapsedMs,
          startMs: 280,
          endMs: 900,
          rect: AwraqioGeometry.book2,
          sx: sx,
          sy: sy,
          startDx: 26,
          startDy: -112,
          startRotX: 28 * math.pi / 180,
          startRotY: -22 * math.pi / 180,
          startRotZ: 6 * math.pi / 180,
          startScale: 1.06,
        ),
      ],
    );
  }
}

class _PrismBook extends StatelessWidget {
  const _PrismBook({
    required this.elapsedMs,
    required this.startMs,
    required this.endMs,
    required this.rect,
    required this.sx,
    required this.sy,
    required this.startDx,
    required this.startDy,
    required this.startRotX,
    required this.startRotY,
    required this.startRotZ,
    required this.startScale,
  });

  final int elapsedMs;
  final int startMs;
  final int endMs;
  final Rect rect;
  final double sx;
  final double sy;
  final double startDx;
  final double startDy;
  final double startRotX;
  final double startRotY;
  final double startRotZ;
  final double startScale;

  @override
  Widget build(BuildContext context) {
    final raw = AwraqioSplashTiming.progress(elapsedMs, startMs, endMs);
    if (raw <= 0) return const SizedBox.shrink();

    final t = AwraqioSplashTiming.easeOutEditorial.transform(raw);
    final inv = 1.0 - t;

    // Tiny vertical lift settling flush in the final ~180ms (no rubber bounce).
    final settleLift =
        raw > 0.72 ? math.sin(((raw - 0.72) / 0.28) * math.pi) * 2.5 : 0.0;

    // Collapse side/top 2.5D facets cleanly over final 180ms into flat 2D spine.
    final facetT =
        (1.0 - AwraqioSplashTiming.progress(elapsedMs, endMs - 180, endMs))
            .clamp(0.0, 1.0);

    final dx = startDx * inv * sx;
    final dy = (startDy * inv - settleLift) * sy;
    final rx = startRotX * inv;
    final ry = startRotY * inv;
    final rz = startRotZ * inv;
    final sc = 1.0 + (startScale - 1.0) * inv;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0011) // subtle 900px perspective equivalent
      ..translateByDouble(dx, dy, 0, 1)
      ..rotateX(rx)
      ..rotateY(ry)
      ..rotateZ(rz)
      ..scaleByDouble(sc, sc, 1.0, 1);

    final w = rect.width * sx;
    final h = rect.height * sy;
    final sideWidth = 6.5 * sx * facetT;
    final topHeight = 4.5 * sy * facetT;

    return Positioned(
      left: rect.left * sx,
      top: rect.top * sy,
      width: w,
      height: h,
      child: Opacity(
        opacity: (raw * 4.5).clamp(0.0, 1.0),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: matrix,
          child: CustomPaint(
            painter: _BookFacetPainter(
              sideWidth: sideWidth,
              topHeight: topHeight,
              facetOpacity: facetT,
              cornerRadius: 7 * sx,
            ),
          ),
        ),
      ),
    );
  }
}

class _BookFacetPainter extends CustomPainter {
  _BookFacetPainter({
    required this.sideWidth,
    required this.topHeight,
    required this.facetOpacity,
    required this.cornerRadius,
  });

  final double sideWidth;
  final double topHeight;
  final double facetOpacity;
  final double cornerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final front = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 0, size.width, size.height),
      topLeft: Radius.circular(cornerRadius),
      topRight: Radius.circular(cornerRadius),
    );

    if (facetOpacity > 0.02) {
      final topPath = Path()
        ..moveTo(cornerRadius * 0.4, 0)
        ..lineTo(size.width - cornerRadius * 0.3, 0)
        ..lineTo(size.width + sideWidth - cornerRadius * 0.2, -topHeight)
        ..lineTo(sideWidth + cornerRadius * 0.2, -topHeight)
        ..close();
      canvas.drawPath(
        topPath,
        Paint()
          ..color = AwraqioBrand.facetTopPlane.withValues(alpha: facetOpacity)
          ..style = PaintingStyle.fill,
      );

      final sidePath = Path()
        ..moveTo(size.width, cornerRadius * 0.4)
        ..lineTo(size.width + sideWidth, -topHeight * 0.6)
        ..lineTo(size.width + sideWidth, size.height - topHeight * 0.6)
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
        sidePath,
        Paint()
          ..color = AwraqioBrand.facetPageEdge.withValues(alpha: facetOpacity)
          ..style = PaintingStyle.fill,
      );
    }

    canvas.drawRRect(
      front,
      Paint()
        ..color = AwraqioBrand.markWhite
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _BookFacetPainter oldDelegate) =>
      oldDelegate.sideWidth != sideWidth ||
      oldDelegate.topHeight != topHeight ||
      oldDelegate.facetOpacity != facetOpacity;
}

class _SplashEmblemPainter extends CustomPainter {
  _SplashEmblemPainter({
    required this.elapsedMs,
    this.drawBooks = true,
  });

  final int elapsedMs;
  final bool drawBooks;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / AwraqioGeometry.viewBox.width;
    final sy = size.height / AwraqioGeometry.viewBox.height;
    final scale = sx < sy ? sx : sy;
    final dx = (size.width - AwraqioGeometry.viewBox.width * scale) / 2;
    final dy = (size.height - AwraqioGeometry.viewBox.height * scale) / 2;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    final fill = Paint()
      ..color = AwraqioBrand.markWhite
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Stage 0: Shelf baseline scales symmetrically outward from center (0–280ms).
    final shelfT = AwraqioSplashTiming.easeOutEditorial.transform(
      AwraqioSplashTiming.progress(elapsedMs, 0, 280),
    );
    if (shelfT > 0) {
      const centerX =
          (AwraqioGeometry.shelfLeft + AwraqioGeometry.shelfRight) / 2;
      const halfWidth =
          (AwraqioGeometry.shelfRight - AwraqioGeometry.shelfLeft) / 2;
      final curHalf = halfWidth * shelfT;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            centerX - curHalf,
            AwraqioGeometry.shelfTop,
            centerX + curHalf,
            AwraqioGeometry.shelfTop + AwraqioGeometry.shelfHeight,
          ),
          const Radius.circular(6),
        ),
        fill,
      );
    }

    if (drawBooks) {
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
    }

    // Stage 2: Arch & V-notched ribbon fold-out (980ms–1320ms).
    final ribbonT = AwraqioSplashTiming.easeOutEditorial.transform(
      AwraqioSplashTiming.progress(elapsedMs, 980, 1320),
    );
    if (ribbonT > 0) {
      canvas.save();
      final ribbonRect = const Rect.fromLTWH(130, 12, 48 * 1.0, 96);
      canvas.clipRect(
        Rect.fromLTRB(
          ribbonRect.left,
          ribbonRect.top,
          ribbonRect.left + ribbonRect.width * ribbonT,
          ribbonRect.bottom,
        ),
      );
      canvas.drawPath(AwraqioGeometry.ribbonBridgePath()..close(), fill);
      canvas.restore();
    }

    // Outer right vertical edge draws down (1060ms–1340ms).
    final edgeT = AwraqioSplashTiming.easeOutEditorial.transform(
      AwraqioSplashTiming.progress(elapsedMs, 1060, 1340),
    );
    if (edgeT > 0) {
      final edgePaint = Paint()
        ..color = AwraqioBrand.markWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      _drawPartialPath(canvas, AwraqioGeometry.rightEdgePath(), edgeT, edgePaint);
    }

    // Stage 3: Completion checkmark stroke draw + focal micro-scale (1220ms–1560ms).
    final checkT = AwraqioSplashTiming.easeOutEditorial.transform(
      AwraqioSplashTiming.progress(elapsedMs, 1220, 1560),
    );
    if (checkT > 0) {
      final popRaw = AwraqioSplashTiming.progress(elapsedMs, 1440, 1560);
      final popScale = popRaw > 0
          ? 0.94 + 0.06 * AwraqioSplashTiming.checkmarkPop.transform(popRaw)
          : 0.94;
      const checkCenter = Offset(180, 120);
      canvas.save();
      canvas.translate(checkCenter.dx, checkCenter.dy);
      canvas.scale(popScale);
      canvas.translate(-checkCenter.dx, -checkCenter.dy);

      final checkPaint = Paint()
        ..color = AwraqioBrand.markWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      _drawPartialPath(canvas, AwraqioGeometry.checkmarkPath(), checkT, checkPaint);
      canvas.restore();
    }

    canvas.restore();
  }

  void _drawPartialPath(
    Canvas canvas,
    Path path,
    double fraction,
    Paint paint,
  ) {
    final metrics = path.computeMetrics();
    for (final metric in metrics) {
      final segment = metric.extractPath(0, metric.length * fraction);
      canvas.drawPath(segment, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashEmblemPainter oldDelegate) =>
      oldDelegate.elapsedMs != elapsedMs || oldDelegate.drawBooks != drawBooks;
}
