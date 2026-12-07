import 'package:flutter/material.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/meal_value_unit_text.dart';
import 'package:opennutritracker/core/presentation/widgets/app_modal_sheet.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';
import 'package:opennutritracker/generated/l10n.dart';

class IntakeDetailsDialog extends StatelessWidget {
  final IntakeEntity intake;
  final bool usesImperialUnits;
  final VoidCallback? onEditAmount;
  final bool asBottomSheet;
  final ValueChanged<IntakeTypeEntity>? onChangeMealType;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;

  const IntakeDetailsDialog({
    super.key,
    required this.intake,
    required this.usesImperialUnits,
    this.onEditAmount,
    this.asBottomSheet = false,
    this.onChangeMealType,
    this.onShare,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final palette = theme.brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final type = AddMealExtension.fromIntakeTypeEntity(intake.type);
    final sheet = AppModalSheet(
      identifier: 'intake-detail',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    intake.type.getIconData(),
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      type.getTypeName(context),
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                intake.meal.name ?? '?',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              MealValueUnitText(
                value: intake.amount,
                meal: intake.meal,
                usesImperialUnits: usesImperialUnits,
              ),
              const SizedBox(height: 20),
              Text(
                s.loggingIntakeNutrition,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                EnergyDisplay.formatWithUnit(context, intake.totalKcal),
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.primary,
                  fontFeatures: kTabularFigures,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _macro(
                    context,
                    s.carbsLabel,
                    intake.totalCarbsGram,
                    palette.carbs,
                  ),
                  _macro(
                    context,
                    s.fatLabel,
                    intake.totalFatsGram,
                    palette.fat,
                  ),
                  _macro(
                    context,
                    s.proteinLabel,
                    intake.totalProteinsGram,
                    palette.protein,
                  ),
                ],
              ),
              if (onChangeMealType != null) ...[
                const SizedBox(height: 20),
                Text(
                  s.loggingMoveMeal,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  identifier: 'intake-detail-meal-segment',
                  container: true,
                  child: SegmentedButton<IntakeTypeEntity>(
                    showSelectedIcon: false,
                    segments: [
                      for (final mealType in IntakeTypeEntity.values)
                        ButtonSegment<IntakeTypeEntity>(
                          value: mealType,
                          label: Text(
                            AddMealExtension.fromIntakeTypeEntity(
                              mealType,
                            ).getTypeName(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    selected: {intake.type},
                    onSelectionChanged: (selection) {
                      final next = selection.first;
                      if (next != intake.type) {
                        Navigator.of(context).pop();
                        onChangeMealType!(next);
                      }
                    },
                  ),
                ),
              ],
              const SizedBox(height: 20),
            ],
          ),
          if (onEditAmount != null)
            Semantics(
              identifier: 'intake-detail-edit-amount',
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onEditAmount!();
                },
                icon: const Icon(Icons.scale_outlined),
                label: Text(s.loggingEditFood),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ),
          if (onShare != null || onDelete != null) ...[
            if (onEditAmount != null) const SizedBox(height: 10),
            Row(
              children: [
                if (onShare != null)
                  Expanded(
                    child: Semantics(
                      identifier: 'intake-detail-share',
                      container: true,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onShare!();
                        },
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                        label: Text(
                          s.shareFoodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                        ),
                      ),
                    ),
                  ),
                if (onShare != null && onDelete != null)
                  const SizedBox(width: 8),
                if (onDelete != null)
                  Expanded(
                    child: Semantics(
                      identifier: 'intake-detail-delete',
                      container: true,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onDelete!();
                        },
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: theme.colorScheme.error,
                        ),
                        label: Text(
                          s.dialogDeleteLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          backgroundColor: theme.colorScheme.error.withValues(
                            alpha: 0.12,
                          ),
                          foregroundColor: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    if (asBottomSheet) return sheet;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: sheet,
    );
  }

  Widget _macro(BuildContext context, String name, double grams, Color color) =>
      Container(
        constraints: const BoxConstraints(minWidth: 84),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: Dimens.borderRadiusM,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(
              '${grams.toStringAsFixed(1)} ${S.of(context).gramUnit}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
                fontFeatures: kTabularFigures,
              ),
            ),
          ],
        ),
      );
}
