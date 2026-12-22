import 'package:material_ui/material_ui.dart';

import '../theme/folio_theme.dart';

class StarRatingDisplay extends StatelessWidget {
  const StarRatingDisplay({
    super.key,
    required this.rating,
    this.size = 15,
    this.color,
  });

  final double rating;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final starColor = color ?? context.folio.gold;
    return Semantics(
      label: '${rating.toStringAsFixed(1)} out of 5 stars',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(5, (index) {
          final value = index + 1;
          IconData icon;
          if (rating >= value) {
            icon = Icons.star_rounded;
          } else if (rating >= value - 0.5) {
            icon = Icons.star_half_rounded;
          } else {
            icon = Icons.star_outline_rounded;
          }
          return Icon(icon, size: size, color: starColor);
        }),
      ),
    );
  }
}

class HalfStarRatingPicker extends StatelessWidget {
  const HalfStarRatingPicker({
    super.key,
    required this.rating,
    required this.onChanged,
    this.size = 28,
  });

  final double rating;
  final ValueChanged<double> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (i) {
            final starValue = i + 1;
            IconData icon;
            if (rating >= starValue) {
              icon = Icons.star_rounded;
            } else if (rating >= starValue - 0.5) {
              icon = Icons.star_half_rounded;
            } else {
              icon = Icons.star_outline_rounded;
            }
            return Semantics(
              button: true,
              label: 'Rate $starValue stars',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  final half = details.localPosition.dx < 22 ? 0.5 : 1.0;
                  onChanged((i + half).clamp(0.5, 5.0));
                },
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Icon(icon, size: size, color: c.gold),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 4),
        Text(
          rating == 0
              ? 'Tap left or right half to rate'
              : '${rating.toStringAsFixed(rating == rating.roundToDouble() ? 0 : 1)} / 5',
          style: FolioTheme.figureStyle(
            color: c.inkSecondary,
            size: 13,
            weight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
