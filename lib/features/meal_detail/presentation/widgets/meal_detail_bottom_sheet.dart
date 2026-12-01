import 'package:auto_size_text/auto_size_text.dart';
import 'package:opennutritracker/core/presentation/widgets/meal_type_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_intake_usecase.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/serving_label_localizer.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/core/utils/navigation_predicates.dart';
import 'package:opennutritracker/features/add_meal/presentation/log_tray.dart';
import 'package:opennutritracker/features/add_meal/util/portion_unit.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/calendar_day_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/diary_bloc.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/features/meal_detail/presentation/bloc/meal_detail_bloc.dart';
import 'package:opennutritracker/features/meal_detail/util/food_entry_preferences.dart';
import 'package:opennutritracker/features/meal_detail/util/portion_display.dart';
import 'package:opennutritracker/features/meal_detail/util/food_weight_basis.dart';
import 'package:opennutritracker/features/meal_detail/util/meal_quantity_converter.dart';
import 'package:opennutritracker/generated/l10n.dart';

class MealDetailBottomSheet extends StatefulWidget {
  final MealEntity product;
  final DateTime day;
  final IntakeTypeEntity intakeTypeEntity;
  final TextEditingController quantityTextController;
  final MealDetailBloc? mealDetailBloc;

  final String selectedUnit;

  /// Whether the user chose imperial food units, which the serving entry's
  /// label follows like every other amount on the screen.
  final bool usesImperialUnits;

  final Function(String?, String?) onQuantityOrUnitChanged;

  /// The add-food screen's "To log" list, when the sheet was opened from it.
  ///
  /// While the list is empty the main button still logs this food at once,
  /// as it did before the list existed, and a second button starts a list
  /// instead (#1520). Once the list has items, the main button adds to it.
  final LogTray? logTray;
  final Future<void> Function(LogTrayItem)? onSelectionConfirmed;
  final String? confirmLabel;
  final bool allowMealTypeChange;
  final ValueChanged<IntakeTypeEntity>? onMealTypeChanged;
  final ValueChanged<IntakeTypeEntity>? onOpenDetails;
  final bool submissionEnabled;
  final MealEntity Function(MealEntity)? onCustomPortionsChanged;
  final bool rememberSelection;
  final bool requireCompleteNutrition;
  final Widget Function(BuildContext, Widget editor, Widget actions)?
  layoutBuilder;

  const MealDetailBottomSheet({
    super.key,
    required this.product,
    required this.day,
    required this.intakeTypeEntity,
    required this.quantityTextController,
    required this.onQuantityOrUnitChanged,
    this.mealDetailBloc,
    required this.selectedUnit,
    this.usesImperialUnits = false,
    this.logTray,
    this.onSelectionConfirmed,
    this.confirmLabel,
    this.allowMealTypeChange = true,
    this.onMealTypeChanged,
    this.onOpenDetails,
    this.submissionEnabled = true,
    this.onCustomPortionsChanged,
    this.rememberSelection = true,
    this.requireCompleteNutrition = true,
    this.layoutBuilder,
  });

  @override
  State<MealDetailBottomSheet> createState() => _MealDetailBottomSheetState();
}

class _MealDetailBottomSheetState extends State<MealDetailBottomSheet> {
  final _quantityFocusNode = FocusNode();

  /// Set from the first tap on Add until its submission ends. The save can
  /// wait for the tracked-day lock (#1317) with the sheet still open, and
  /// a second tap would pass the duplicate check again and log the meal
  /// twice.
  bool _submitting = false;
  late IntakeTypeEntity _intakeType;
  String? _lastPortionUnit;

  @override
  void initState() {
    super.initState();
    _intakeType = widget.intakeTypeEntity;
    widget.quantityTextController.addListener(_onQuantityChanged);
    _quantityFocusNode.addListener(_onQuantityFocusChanged);
    // "Add" or "Add to list" follows the list, which a food arriving from
    // a + on the add-food screen changes while this sheet is open.
    widget.logTray?.addListener(_onTrayChanged);
  }

  @override
  void dispose() {
    widget.logTray?.removeListener(_onTrayChanged);
    _quantityFocusNode.removeListener(_onQuantityFocusChanged);
    _quantityFocusNode.dispose();
    widget.quantityTextController.removeListener(_onQuantityChanged);
    super.dispose();
  }

  void _onTrayChanged() => setState(() {});

  /// Whether Add puts the food on the list rather than logging it: the list
  /// holds something or a food is on its way onto it (LogTray.collects).
  bool get _addsToList {
    final logTray = widget.logTray;
    return logTray != null && logTray.collects;
  }

  void _onQuantityFocusChanged() {
    if (_quantityFocusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_quantityFocusNode.hasFocus) return;
        _selectAllQuantityText();
      });
    }
  }

  void _selectAllQuantityText() {
    final text = widget.quantityTextController.text;
    widget.quantityTextController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: text.length,
    );
  }

  void _onQuantityChanged() {
    widget.onQuantityOrUnitChanged(
      widget.quantityTextController.text,
      widget.selectedUnit,
    );
  }

  void _applyQuantity(double quantity, String unit) {
    final text = _formatQuantity(double.parse(quantity.toStringAsFixed(2)));
    _applySelection(text, unit);
  }

  void _applySelection(String text, String unit) {
    widget.quantityTextController.removeListener(_onQuantityChanged);
    widget.quantityTextController.text = text;
    widget.quantityTextController.addListener(_onQuantityChanged);
    widget.onQuantityOrUnitChanged(text, unit);
  }

  String get _mode => isPortionUnit(widget.selectedUnit)
      ? 'serving'
      : ['ml', 'fl.oz'].contains(widget.selectedUnit)
      ? 'ml'
      : 'g';

  Iterable<int> get _portionIndices => visiblePortionIndices(widget.product);

  bool get _hasLegacyPortion =>
      widget.product.portions.isEmpty &&
      (widget.product.scalableServingQuantity ?? 0) > 0;

  double? get _quantity =>
      double.tryParse(widget.quantityTextController.text.replaceAll(',', '.'));

  double get _step => switch (widget.selectedUnit) {
    'oz' || 'fl.oz' => 1,
    _ when _mode == 'serving' => 0.5,
    'ml' => 50,
    _ => 10,
  };

  List<double> get _presets => switch (widget.selectedUnit) {
    'oz' || 'fl.oz' => const [1, 2, 4, 8],
    _ => switch (_mode) {
      'serving' => const [0.5, 1, 2, 3],
      'ml' => const [150, 250, 500],
      _ => const [50, 100, 200],
    },
  };

  void _changeMode(String mode) {
    if (mode == widget.selectedUnit || mode == 'serving' && mode == _mode) {
      return;
    }
    final food = widget.product;
    final oldQuantity = _quantity;
    final base = oldQuantity != null && oldQuantity.isFinite && oldQuantity > 0
        ? convertQuantityToBaseUnit(oldQuantity, widget.selectedUnit, food)
        : null;
    if (mode == 'serving') {
      final available = _portionItems(S.of(context)).map((item) => item.value);
      final index = defaultPortionIndex(food);
      final remembered = _lastPortionUnit;
      final unit = remembered != null && available.contains(remembered)
          ? remembered
          : index != null
          ? portionUnit(index)
          : _hasLegacyPortion
          ? 'serving'
          : defaultServingUnit;
      final count = base == null || _hasLegacyPortion
          ? 1.0
          : base / convertQuantityToBaseUnit(1, unit, food);
      _applyQuantity((count * 2).round().clamp(1, 20000) / 2, unit);
      return;
    }
    if (_mode == 'serving') _lastPortionUnit = widget.selectedUnit;
    if (base == null ||
        widget.selectedUnit == 'g' ||
        widget.selectedUnit == 'ml') {
      final text = widget.quantityTextController.text;
      _applySelection(text, mode);
      return;
    }
    _applyQuantity(base, mode);
  }

  String _displayUnit(S s, String unit) => switch (unit) {
    'ml' => s.milliliterUnit,
    'oz' => s.ozUnit,
    'fl.oz' => s.flOzUnit,
    _ => s.gramUnit,
  };

  void _stepQuantity(int direction) {
    final current = _quantity;
    final value = current != null && current.isFinite ? current : 0.0;
    _applyQuantity(
      (value + direction * _step).clamp(0, 10000).toDouble(),
      widget.selectedUnit,
    );
  }

  Future<void> _addCustomPortion({bool fromCurrent = false}) async {
    final prefs = FoodEntryPreferences.current;
    if (prefs == null || widget.onCustomPortionsChanged == null) return;
    _quantityFocusNode.unfocus();
    final food = widget.product;
    final s = S.of(context);
    var name = s.servingLabel;
    var size = fromCurrent
        ? convertQuantityToBaseUnit(_quantity ?? 0, widget.selectedUnit, food)
        : null;
    var unit = fromCurrent && ['g', 'ml'].contains(widget.selectedUnit)
        ? widget.selectedUnit
        : food.isLiquid
        ? 'ml'
        : 'g';
    final initialSize = size;
    final custom = await showDialog<(String, double, String)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          scrollable: true,
          title: Text(s.foodCustomPortion),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                identifier: 'food-custom-portion-name',
                child: TextFormField(
                  initialValue: name,
                  maxLength: 40,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: s.foodPortionName),
                  onChanged: (text) => update(() => name = text),
                ),
              ),
              Semantics(
                identifier: 'food-custom-portion-size',
                child: TextFormField(
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  initialValue: initialSize == null
                      ? null
                      : _formatQuantity(initialSize),
                  decoration: InputDecoration(
                    labelText: s.foodPortionBaseAmount,
                  ),
                  onChanged: (text) => update(
                    () => size = double.tryParse(
                      text.trim().replaceAll(',', '.'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                identifier: 'food-custom-portion-unit',
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 'g', label: Text(s.gramUnit)),
                    ButtonSegment(value: 'ml', label: Text(s.milliliterUnit)),
                  ],
                  selected: {unit},
                  onSelectionChanged: (selection) =>
                      update(() => unit = selection.single),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(s.dialogCancelLabel),
            ),
            FilledButton(
              onPressed:
                  name.trim().isEmpty ||
                      food.portions.any(
                        (portion) =>
                            portion.label.trim().toLowerCase() ==
                                name.trim().toLowerCase() &&
                            !prefs
                                .customPortions(food)
                                .containsKey(portion.label),
                      ) ||
                      size == null ||
                      !size!.isFinite ||
                      size! <= 0 ||
                      size! > 10000
                  ? null
                  : () => Navigator.pop(context, (name.trim(), size!, unit)),
              child: Text(s.buttonSaveLabel),
            ),
          ],
        ),
      ),
    );
    if (!mounted || custom == null) return;
    await prefs.savePortion(food, custom.$1, custom.$2, unit: custom.$3);
    if (!mounted) return;
    final updated = widget.onCustomPortionsChanged!(
      prefs.withCustomPortions(
        food.withPortions([
          for (final portion in food.portions)
            if (portion.label != custom.$1) portion,
        ]),
      ),
    );
    final index = updated.portions.lastIndexWhere(
      (p) => p.label == custom.$1 && p.gramWeight == custom.$2,
    );
    if (index >= 0) _applyQuantity(1, portionUnit(index));
  }

  Future<void> _deleteCustomPortion() async {
    final prefs = FoodEntryPreferences.current;
    final food = widget.product;
    final index = effectivePortionIndex(widget.selectedUnit);
    if (prefs == null ||
        widget.onCustomPortionsChanged == null ||
        index >= food.portions.length) {
      return;
    }
    final portion = food.portions[index];
    if (prefs.customPortions(food)[portion.label] != portion.gramWeight) {
      return;
    }
    _quantityFocusNode.unfocus();
    final s = S.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.foodDeleteCustomPortion(portion.label)),
        content: Text(s.foodDeleteCustomPortionHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.dialogCancelLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.dialogDeleteLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final quantity = double.tryParse(
      widget.quantityTextController.text.replaceAll(',', '.'),
    );
    final amount = quantity == null
        ? null
        : convertQuantityToBaseUnit(quantity, widget.selectedUnit, food);
    await prefs.deletePortion(food, portion.label);
    if (!mounted) return;
    widget.onCustomPortionsChanged!(
      food.withPortions([
        for (var i = 0; i < food.portions.length; i++)
          if (i != index) food.portions[i],
      ]),
    );
    final unit = food.isLiquid ? 'ml' : 'g';
    if (amount != null && amount.isFinite) {
      _applyQuantity(amount, unit);
    } else {
      widget.onQuantityOrUnitChanged(widget.quantityTextController.text, unit);
    }
  }

  String _baseUnitLabel(S s) =>
      widget.product.isLiquid ? s.milliliterUnit : s.gramUnit;

  Future<void> _rememberSelection(MealEntity product, String unit) async {
    if (!widget.rememberSelection) return;
    try {
      await FoodEntryPreferences.current?.remember(product, unit);
    } catch (_) {
      // A preference write must not prevent logging food.
    }
  }

  String _formatQuantity(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final missing =
        widget.requireCompleteNutrition && _hasRequiredProductInfoMissing();
    final portionItems = _portionItems(s);
    final quantity = double.tryParse(
      widget.quantityTextController.text.replaceAll(',', '.'),
    );
    final selectedPortionIndex = effectivePortionIndex(widget.selectedUnit);
    final canManagePortions =
        widget.onCustomPortionsChanged != null &&
        FoodEntryPreferences.current != null;
    final selectedCustomPortion =
        _mode == 'serving' &&
        selectedPortionIndex < widget.product.portions.length &&
        FoodEntryPreferences.current?.customPortions(
              widget.product,
            )[widget.product.portions[selectedPortionIndex].label] ==
            widget.product.portions[selectedPortionIndex].gramWeight;
    final canSubmit =
        !missing &&
        widget.submissionEnabled &&
        !_submitting &&
        quantity != null &&
        quantity.isFinite &&
        quantity > 0 &&
        quantity <= 10000;
    final editor = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.allowMealTypeChange) ...[
          MealTypeSelector(
            identifier: 'food-detail-meal-type',
            value: _intakeType,
            onChanged: _submitting
                ? null
                : (type) {
                    setState(() => _intakeType = type);
                    widget.onMealTypeChanged?.call(type);
                  },
          ),
          const SizedBox(height: 12),
        ],
        if (!missing) ...[
          Semantics(
            identifier: 'meal-detail-unit',
            container: true,
            child: _UnitModeSwitcher(
              selectedMode: _mode,
              disabled: _submitting,
              modes: [
                ('serving', s.foodPortionMode),
                ('g', s.foodMassMode),
                ('ml', s.foodVolumeMode),
              ],
              onChanged: _changeMode,
            ),
          ),
          if (_mode == 'serving') ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    identifier: 'meal-detail-portion',
                    container: true,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(widget.selectedUnit),
                      isExpanded: true,
                      itemHeight: null,
                      initialValue:
                          portionItems.any(
                            (item) => item.value == widget.selectedUnit,
                          )
                          ? widget.selectedUnit
                          : null,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: s.foodPortionSpec,
                      ),
                      items: portionItems,
                      onChanged: _submitting
                          ? null
                          : (unit) {
                              if (unit != null) {
                                _applySelection(
                                  widget.quantityTextController.text,
                                  unit,
                                );
                              }
                            },
                    ),
                  ),
                ),
                if (canManagePortions)
                  Semantics(
                    identifier: 'food-add-custom-portion',
                    child: IconButton(
                      onPressed: _submitting ? null : _addCustomPortion,
                      icon: const Icon(Icons.add_rounded),
                      tooltip: s.foodAddCustomPortionLabel,
                    ),
                  ),
                if (canManagePortions && selectedCustomPortion)
                  Semantics(
                    identifier: 'food-delete-custom-portion',
                    child: IconButton(
                      onPressed: _submitting ? null : _deleteCustomPortion,
                      tooltip: s.dialogDeleteLabel,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                identifier: 'meal-detail-quantity-decrease',
                child: IconButton.outlined(
                  tooltip: s.foodDecreaseQuantity,
                  onPressed: _submitting || quantity == null || quantity <= 0
                      ? null
                      : () => _stepQuantity(-1),
                  icon: const Icon(Icons.remove_rounded),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  identifier: 'meal-detail-quantity',
                  container: true,
                  child: TextFormField(
                    controller: widget.quantityTextController,
                    focusNode: _quantityFocusNode,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontFeatures: kTabularFigures,
                    ),
                    onTap: _selectAllQuantityText,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _quantityFocusNode.unfocus(),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d+([.,]\d{0,2})?$'),
                      ),
                    ],
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(
                        borderRadius: Dimens.borderRadiusM,
                      ),
                      labelText: _mode == 'serving'
                          ? s.quantityLabel
                          : _mode == 'ml'
                          ? s.foodVolumeMode
                          : s.foodMassMode,
                      suffixText: _mode == 'serving'
                          ? null
                          : _displayUnit(s, widget.selectedUnit),
                      helperText:
                          _mode == 'serving' &&
                              quantity != null &&
                              quantity.isFinite
                          ? '= ${_formatQuantity(double.parse(convertQuantityToBaseUnit(quantity, widget.selectedUnit, widget.product).toStringAsFixed(2)))} ${_baseUnitLabel(s)}'
                          : foodWeightBasisLabel(s, widget.product.name),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                identifier: 'meal-detail-quantity-increase',
                child: IconButton.outlined(
                  tooltip: s.foodIncreaseQuantity,
                  onPressed: _submitting || (quantity ?? 0) >= 10000
                      ? null
                      : () => _stepQuantity(1),
                  icon: const Icon(Icons.add_rounded),
                ),
              ),
            ],
          ),
          Builder(
            builder: (context) {
              final theme = Theme.of(context);
              final palette = theme.brightness == Brightness.dark
                  ? AppPalette.dark
                  : AppPalette.light;
              final accent = theme.colorScheme.primary;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in _presets)
                    Builder(
                      builder: (context) {
                        final selected = quantity == preset;
                        return Semantics(
                          identifier:
                              'meal-detail-preset-${_formatQuantity(preset).replaceAll('.', '-')}',
                          child: ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: palette.surface,
                            selectedColor: accent.withValues(alpha: 0.16),
                            side: BorderSide(
                              color: selected ? accent : palette.border,
                            ),
                            labelStyle: theme.textTheme.labelMedium?.copyWith(
                              color: selected ? accent : palette.textStrong,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                            label: Text(
                              _mode == 'serving'
                                  ? _formatQuantity(preset)
                                  : '${_formatQuantity(preset)} ${_displayUnit(s, widget.selectedUnit)}',
                            ),
                            selected: selected,
                            showCheckmark: false,
                            onSelected: _submitting
                                ? null
                                : (_) => _applyQuantity(
                                    preset,
                                    widget.selectedUnit,
                                  ),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
          if (_mode != 'serving' &&
              canManagePortions &&
              quantity != null &&
              quantity.isFinite &&
              quantity > 0)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                identifier: 'food-save-current-as-portion',
                child: TextButton.icon(
                  onPressed: _submitting
                      ? null
                      : () => _addCustomPortion(fromCurrent: true),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(s.foodSaveCurrentAsPortion),
                ),
              ),
            ),
        ],
        if (missing)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '${s.missingProductInfo}\n${s.missingProductInfoFields(_missingRequiredProductInfo().join(', '))}',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
    final addAction = Semantics(
      identifier: 'meal-detail-add',
      container: widget.onOpenDetails != null,
      child: FilledButton.icon(
        onPressed: canSubmit
            ? () => onAddButtonPressed(context, toList: _addsToList)
            : null,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
        icon: Icon(
          widget.onSelectionConfirmed != null
              ? Icons.check_rounded
              : Icons.add_rounded,
        ),
        label: AutoSizeText(
          widget.confirmLabel ?? (_addsToList ? s.addToListLabel : s.addLabel),
          maxLines: 1,
          minFontSize: 10,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      ),
    );
    final actions = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.onOpenDetails case final openDetails?)
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Semantics(
                      identifier: 'food-quantity-full-details',
                      container: true,
                      child: OutlinedButton(
                        onPressed: _submitting
                            ? null
                            : () => openDetails(_intakeType),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                        child: AutoSizeText(
                          s.foodQuantityFullDetails,
                          maxLines: 1,
                          minFontSize: 10,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(flex: 3, child: addAction),
                ],
              )
            else
              addAction,
            if (widget.logTray != null && !_addsToList)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  identifier: 'meal-detail-add-to-list',
                  child: OutlinedButton.icon(
                    onPressed: canSubmit
                        ? () => onAddButtonPressed(context, toList: true)
                        : null,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.playlist_add_rounded),
                    label: Text(s.addToListLabel),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return widget.layoutBuilder?.call(context, editor, actions) ??
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: editor,
            ),
            actions,
          ],
        );
  }

  bool _hasRequiredProductInfoMissing() =>
      _missingRequiredProductInfo().isNotEmpty;

  /// The labels of the required values the product lacks, so the warning
  /// can say which one is missing (#1474).
  List<String> _missingRequiredProductInfo() {
    final productNutriments = widget.product.nutriments;
    final s = S.of(context);
    return [
      if (productNutriments.energyKcal100 == null) s.energyLabel,
      if (productNutriments.carbohydrates100 == null) s.carbohydrateLabel,
      if (productNutriments.fat100 == null) s.fatLabel,
      if (productNutriments.proteins100 == null) s.proteinLabel,
    ];
  }

  /// Logs the food, or with [toList] puts it on the add-food screen's list.
  Future<void> onAddButtonPressed(
    BuildContext context, {
    bool toList = false,
  }) async {
    // Checked here, not only through the disabled button: a second tap
    // can land before the rebuild that disables it.
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await _submit(context, toList: toList);
    } finally {
      // A save that succeeds leaves the sheet; a rejected quantity, a
      // cancelled duplicate or a failed save lets the user try again.
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submit(BuildContext context, {required bool toList}) async {
    // Validate quantity (#209, #210)
    final quantityText = widget.quantityTextController.text.replaceAll(
      ',',
      '.',
    );
    final quantity = double.tryParse(quantityText);

    if (quantity == null || !quantity.isFinite || quantity <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.of(context).loggingAmountInvalid)),
      );
      return;
    }

    // Reasonable maximum limit per meal (#210)
    if (quantity > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.of(context).loggingAmountInvalid)),
      );
      return;
    }

    final product = widget.product;
    final unit = widget.selectedUnit;
    final amount = convertQuantityToBaseUnit(quantity, unit, product);
    final intakeType = _intakeType;
    if (!amount.isFinite || amount <= 0) return;

    // A confirmed choice is returned to the caller; no duplicate check or
    // diary write belongs to the quick picker or an existing-entry edit.
    if (widget.onSelectionConfirmed != null) {
      await _rememberSelection(product, unit);
      if (!context.mounted) return;
      await widget.onSelectionConfirmed!(
        LogTrayItem(
          meal: widget.product,
          intakeType: _intakeType,
          unit: storedUnit(unit),
          selectionUnit: unit,
          amount: amount,
          amountLabel: logTrayAmountLabel(
            context,
            quantity,
            unit,
            widget.product,
          ),
        ),
      );
      return;
    }

    // Check for duplicate additions (#212)
    final isDuplicate = await _checkForDuplicate(context);
    if (!context.mounted) return;
    if (isDuplicate) {
      final shouldAdd = await _showDuplicateDialog(context);
      if (!context.mounted) return;
      if (shouldAdd != true) return;
    }

    final logTray = widget.logTray;
    // Asked again rather than taken from the press: a food can reach the
    // list during the checks above, and logging on its own would leave it.
    if (logTray != null && (toList || logTray.collects)) {
      await _rememberSelection(product, unit);
      if (!context.mounted) return;
      // Onto the list, with exactly what `addIntake` below would have been
      // given; the add-food screen writes it when the list is logged.
      logTray.add(
        LogTrayItem(
          meal: product,
          intakeType: intakeType,
          unit: storedUnit(unit),
          selectionUnit: unit,
          amount: amount,
          amountLabel: logTrayAmountLabel(context, quantity, unit, product),
        ),
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(S.of(context).logTrayAddedLabel)));
      // Back to the list, past the scanner too when that is how the user
      // came: it replaced itself with this screen.
      Navigator.of(
        context,
      ).popUntil(namedRouteOrFirst(NavigationOptions.addMealRoute));
      return;
    }

    // The refreshes below only see the intake once it is stored, which
    // can wait for the tracked-day lock (#1317).
    await widget.mealDetailBloc!.addIntake(
      context,
      unit,
      amount.toString(),
      intakeType,
      product,
      widget.day,
    );
    await _rememberSelection(product, unit);

    // Refresh Home Page
    locator<HomeBloc>().add(const LoadItemsEvent());

    // Refresh Diary Page - Pass the day to preserve selection (#154)
    locator<DiaryBloc>().add(const LoadDiaryYearEvent());
    locator<CalendarDayBloc>().add(const RefreshCalendarDayEvent());

    if (!context.mounted) return;
    // Show snackbar and return to dashboard
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(S.of(context).infoAddedIntakeLabel)));
    Navigator.of(
      context,
    ).popUntil(namedRouteOrFirst(NavigationOptions.mainRoute));
  }

  // #212: Check if this meal was already added today for the same meal type
  Future<bool> _checkForDuplicate(BuildContext context) async {
    final getIntakeUsecase = locator<GetIntakeUsecase>();
    final List<IntakeEntity> todayIntakes;

    switch (_intakeType) {
      case IntakeTypeEntity.breakfast:
        todayIntakes = await getIntakeUsecase.getBreakfastIntakeByDay(
          widget.day,
        );
        break;
      case IntakeTypeEntity.lunch:
        todayIntakes = await getIntakeUsecase.getLunchIntakeByDay(widget.day);
        break;
      case IntakeTypeEntity.dinner:
        todayIntakes = await getIntakeUsecase.getDinnerIntakeByDay(widget.day);
        break;
      case IntakeTypeEntity.snack:
        todayIntakes = await getIntakeUsecase.getSnackIntakeByDay(widget.day);
        break;
    }

    // Check if meal with same code or name already exists
    return todayIntakes.any(
      (intake) =>
          (widget.product.code != null &&
              intake.meal.code == widget.product.code) ||
          (widget.product.name != null &&
              intake.meal.name == widget.product.name),
    );
  }

  // #212: Show confirmation dialog for duplicate meals
  Future<bool?> _showDuplicateDialog(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(S.of(context).warningLabel),
          content: Text(S.of(context).duplicateMealDialogContent),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(S.of(context).dialogCancelLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(S.of(context).addLabel),
            ),
          ],
        );
      },
    );
  }

  List<DropdownMenuItem<String>> _portionItems(S s) => [
    for (final index in _portionIndices)
      DropdownMenuItem(
        value: portionUnit(index),
        child: Text(
          portionDisplayLabel(
            widget.product.portions[index],
            _displayUnit(
              s,
              FoodEntryPreferences.current?.customPortionUnit(
                    widget.product,
                    widget.product.portions[index].label,
                  ) ??
                  (widget.product.isLiquid ? 'ml' : 'g'),
            ),
            localizedLabel: localizeServingLabel(
              s,
              widget.product.portions[index].label,
            ),
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    if (_hasLegacyPortion)
      DropdownMenuItem(
        value: 'serving',
        child: Text(
          widget.product.servingSize?.trim().isNotEmpty == true
              ? localizeServingLabel(s, widget.product.servingSize!)
              : '${s.servingLabel} · ${widget.product.scalableServingQuantity} ${_baseUnitLabel(s)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    if (_portionIndices.isEmpty && !_hasLegacyPortion ||
        widget.selectedUnit == defaultServingUnit)
      DropdownMenuItem(
        value: defaultServingUnit,
        child: Text(
          '${s.servingLabel} · ${_formatQuantity(defaultServingAmount)} ${_baseUnitLabel(s)}',
        ),
      ),
  ];
}

class _UnitModeSwitcher extends StatelessWidget {
  final String selectedMode;
  final bool disabled;
  final List<(String, String)> modes;
  final ValueChanged<String> onChanged;

  const _UnitModeSwitcher({
    required this.selectedMode,
    required this.disabled,
    required this.modes,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final accent = theme.colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (value, label) in modes)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: selectedMode == value,
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: disabled ? null : () => onChanged(value),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        decoration: selectedMode == value
                            ? BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.28),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              )
                            : null,
                        child: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: selectedMode == value
                                ? theme.colorScheme.onPrimary
                                : palette.textStrong,
                            fontWeight: selectedMode == value
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
