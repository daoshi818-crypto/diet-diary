import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/meal_detail/meal_detail_screen.dart';
import 'package:opennutritracker/features/meal_detail/presentation/widgets/meal_detail_macro_nutrients.dart';
import 'package:flutter/material.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/features/add_meal/presentation/log_tray.dart';
import 'package:opennutritracker/core/utils/calc/unit_calc.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/util/portion_unit.dart';
import 'package:opennutritracker/features/meal_detail/presentation/bloc/meal_detail_bloc.dart';
import 'package:opennutritracker/features/meal_detail/presentation/widgets/meal_detail_bottom_sheet.dart';
import 'package:opennutritracker/features/meal_detail/util/meal_quantity_converter.dart';
import 'package:opennutritracker/features/meal_detail/util/food_entry_preferences.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// The recording screen's own quantity controls, reused for quick add and edit.
/// No storage is written until the caller receives a confirmed selection.
class FoodQuantityDialog extends StatefulWidget {
  final MealEntity meal;
  final DateTime day;
  final IntakeTypeEntity type;
  final bool usesImperialUnits;
  final IntakeEntity? editingIntake;
  final bool asBottomSheet;
  final LogTray? detailLogTray;
  final LogTrayItem? initialItem;
  final (double, String)? initialQuantity;
  final bool requireQuantity;
  final String? confirmLabel;
  final bool allowMealTypeChange;
  final bool requireCompleteNutrition;

  const FoodQuantityDialog({
    super.key,
    required this.meal,
    required this.day,
    required this.type,
    required this.usesImperialUnits,
    this.editingIntake,
    this.asBottomSheet = false,
    this.detailLogTray,
    this.initialItem,
    this.initialQuantity,
    this.requireQuantity = false,
    this.confirmLabel,
    this.allowMealTypeChange = true,
    this.requireCompleteNutrition = true,
  });

  @override
  State<FoodQuantityDialog> createState() => _FoodQuantityDialogState();
}

class _FoodQuantityDialogState extends State<FoodQuantityDialog> {
  late final TextEditingController _quantity;
  late String _unit;
  late MealEntity _food;
  bool _nutritionOpen = false;
  bool _nutritionEdited = false;
  late final List<TextEditingController> _nutrition;

  @override
  void initState() {
    super.initState();
    final prefs = FoodEntryPreferences.current;
    final meal = _food = prefs?.withCustomPortions(widget.meal) ?? widget.meal;
    final edit = widget.editingIntake;
    final initialAmount = edit?.amount ?? widget.initialItem?.amount;
    final rawUnit = meal.isLiquid ? UnitDropdownItem.ml : UnitDropdownItem.g;
    double quantity;
    if (initialAmount != null) {
      _unit = rawUnit.toString();
      quantity = initialAmount;
      if (widget.usesImperialUnits) {
        _unit = meal.isLiquid
            ? UnitDropdownItem.flOz.toString()
            : UnitDropdownItem.oz.toString();
        quantity = meal.isLiquid
            ? UnitCalc.mlToFlOz(quantity)
            : UnitCalc.gToOz(quantity);
      }
    } else {
      _unit = rawUnit.toString();
      quantity = 100;
      if (widget.usesImperialUnits) {
        _unit = meal.isLiquid
            ? UnitDropdownItem.flOz.toString()
            : UnitDropdownItem.oz.toString();
        quantity = 1;
      }
    }
    if (edit != null) {
      if (edit.unit == 'serving' && edit.meal.scalableServingQuantity != null) {
        final size = edit.meal.scalableServingQuantity!;
        final spec = meal.portions.indexWhere(
          (p) => p.label == edit.meal.servingSize && p.gramWeight == size,
        );
        if (spec >= 0 || meal.portions.isEmpty) {
          _unit = spec < 0 ? 'serving' : portionUnit(spec);
          quantity = edit.amount / size;
        }
      } else if (['g', 'ml', 'oz', 'fl.oz'].contains(edit.unit)) {
        _unit = edit.unit;
        quantity = edit.amount / convertQuantityToBaseUnit(1, _unit, meal);
      }
    }
    if (edit == null) {
      final pendingUnit = widget.initialItem?.selectionUnit;
      final remembered =
          pendingUnit ?? (initialAmount == null ? prefs?.lastUnit(meal) : null);
      if (remembered != null) {
        _unit = remembered;
        quantity = initialAmount == null
            ? (isPortionUnit(_unit) || ['oz', 'fl.oz'].contains(_unit)
                  ? 1
                  : 100)
            : initialAmount / convertQuantityToBaseUnit(1, _unit, meal);
      }
    }
    final prefill = widget.initialQuantity;
    if (prefill != null) {
      quantity = prefill.$1;
      _unit = prefill.$2;
    }
    _quantity = TextEditingController(
      text: widget.requireQuantity && prefill == null && initialAmount == null
          ? ''
          : _number(quantity),
    );
    final n = meal.nutriments;
    _nutrition =
        [
              n.energyKcal100,
              n.carbohydrates100,
              n.fat100,
              n.proteins100,
              n.fiber100,
              n.sugars100,
              n.saturatedFat100,
              n.sodium100,
            ]
            .map(
              (v) => TextEditingController(text: v == null ? '' : v.toString()),
            )
            .toList();
    for (final c in _nutrition) {
      c.addListener(_nutritionChanged);
    }
    _update(_quantity.text, _unit);
  }

  @override
  void dispose() {
    _quantity.dispose();
    for (final c in _nutrition) {
      c.removeListener(_nutritionChanged);
      c.dispose();
    }
    super.dispose();
  }

  String _number(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);

  void _update(String? quantity, String? unit) {
    if (unit != null) _unit = unit;
    if (mounted) setState(() {});
  }

  void _nutritionChanged() => setState(() => _nutritionEdited = true);

  double? _value(int index) =>
      double.tryParse(_nutrition[index].text.trim().replaceAll(',', '.'));

  bool _validNutrient(int index) {
    if (index >= 4 && _nutrition[index].text.trim().isEmpty) return true;
    final value = _value(index);
    return value != null && value.isFinite && value >= 0;
  }

  bool get _nutritionValid => List.generate(8, (i) => i).every(_validNutrient);

  MealEntity get _meal {
    if (widget.editingIntake == null || !_nutritionEdited || !_nutritionValid) {
      return _food;
    }
    return _food.withNutriments(
      widget.meal.nutriments.withEditedValues(
        energyKcal100: _value(0),
        carbohydrates100: _value(1),
        fat100: _value(2),
        proteins100: _value(3),
        fiber100: _value(4),
        sugars100: _value(5),
        saturatedFat100: _value(6),
        sodium100: _value(7),
      ),
    );
  }

  Widget _nutritionEditor(BuildContext context) {
    final s = S.of(context);
    final labels = [
      s.quickAddEnergyLabelKcal,
      s.carbsLabel,
      s.fatLabel,
      s.proteinLabel,
      s.fiberLabel,
      s.sugarLabel,
      s.saturatedFatLabel,
      s.sodiumLabel,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          identifier: 'food-edit-nutrition',
          child: TextButton.icon(
            onPressed: () => setState(() => _nutritionOpen = !_nutritionOpen),
            icon: Icon(_nutritionOpen ? Icons.expand_less : Icons.tune_rounded),
            label: Text(s.loggingEditNutrition),
          ),
        ),
        if (_nutritionOpen) ...[
          Text(
            s.loggingNutritionPer100(
              widget.meal.isLiquid ? s.milliliterUnit : s.gramUnit,
            ),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _nutrition.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                identifier: 'food-nutrient-$i',
                child: TextFormField(
                  controller: _nutrition[i],
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontFeatures: kTabularFigures,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: i == _nutrition.length - 1
                      ? TextInputAction.done
                      : TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: labels[i],
                    suffixText: i == 0
                        ? 'kcal'
                        : i == 7
                        ? 'mg'
                        : s.gramUnit,
                    errorText: _validNutrient(i)
                        ? null
                        : s.loggingNutrientInvalid,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final amount = double.tryParse(_quantity.text.replaceAll(',', '.'));
    final base = amount != null && amount.isFinite && amount > 0
        ? convertQuantityToBaseUnit(amount, _unit, _food)
        : 0.0;
    final meal = _meal;
    final baseUnit = meal.isLiquid ? s.milliliterUnit : s.gramUnit;
    final equivalent = '${_number(base)} $baseUnit';
    final subtitle = [
      if (meal.brands?.trim().isNotEmpty == true) meal.brands!.trim(),
      if (meal.mealQuantity?.trim().isNotEmpty == true)
        [
          meal.mealQuantity!,
          if (meal.mealUnit != null) meal.mealUnit!,
        ].join(' '),
    ].join(' · ');
    final content = MealDetailBottomSheet(
      product: meal,
      requireCompleteNutrition: widget.requireCompleteNutrition,
      submissionEnabled: widget.editingIntake == null || _nutritionValid,
      day: widget.day,
      intakeTypeEntity: widget.type,
      allowMealTypeChange:
          widget.editingIntake == null && widget.allowMealTypeChange,
      quantityTextController: _quantity,
      rememberSelection: widget.editingIntake == null,
      onCustomPortionsChanged: FoodEntryPreferences.current == null
          ? null
          : (updated) {
              setState(() => _food = updated);
              return _food;
            },
      selectedUnit: _unit,
      usesImperialUnits: widget.usesImperialUnits,
      onQuantityOrUnitChanged: _update,
      onOpenDetails: widget.detailLogTray == null
          ? null
          : (type) {
              final nav = Navigator.of(context);
              final args = MealDetailScreenArguments(
                meal,
                type,
                widget.day,
                widget.usesImperialUnits,
                logTray: widget.detailLogTray,
                initialSelection: (_quantity.text, _unit),
              );
              nav.pop();
              nav.pushNamed(NavigationOptions.mealDetailRoute, arguments: args);
            },
      confirmLabel:
          widget.confirmLabel ??
          (widget.editingIntake != null || widget.initialItem != null
              ? s.buttonSaveLabel
              : widget.detailLogTray == null
              ? s.loggingConfirmAmount
              : s.foodQuantityConfirmToList),
      onSelectionConfirmed: (item) async {
        if (widget.editingIntake == null) {
          Navigator.of(context).pop(item);
          return;
        }
        Navigator.of(context).pop(
          LogTrayItem(
            meal: recordedPortion(item.meal, item.selectionUnit ?? item.unit),
            unit: item.unit,
            selectionUnit: item.selectionUnit,
            amount: item.amount,
            intakeType: item.intakeType,
            amountLabel: item.amountLabel,
          ),
        );
      },
      layoutBuilder: (context, editor, actions) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            meal.nutriments.energyPerUnit == null
                ? '—'
                : EnergyDisplay.formatWithUnit(
                    context,
                    base * meal.nutriments.energyPerUnit!,
                  ),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w800,
              fontFeatures: kTabularFigures,
            ),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                isPortionUnit(_unit)
                    ? s.foodQuantityPortionSummary(
                        _quantity.text,
                        logTrayUnitLabel(context, _unit, meal),
                        equivalent,
                      )
                    : logTrayAmountLabel(context, amount ?? 0, _unit, meal),
              ),
              if (isPortionUnit(_unit) || _unit == 'oz' || _unit == 'fl.oz')
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      s.foodQuantityEquivalent(equivalent),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PortionMacroCards(meal: meal, amount: base),
          const SizedBox(height: 16),
          editor,
          if (widget.editingIntake != null) _nutritionEditor(context),
          actions,
        ],
      ),
    );
    final theme = Theme.of(context);
    final palette = theme.brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final sheet = Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: GlassSurface(
              intensity: GlassIntensity.sheet,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurfaceVariant.withValues(alpha: 0.30),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.meal.name ?? '?',
                                style: theme.textTheme.titleLarge,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (subtitle.isNotEmpty)
                                Text(
                                  subtitle,
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        Semantics(
                          identifier: 'food-quantity-close',
                          child: IconButton.filledTonal(
                            tooltip: s.dialogCloseLabel,
                            style: IconButton.styleFrom(
                              minimumSize: const Size.square(44),
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      child: Theme(
                        data: theme.copyWith(
                          inputDecorationTheme: theme.inputDecorationTheme
                              .copyWith(
                                filled: true,
                                fillColor: palette.surface,
                              ),
                        ),
                        child: content,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.asBottomSheet) return sheet;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: sheet,
    );
  }
}

Future<LogTrayItem?> showFoodQuantitySheet({
  required BuildContext context,
  required MealEntity meal,
  required DateTime day,
  required IntakeTypeEntity type,
  required bool usesImperialUnits,
  LogTray? detailLogTray,
  IntakeEntity? editingIntake,
  LogTrayItem? initialItem,
  (double, String)? initialQuantity,
  bool requireQuantity = false,
  String? confirmLabel,
  bool allowMealTypeChange = true,
  bool requireCompleteNutrition = true,
}) => showModalBottomSheet<LogTrayItem>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (context) => FoodQuantityDialog(
    meal: meal,
    day: day,
    type: type,
    usesImperialUnits: usesImperialUnits,
    editingIntake: editingIntake,
    detailLogTray: detailLogTray,
    initialItem: initialItem,
    initialQuantity: initialQuantity,
    requireQuantity: requireQuantity,
    confirmLabel: confirmLabel,
    allowMealTypeChange: allowMealTypeChange,
    requireCompleteNutrition: requireCompleteNutrition,
    asBottomSheet: true,
  ),
);
