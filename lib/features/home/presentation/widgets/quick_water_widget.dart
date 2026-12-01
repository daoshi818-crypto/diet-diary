import 'package:opennutritracker/features/home/presentation/widgets/log_water_dialog.dart';
import 'package:flutter/material.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/calc/unit_calc.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// #32: hydration chip that sits next to the weight chip on the home
/// screen. Reads `waterMlToday` and `waterGoalMl` from `HomeLoadedState`
/// so it stays consistent with whatever logical day the rest of the
/// home view is using.
class QuickWaterWidget extends StatelessWidget {
  final int waterMlToday;
  final int waterGoalMl;
  // #1306: water is a food volume, so it follows the food unit preference.
  final bool usesImperialUnits;

  const QuickWaterWidget({
    super.key,
    required this.waterMlToday,
    required this.waterGoalMl,
    this.usesImperialUnits = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final label = usesImperialUnits
        ? s.waterChipLabelFlOz(
            UnitCalc.mlToFlOz(waterMlToday.toDouble()).round(),
            UnitCalc.mlToFlOz(waterGoalMl.toDouble()).round(),
          )
        : s.waterChipLabel(waterMlToday, waterGoalMl);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    final progress = waterGoalMl > 0
        ? (waterMlToday / waterGoalMl).clamp(0.0, 1.0)
        : 0.0;

    final cupMl = usesImperialUnits
        ? UnitCalc.flOzToMl(LogWaterDialog.sliderDefaultFlOz.toDouble()).round()
        : LogWaterDialog.sliderDefaultMl;
    final addCupLabel = usesImperialUnits
        ? s.logWaterAmountLabelFlOz(LogWaterDialog.sliderDefaultFlOz)
        : s.logWaterAmountLabel(cupMl);

    return AppCard(
      variant: AppCardVariant.outlined,
      borderRadius: 20,
      child: Stack(
        alignment: AlignmentDirectional.center,
        children: [
          if (progress > 0)
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: progress,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [
                        palette.waterColor.withValues(
                          alpha: isDark ? 0.24 : 0.16,
                        ),
                        palette.waterColor.withValues(
                          alpha: isDark ? 0.14 : 0.08,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    identifier: 'home-water-chip',
                    child: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => LogWaterDialog(
                          usesImperialUnits: usesImperialUnits,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          12,
                          0,
                          12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.water_drop_outlined,
                              size: 18,
                              color: palette.waterColor,
                            ),
                            const SizedBox(width: Dimens.spacing8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    s.trendsWaterLabel,
                                    style: textTheme.labelMedium,
                                  ),
                                  Text(
                                    label,
                                    style: textTheme.labelLarge?.copyWith(
                                      color: palette.textStrong,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: kTabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Semantics(
                  identifier: 'home-water-add',
                  child: IconButton(
                    tooltip: addCupLabel,
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    onPressed: () => locator<HomeBloc>().addWaterIntake(cupMl),
                    icon: Ink(
                      width: 32,
                      height: 32,
                      decoration: ShapeDecoration(
                        color: palette.waterColor,
                        shape: const CircleBorder(),
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: 18,
                        color:
                            ThemeData.estimateBrightnessForColor(
                                  palette.waterColor,
                                ) ==
                                Brightness.dark
                            ? Colors.white
                            : Colors.black,
                      ),
                    ),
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
