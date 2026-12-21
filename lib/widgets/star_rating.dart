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
    return Row(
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
    );
  }
}

class HalfStarRatingPicker extends StatelessWidget {
  const HalfStarRatingPicker({
    super.key,
    required this.rating,
    required this.onChanged,
    this.size = 30,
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
            return GestureDetector(
              onTapDown: (details) {
                final half = details.localPosition.dx < size * 0.5 ? 0.5 : 1.0;
                onChanged((i + half).clamp(0.5, 5.0));
              },
              child: SizedBox(
                width: size + 4,
                height: size + 4,
                child: Icon(icon, size: size, color: c.gold),
              ),
            );
          }),
        ),
        const SizedBox(height: 4),
        Text(
          rating == 0
              ? 'Tap left or right half of a star'
              : '${rating.toStringAsFixed(rating == rating.roundToDouble() ? 0 : 1)} / 5 stars',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}
