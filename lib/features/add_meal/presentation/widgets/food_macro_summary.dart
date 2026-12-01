import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/generated/l10n.dart';

class FoodMacroSummary extends StatelessWidget {
  final double? carbs;
  final double? fat;
  final double? protein;
  final bool compact;

  const FoodMacroSummary({
    super.key,
    required this.carbs,
    required this.fat,
    required this.protein,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final s = S.of(context);
    final format = NumberFormat(
      '0.#',
      Localizations.localeOf(context).toString(),
    );
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      children: [
        for (final (label, short, value, color) in [
          (s.carbsLabel, s.carbsLabelShort, carbs, palette.carbsColor),
          (s.fatLabel, s.fatLabelShort, fat, palette.fatColor),
          (s.proteinLabel, s.proteinLabelShort, protein, palette.proteinColor),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 6),
                ),
                const SizedBox(width: 3),
              ],
              Flexible(
                child: Text(
                  '$short ${value == null ? '—' : format.format(value)}',
                  semanticsLabel:
                      '$label ${value == null ? '—' : format.format(value)} ${s.gramUnit}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.textStrong,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
