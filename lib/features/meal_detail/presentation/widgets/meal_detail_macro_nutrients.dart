import 'package:opennutritracker/generated/l10n.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/extensions.dart';
import 'package:opennutritracker/features/meal_detail/presentation/widgets/meal_detail_nutriments_table.dart';

class MealDetailMacroNutrients extends StatelessWidget {
  final String typeString;
  final double? value;
  final Color? color;

  const MealDetailMacroNutrients({
    super.key,
    required this.typeString,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (color != null) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(height: Dimens.spacing8),
        ],
        Text(
          value == null
              ? missingNutrientPlaceholder
              : '${value!.roundToPrecision(1)} g',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: Dimens.spacing4),
        Text(
          typeString,
          style: textTheme.bodyMedium?.copyWith(color: palette.textMuted),
        ),
      ],
    );
  }
}

class PortionMacroCards extends StatelessWidget {
  final MealEntity meal;
  final double amount;

  const PortionMacroCards({
    super.key,
    required this.meal,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final s = S.of(context);
    final n = meal.nutriments;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth < 260 ||
                MediaQuery.textScalerOf(context).scale(16) > 24
            ? 1
            : 3;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, perUnit, color) in [
              (s.carbsLabel, n.carbohydratesPerUnit, palette.carbs),
              (s.fatLabel, n.fatPerUnit, palette.fat),
              (s.proteinLabel, n.proteinsPerUnit, palette.protein),
            ])
              Container(
                width: (constraints.maxWidth - (columns - 1) * 8) / columns,
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceSubtle,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: MealDetailMacroNutrients(
                  typeString: label,
                  value: perUnit == null ? null : amount * perUnit,
                  color: color,
                ),
              ),
          ],
        );
      },
    );
  }
}
