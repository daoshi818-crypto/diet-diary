import 'package:animated_flip_counter/animated_flip_counter.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/features/settings/presentation/widgets/nutrition_goals_screen.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/calc/unit_calc.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/settings/presentation/widgets/kcal_goal_info_screen.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

class DashboardWidget extends StatefulWidget {
  final double totalKcalDaily;
  final double? tdeeKcal;
  final double totalKcalLeft;
  final double totalKcalSupplied;
  final double totalKcalBurned;
  final double totalCarbsIntake;
  final double totalFatsIntake;
  final double totalProteinsIntake;
  final double totalCarbsGoal;
  final double totalFatsGoal;
  final double totalProteinsGoal;

  const DashboardWidget({
    super.key,
    required this.totalKcalSupplied,
    required this.totalKcalBurned,
    required this.totalKcalDaily,
    this.tdeeKcal,
    required this.totalKcalLeft,
    required this.totalCarbsIntake,
    required this.totalFatsIntake,
    required this.totalProteinsIntake,
    required this.totalCarbsGoal,
    required this.totalFatsGoal,
    required this.totalProteinsGoal,
  });

  @override
  State<DashboardWidget> createState() => _DashboardWidgetState();
}

class _DashboardWidgetState extends State<DashboardWidget> {
  final _macroLabelGroup = AutoSizeGroup();
  final _macroValueGroup = AutoSizeGroup();
  final _macroRemainingGroup = AutoSizeGroup();

  void _openKcalGoalInfoScreen() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const KcalGoalInfoScreen()));
  }

  @override
  Widget build(BuildContext context) {
    double kcalValue = 0;
    double gaugeValue = 0;
    final usesKilojoules = context.watch<EnergyUnitProvider>().usesKilojoules;
    String kcalLabelText = usesKilojoules
        ? '${S.of(context).kjLabel} ${S.of(context).energyLeftLabel}'
        : S.of(context).kcalLeftLabel;

    if (widget.totalKcalLeft > widget.totalKcalDaily) {
      kcalValue = widget.totalKcalDaily;
      gaugeValue = 0;
    } else if (widget.totalKcalLeft < 0) {
      kcalValue = widget.totalKcalLeft.abs();
      gaugeValue = 1;
      kcalLabelText = usesKilojoules
          ? '${S.of(context).kjLabel} ${S.of(context).energyTooMuchLabel}'
          : S.of(context).kcalTooMuchLabel;
    } else {
      kcalValue = widget.totalKcalLeft;
      gaugeValue =
          (widget.totalKcalDaily - widget.totalKcalLeft) /
          (widget.totalKcalDaily <= 0 ? 1 : widget.totalKcalDaily);
    }
    final displayValue = usesKilojoules
        ? UnitCalc.kcalToKj(kcalValue)
        : kcalValue;
    final displaySupplied = usesKilojoules
        ? UnitCalc.kcalToKj(widget.totalKcalSupplied)
        : widget.totalKcalSupplied;
    final displayBurned = usesKilojoules
        ? UnitCalc.kcalToKj(widget.totalKcalBurned)
        : widget.totalKcalBurned;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    final progressColor = widget.totalKcalLeft < 0
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;
    final radius = largeText ? 88.0 : 62.0;
    final s = S.of(context);
    final tdee = widget.tdeeKcal;
    final difference = tdee == null ? null : tdee - widget.totalKcalDaily;
    final goalMode = difference == null
        ? s.goalEditAction
        : difference.round() == 0
        ? s.homeGoalMaintenance
        : '${difference < 0 ? s.homeGoalSurplus : s.homeGoalDeficit} '
              '${EnergyDisplay.formatWithUnit(context, difference.abs())}';
    final supplied = _MiniStat(
      value: '${displaySupplied.round()}',
      label: s.suppliedLabel,
      detail:
          '${s.goalLabel} ${EnergyDisplay.formatWithUnit(context, widget.totalKcalDaily)}',
    );
    final burned = _MiniStat(
      value: '${displayBurned.round()}',
      label: s.goalExerciseRecord,
      detail: tdee == null
          ? null
          : '${s.goalTdeeLabel} ${EnergyDisplay.formatWithUnit(context, tdee)}',
      trailing: true,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Dimens.spacing16,
        Dimens.spacing8,
        Dimens.spacing16,
        Dimens.spacing4,
      ),
      child: AppCard(
        variant: AppCardVariant.elevated,
        borderRadius: 26,
        padding: const EdgeInsets.all(Dimens.spacing16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.kcalGoalInfoResultSection,
                    style: textTheme.labelMedium?.copyWith(
                      color: palette.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Flexible(
                  child: Semantics(
                    identifier: 'home-edit-goals',
                    child: TextButton.icon(
                      onPressed: () => openNutritionGoals(context),
                      style: TextButton.styleFrom(
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.12),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: textTheme.labelMedium?.copyWith(
                          fontFeatures: kTabularFigures,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(goalMode),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Dimens.spacing8),
            LayoutBuilder(
              builder: (context, constraints) {
                final disableAnimations = MediaQuery.disableAnimationsOf(
                  context,
                );
                final gauge = Semantics(
                  identifier: 'home-kcal-gauge',
                  label: '${displayValue.round()} $kcalLabelText',
                  hint: S.of(context).settingsKcalGoalInfoLabel,
                  button: true,
                  excludeSemantics: true,
                  // excludeSemantics strips the GestureDetector's semantic
                  // tap action along with the rest of the subtree, so the
                  // node needs its own onTap for screen readers to be able
                  // to activate the button it announces.
                  onTap: _openKcalGoalInfoScreen,
                  // Tapping the gauge opens the calorie-goal transparency
                  // screen, so the central number on the dashboard is one
                  // tap away from its full derivation.
                  child: Tooltip(
                    message: S.of(context).settingsKcalGoalInfoLabel,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _openKcalGoalInfoScreen,
                      child: CircularPercentIndicator(
                        radius: radius,
                        lineWidth: 11,
                        percent: gaugeValue.clamp(0.0, 1.0),
                        animation: !disableAnimations,
                        // The dashboard's first-ever build of a session (a
                        // cold start, or landing on Home right after
                        // seeding/onboarding) must show the real value
                        // immediately — animating up from 0% every time
                        // reads as the data being wrong for a beat, not as
                        // a nice reveal. Later rebuilds (e.g. logging a
                        // meal) still animate from the old percent, since
                        // that's a real, visible change worth animating.
                        animateToInitialPercent: false,
                        animationDuration: 800,
                        curve: AppMotion.emphasized,
                        circularStrokeCap: CircularStrokeCap.round,
                        backgroundColor: palette.surfaceMuted,
                        progressColor: progressColor,
                        center: SizedBox(
                          width: radius * 2 - 28,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AnimatedFlipCounter(
                                  duration: disableAnimations
                                      ? Duration.zero
                                      : const Duration(milliseconds: 800),
                                  curve: AppMotion.emphasized,
                                  value: displayValue.round(),
                                  textStyle: textTheme.headlineMedium?.copyWith(
                                    height: 1,
                                    fontFeatures: kTabularFigures,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                kcalLabelText,
                                textAlign: TextAlign.center,
                                style: textTheme.bodySmall?.copyWith(
                                  color: palette.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                // Keep all three energy figures on one short row. Large
                // text and very narrow layouts get room to stack instead.
                if (largeText || constraints.maxWidth < 280) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: supplied),
                          Expanded(child: burned),
                        ],
                      ),
                      const SizedBox(height: Dimens.spacing8),
                      gauge,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: supplied),
                    const SizedBox(width: Dimens.spacing8),
                    gauge,
                    const SizedBox(width: Dimens.spacing8),
                    Expanded(child: burned),
                  ],
                );
              },
            ),
            Divider(
              height: 24,
              thickness: Dimens.hairline,
              color: palette.border,
            ),
            Row(
              children: [
                Expanded(
                  child: _MacroTile(
                    identifier: 'home-macro-carbs',
                    label: S.of(context).carbsLabel,
                    intake: widget.totalCarbsIntake,
                    goal: widget.totalCarbsGoal,
                    color: palette.carbs,
                    palette: palette,
                    labelGroup: _macroLabelGroup,
                    valueGroup: _macroValueGroup,
                    remainingGroup: _macroRemainingGroup,
                  ),
                ),
                const SizedBox(width: Dimens.spacing12),
                Expanded(
                  child: _MacroTile(
                    identifier: 'home-macro-fat',
                    label: S.of(context).fatLabel,
                    intake: widget.totalFatsIntake,
                    goal: widget.totalFatsGoal,
                    color: palette.fat,
                    palette: palette,
                    labelGroup: _macroLabelGroup,
                    valueGroup: _macroValueGroup,
                    remainingGroup: _macroRemainingGroup,
                  ),
                ),
                const SizedBox(width: Dimens.spacing12),
                Expanded(
                  child: _MacroTile(
                    identifier: 'home-macro-protein',
                    label: S.of(context).proteinLabel,
                    intake: widget.totalProteinsIntake,
                    goal: widget.totalProteinsGoal,
                    color: palette.protein,
                    palette: palette,
                    labelGroup: _macroLabelGroup,
                    valueGroup: _macroValueGroup,
                    remainingGroup: _macroRemainingGroup,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String value;
  final String label;
  final bool trailing;
  final String? detail;

  const _MiniStat({
    required this.value,
    required this.label,
    this.trailing = false,
    this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    return Column(
      crossAxisAlignment: trailing
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          textAlign: trailing ? TextAlign.end : TextAlign.start,
          style: textTheme.labelSmall?.copyWith(color: palette.textMuted),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: kTabularFigures,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 4),
          Text(
            detail!,
            textAlign: trailing ? TextAlign.end : TextAlign.start,
            style: textTheme.labelSmall?.copyWith(
              color: palette.textMuted,
              fontFeatures: kTabularFigures,
            ),
          ),
        ],
      ],
    );
  }
}

class _MacroTile extends StatelessWidget {
  final String identifier;
  final String label;
  final double intake;
  final double goal;
  final Color color;
  final AppPalette palette;
  final AutoSizeGroup labelGroup;
  final AutoSizeGroup valueGroup;
  final AutoSizeGroup remainingGroup;

  const _MacroTile({
    required this.identifier,
    required this.label,
    required this.intake,
    required this.goal,
    required this.color,
    required this.palette,
    required this.labelGroup,
    required this.valueGroup,
    required this.remainingGroup,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final textScaler = MediaQuery.textScalerOf(context);
    final labelStyle = textTheme.labelMedium!.copyWith(height: 1.4);
    final valueStyle = textTheme.labelSmall!.copyWith(
      height: 1.4,
      fontFeatures: kTabularFigures,
    );
    final remainingTenths = ((goal - intake) * 10).round();
    final overGoal = remainingTenths < 0;
    final remainingGrams = _grams(remainingTenths.abs() / 10);
    final remainingText = overGoal
        ? S.of(context).macroExcessValue(remainingGrams)
        : S.of(context).macroRemainingValue(remainingGrams);
    final remainingStyle = textTheme.titleMedium!.copyWith(
      height: 1.4,
      color: overGoal ? Theme.of(context).colorScheme.error : color,
      fontWeight: FontWeight.w700,
      fontFeatures: kTabularFigures,
    );
    final pct = (goal <= 0) ? 0.0 : (intake / goal).clamp(0.0, 1.0);
    return Semantics(
      identifier: identifier,
      child: InkWell(
        onTap: () => openNutritionGoals(context),
        borderRadius: Dimens.borderRadiusM,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height:
                  textScaler.scale(labelStyle.fontSize!) * labelStyle.height!,
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: AutoSizeText(
                      label,
                      group: labelGroup,
                      maxLines: 1,
                      softWrap: false,
                      minFontSize: 1,
                      stepGranularity: 0.1,
                      style: labelStyle,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            SizedBox(
              width: double.infinity,
              height:
                  textScaler.scale(remainingStyle.fontSize!) *
                  remainingStyle.height!,
              child: AutoSizeText(
                remainingText,
                group: remainingGroup,
                maxLines: 1,
                softWrap: false,
                minFontSize: 1,
                stepGranularity: 0.1,
                style: remainingStyle,
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 6,
                backgroundColor: palette.surfaceMuted,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            SizedBox(
              width: double.infinity,
              height:
                  textScaler.scale(valueStyle.fontSize!) * valueStyle.height!,
              child: AutoSizeText(
                '${_grams(intake)}/${_grams(goal)}g',
                group: valueGroup,
                maxLines: 1,
                softWrap: false,
                minFontSize: 1,
                stepGranularity: 0.1,
                style: valueStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _grams(double value) =>
      value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
}
