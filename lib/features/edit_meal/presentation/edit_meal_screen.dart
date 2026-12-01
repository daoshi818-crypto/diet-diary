import 'dart:async';
import 'dart:math' as math;

import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:image_picker/image_picker.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/presentation/widgets/ambient_canvas.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_portion_entity.dart';
import 'package:opennutritracker/features/meal_detail/util/food_entry_preferences.dart';
import 'package:opennutritracker/features/edit_meal/presentation/widgets/edit_meal_portions.dart';
import 'package:opennutritracker/core/presentation/widgets/user_image_picker_tile.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/barcode_validator.dart';
import 'package:opennutritracker/core/utils/user_image_storage.dart';
import 'package:opennutritracker/core/utils/calc/unit_calc.dart';
import 'package:opennutritracker/core/utils/custom_text_input_formatter.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/core/utils/extensions.dart';
import 'package:opennutritracker/core/utils/food_name_validator.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/core/utils/navigation_predicates.dart';
import 'package:opennutritracker/features/add_meal/presentation/log_tray.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/edit_meal/presentation/bloc/edit_meal_bloc.dart';
import 'package:opennutritracker/features/edit_meal/presentation/widgets/default_meal_image.dart';
import 'package:opennutritracker/features/meal_detail/meal_detail_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class EditMealScreen extends StatefulWidget {
  const EditMealScreen({super.key});

  @override
  State<EditMealScreen> createState() => _EditMealScreenState();
}

class _EditMealScreenState extends State<EditMealScreen> {
  final log = Logger('EditMealScreen');
  late MealEntity _mealEntity;
  late DateTime _day;
  late IntakeTypeEntity _intakeTypeEntity;
  late bool _usesImperialUnits;
  LogTray? _logTray;

  late bool _editOnly;
  late bool _returnTemplate;

  late EditMealBloc _editMealBloc;

  /// Tracks the active form view (#232). Hydrated from ConfigDBO once the
  /// bloc finishes loading, and persisted back whenever the user toggles.
  CustomMealFormMode _formMode = CustomMealFormMode.simple;
  bool _formModeHydrated = false;

  final _nameTextController = TextEditingController();
  final _brandsTextController = TextEditingController();
  final _barcodeTextController = TextEditingController();
  final _mealQuantityTextController = TextEditingController();
  final _servingQuantityTextController = TextEditingController();
  final _baseQuantityTextController = TextEditingController();
  final _kcalTextController = TextEditingController();
  final _carbsTextController = TextEditingController();
  final _fatTextController = TextEditingController();
  final _proteinTextController = TextEditingController();
  // Advanced-mode micronutrient controllers (#232 follow-up: all 10 panel nutrients)
  final _fiberTextController = TextEditingController();
  final _saturatedFatTextController = TextEditingController();
  final _sugarsTextController = TextEditingController();
  final _sodiumTextController = TextEditingController();
  final _calciumTextController = TextEditingController();
  final _ironTextController = TextEditingController();
  final _potassiumTextController = TextEditingController();
  final _magnesiumTextController = TextEditingController();
  final _vitaminDTextController = TextEditingController();
  final _vitaminB12TextController = TextEditingController();

  late String selectedUnit;
  double? _presetBasis = 100;
  late final Map<TextEditingController, double?> _originalMicros;
  final _editedMicros = <TextEditingController>{};
  late final Map<String, EditMealPortion> _originalPortions;
  late final Map<String, EditMealPortion> _portions;
  bool _isTotal = false;
  // Default on so behaviour matches what existing users are used to — the
  // meal is saved to their custom list unless they actively untick the box.
  // #249 adds the *option* to skip the save; it does not change the default.
  bool _saveForLater = true;

  // didChangeDependencies is called on every dependency change, including
  // ones triggered by Navigator pops returning from sub-pages (the barcode
  // scanner among them). Without this guard the controllers would get
  // re-seeded from _mealEntity.code on every return, wiping a value the
  // user just scanned into the field.
  bool _initialised = false;

  /// Tracks the unit the energy field was last rendered in, so that when
  /// the user flips between kcal and kJ in Settings mid-edit we can
  /// re-display the same underlying energy in the new unit. `null` until
  /// the first build seeds the field.
  bool? _lastRenderedUsesKj;

  // #64 follow-up: user-attached photo for a custom meal. Mirrors
  // _mealEntity.localImagePath but is held separately so the picker
  // can update the on-screen preview before the parent entity is
  // rebuilt at save time.
  String? _localImagePath;
  bool _localImageCleared = false;

  @override
  void initState() {
    super.initState();
    // Initialize once, not during build.
    _editMealBloc = locator<EditMealBloc>();
    _editMealBloc.add(InitializeEditMealEvent());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;

    final args =
        ModalRoute.of(context)?.settings.arguments as EditMealScreenArguments;
    _mealEntity = args.mealEntity;
    _day = args.day;
    _intakeTypeEntity = args.intakeTypeEntity;
    _usesImperialUnits = args.usesImperialUnits;
    _editOnly = args.editOnly;
    _returnTemplate = args.templateName != null;
    _logTray = args.logTray;

    _nameTextController.text = args.templateName ?? _mealEntity.name ?? "";
    _brandsTextController.text = _mealEntity.brands ?? "";
    // MealEntity.code is dual-purpose: it carries a real product barcode for
    // OFF / FDC scans, but for custom meals MealEntity.empty() seeds it with
    // an internal UUID that the user should never see in the Barcode input.
    // Only show codes that actually look like a retail barcode (8–14 digits);
    // anything else means there isn't a user-visible barcode yet.
    final existingCode = _mealEntity.code;
    _barcodeTextController.text =
        (existingCode != null && isBarcodeFormatValid(existingCode))
        ? existingCode
        : "";
    _mealQuantityTextController.text =
        _mealEntity.mealQuantity?.withDotDecimal() ?? "";
    _servingQuantityTextController.text = _mealEntity.servingQuantity
        .toStringOrEmpty();
    // Seed the energy field in the user's currently-selected unit (#177
    // follow-up). Storage stays kcal — we only translate at the edges.
    final usesKjOnLoad = Provider.of<EnergyUnitProvider>(
      context,
      listen: false,
    ).usesKilojoules;
    _kcalTextController.text = _formatStoredKcalForDisplay(
      _mealEntity.nutriments.energyKcal100,
      usesKjOnLoad,
    );
    _lastRenderedUsesKj = usesKjOnLoad;
    _carbsTextController.text = _mealEntity.nutriments.carbohydrates100
        .toStringOrEmpty();
    _fatTextController.text = _mealEntity.nutriments.fat100.toStringOrEmpty();
    _proteinTextController.text = _mealEntity.nutriments.proteins100
        .toStringOrEmpty();
    _originalMicros = {
      _fiberTextController: _mealEntity.nutriments.fiber100,
      _saturatedFatTextController: _mealEntity.nutriments.saturatedFat100,
      _sugarsTextController: _mealEntity.nutriments.sugars100,
      _sodiumTextController: _mealEntity.nutriments.sodium100,
      _calciumTextController: _mealEntity.nutriments.calcium100,
      _ironTextController: _mealEntity.nutriments.iron100,
      _potassiumTextController: _mealEntity.nutriments.potassium100,
      _magnesiumTextController: _mealEntity.nutriments.magnesium100,
      _vitaminDTextController: _mealEntity.nutriments.vitaminD100,
      _vitaminB12TextController: _mealEntity.nutriments.vitaminB12100,
    };
    _localImagePath = _mealEntity.localImagePath;
    selectedUnit = _mealEntity.isLiquid ? 'ml' : 'g';
    _setPreset(100);
    _mealQuantityTextController.text = _displayAmount(
      _mealQuantityTextController.text,
    );
    _servingQuantityTextController.text = _displayAmount(
      _servingQuantityTextController.text,
    );
    final prefs = FoodEntryPreferences.current;
    _originalPortions = {
      if (prefs != null)
        for (final entry in prefs.customPortions(_mealEntity).entries)
          entry.key: (
            amount: entry.value,
            unit:
                prefs.customPortionUnit(_mealEntity, entry.key) ?? selectedUnit,
          ),
    };
    _portions = {..._originalPortions};
    _refreshMicros();
  }

  @override
  void dispose() {
    _nameTextController.dispose();
    _brandsTextController.dispose();
    _barcodeTextController.dispose();
    _mealQuantityTextController.dispose();
    _servingQuantityTextController.dispose();
    _baseQuantityTextController.dispose();
    _kcalTextController.dispose();
    _carbsTextController.dispose();
    _fatTextController.dispose();
    _proteinTextController.dispose();
    for (final controller in _originalMicros.keys) {
      controller.dispose();
    }
    // Do not close _editMealBloc here if provided as a singleton by locator.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Watch the energy-unit provider so the form reacts when the user
    // flips between kcal and kJ in Settings while this screen is open.
    final usesKj = context.watch<EnergyUnitProvider>().usesKilojoules;
    _maybeReinterpretKcalField(usesKj);
    final toolbarHeight = MediaQuery.textScalerOf(
      context,
    ).scale(kToolbarHeight);
    return AmbientCanvas(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          flexibleSpace: const GlassSurface(
            intensity: GlassIntensity.subtle,
            showShadow: false,
            borderRadius: BorderRadius.zero,
            child: SizedBox.expand(),
          ),
          surfaceTintColor: Colors.transparent,
          toolbarHeight: toolbarHeight,
          title: Text(
            S.of(context).editMealLabel,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Dimens.spacing16,
                0,
                Dimens.spacing16,
                0,
              ),
              child: Semantics(
                identifier: 'edit-meal-save',
                child: FilledButton(
                  onPressed: () => _onSavePressed(_usesImperialUnits),
                  style: FilledButton.styleFrom(
                    shape: const RoundedRectangleBorder(
                      borderRadius: Dimens.borderRadiusM,
                    ),
                  ),
                  child: Text(S.of(context).buttonSaveLabel),
                ),
              ),
            ),
          ],
        ),
        body: BlocBuilder<EditMealBloc, EditMealState>(
          bloc: _editMealBloc,
          builder: (BuildContext context, EditMealState state) {
            if (state is EditMealLoadingState) {
              return _getLoadingContent();
            } else if (state is EditMealLoadedState) {
              if (!_formModeHydrated) {
                _formMode = state.formMode;
                _formModeHydrated = true;
              }
              return _getLoadedContent(usesKj);
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  /// Re-interpret whatever the user has typed in the energy field when
  /// the active energy unit changes mid-edit. The current text is
  /// interpreted as the previously-rendered unit, converted to the new
  /// unit, and written back so the displayed quantity matches the new
  /// unit suffix. We round to one decimal place to keep the field tidy.
  void _maybeReinterpretKcalField(bool usesKj) {
    if (_lastRenderedUsesKj == null || _lastRenderedUsesKj == usesKj) {
      _lastRenderedUsesKj = usesKj;
      return;
    }
    final current = double.tryParse(_kcalTextController.text);
    if (current != null) {
      final converted = usesKj
          ? UnitCalc.kcalToKj(current)
          : UnitCalc.kjToKcal(current);
      _kcalTextController.text = double.parse(
        converted.toStringAsFixed(1),
      ).toStringOrEmpty();
    }
    _lastRenderedUsesKj = usesKj;
  }

  /// Convert a stored kcal value into the string the user should see in
  /// the energy field, given the active unit. One decimal place is
  /// plenty for an input field; saving rounds back to kcal anyway.
  String _formatStoredKcalForDisplay(double? storedKcal, bool usesKj) {
    if (storedKcal == null) return "";
    final display = usesKj ? UnitCalc.kcalToKj(storedKcal) : storedKcal;
    return double.parse(display.toStringAsFixed(1)).toStringOrEmpty();
  }

  Widget _getLoadingContent() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _getLoadedContent(bool usesKj) {
    final s = S.of(context);
    final simple = _formMode == CustomMealFormMode.simple;
    final massUnit = _massUnitSuffix(context);
    final energyUnit = usesKj ? s.kjLabel : s.kcalLabel;
    final reference = _isTotal
        ? _mealQuantityTextController.text
        : _baseQuantityTextController.text;
    final helper = s.mealNutrientsPerQtyLabel(
      reference.isEmpty && !_isTotal ? _displayAmount('100') : reference,
      massUnit,
    );
    final core = [
      (_kcalTextController, s.mealEnergyLabel, energyUnit),
      (_carbsTextController, s.mealCarbsLabel, s.gramUnit),
      (_fatTextController, s.mealFatLabel, s.gramUnit),
      (_proteinTextController, s.mealProteinLabel, s.gramUnit),
    ];
    Widget section(List<Widget> children) => AppCard(
      variant: AppCardVariant.outlined,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: children,
      ),
    );
    final topInset =
        MediaQuery.paddingOf(context).top +
        MediaQuery.textScalerOf(context).scale(kToolbarHeight) +
        12;
    final bottomInset = MediaQuery.paddingOf(context).bottom + 16;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, topInset, 16, bottomInset),
      children: [
        if (_mealEntity.source == MealSourceEntity.custom) ...[
          Semantics(
            identifier: 'edit-meal-mode-toggle',
            container: true,
            child: SegmentedButton<CustomMealFormMode>(
              segments: [
                ButtonSegment(
                  value: CustomMealFormMode.simple,
                  label: Text(s.customMealFormSimple),
                ),
                ButtonSegment(
                  value: CustomMealFormMode.advanced,
                  label: Text(s.customMealFormAdvanced),
                ),
              ],
              selected: {_formMode},
              onSelectionChanged: (selection) {
                setState(() {
                  _formMode = selection.single;
                  if (_formMode == CustomMealFormMode.simple && _isTotal) {
                    _presetBasis = null;
                    _baseQuantityTextController.text =
                        _mealQuantityTextController.text;
                    _isTotal = false;
                    _refreshMicros();
                  }
                });
                _editMealBloc.setFormMode(_formMode);
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        section([
          Row(
            children: [
              if (_mealEntity.source == MealSourceEntity.custom)
                Flexible(
                  child: UserImagePickerTile(
                    kind: UserImageKind.meal,
                    imagePath: _localImagePath,
                    onPickFromGallery: () =>
                        _onPickMealImage(ImageSource.gallery),
                    onTakePhoto: () => _onPickMealImage(ImageSource.camera),
                    onRemove: _onRemoveMealImage,
                  ),
                )
              else
                Flexible(child: _buildRemoteMealImage()),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Column(
                  spacing: 8,
                  children: [
                    TextFormField(
                      controller: _nameTextController,
                      decoration: InputDecoration(labelText: s.mealNameLabel),
                    ),
                    TextFormField(
                      controller: _brandsTextController,
                      decoration: InputDecoration(labelText: s.mealBrandsLabel),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!simple)
            Semantics(
              identifier: 'edit-meal-barcode-input',
              container: true,
              child: TextFormField(
                controller: _barcodeTextController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: s.customMealBarcodeLabel,
                  hintText: s.customMealBarcodeHint,
                  suffixIcon: Semantics(
                    identifier: 'edit-meal-barcode-scan',
                    container: true,
                    child: IconButton(
                      tooltip: s.customMealBarcodeScanButton,
                      icon: const Icon(Icons.barcode_reader),
                      onPressed: _scanBarcodeIntoField,
                    ),
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        section([
          Semantics(
            identifier: 'edit-meal-unit-selector',
            container: true,
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'g',
                  label: Text(_usesImperialUnits ? s.ozUnit : s.gramUnit),
                ),
                ButtonSegment(
                  value: 'ml',
                  label: Text(
                    _usesImperialUnits ? s.flOzUnit : s.milliliterUnit,
                  ),
                ),
              ],
              selected: {selectedUnit},
              onSelectionChanged: (selection) => setState(() {
                selectedUnit = selection.single;
                if (_presetBasis != null) _setPreset(_presetBasis!);
                _refreshMicros();
              }),
            ),
          ),
          Semantics(
            identifier: 'edit-meal-base-quantity',
            container: true,
            child: _numberField(
              _baseQuantityTextController,
              s.baseQuantityLabel,
              massUnit,
              onChange: () {
                _presetBasis = null;
                _isTotal = false;
                _refreshMicros();
              },
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final amount in [100, 30, 50])
                Semantics(
                  identifier: 'edit-meal-base-preset-$amount',
                  container: true,
                  child: ChoiceChip(
                    label: Text(
                      '${_displayAmount(amount.toString())} $massUnit',
                    ),
                    selected:
                        !_isTotal && double.tryParse(_basisText) == amount,
                    onSelected: (_) => setState(() {
                      _isTotal = false;
                      _setPreset(amount.toDouble());
                      _refreshMicros();
                    }),
                  ),
                ),
            ],
          ),
          if (simple) Text(s.customMealFormSimpleHelp),
          if (!simple) ...[
            _numberField(
              _mealQuantityTextController,
              s.mealSizeLabel,
              massUnit,
              onChange: _refreshMicros,
            ),
            _numberField(
              _servingQuantityTextController,
              s.servingSizeLabelMetric,
              massUnit,
            ),
            Semantics(
              identifier: 'edit-meal-nutrients-mode',
              container: true,
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(
                      s.mealNutrientsPerQtyLabel(
                        _baseQuantityTextController.text,
                        massUnit,
                      ),
                    ),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(s.mealNutrientsTotalLabel),
                  ),
                ],
                selected: {_isTotal},
                onSelectionChanged: (selection) => setState(() {
                  _isTotal = selection.single;
                  _refreshMicros();
                }),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        section([
          LayoutBuilder(
            builder: (context, constraints) {
              final largeText = MediaQuery.textScalerOf(context).scale(16) > 23;
              final width = largeText || constraints.maxWidth < 250
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (controller, label, unit) in core)
                    SizedBox(
                      width: width,
                      child: _numberField(
                        controller,
                        label,
                        unit,
                        helper: helper,
                      ),
                    ),
                ],
              );
            },
          ),
          _normalizedPreview(core),
        ]),
        if (!simple) ...[
          const SizedBox(height: 12),
          section([
            EditMealPortions(
              portions: _portions,
              builtIn: _builtInPortions,
              unit: selectedUnit,
              onChanged: () => setState(() {}),
            ),
          ]),
          const SizedBox(height: 12),
          section([
            Semantics(
              identifier: 'edit-meal-micronutrients',
              container: true,
              child: ExpansionTile(
                title: Text(s.micronutrientsLabel),
                children: [
                  _buildMicroField(
                    _fiberTextController,
                    s.fiberLabel,
                    'g',
                    helper,
                  ),
                  _buildMicroField(
                    _saturatedFatTextController,
                    s.saturatedFatLabel,
                    'g',
                    helper,
                  ),
                  _buildMicroField(
                    _sugarsTextController,
                    s.sugarLabel,
                    'g',
                    helper,
                  ),
                  _buildMicroField(
                    _sodiumTextController,
                    s.sodiumLabel,
                    'mg',
                    helper,
                  ),
                  _buildMicroField(
                    _calciumTextController,
                    s.calciumLabel,
                    'mg',
                    helper,
                  ),
                  _buildMicroField(
                    _ironTextController,
                    s.ironLabel,
                    'mg',
                    helper,
                  ),
                  _buildMicroField(
                    _potassiumTextController,
                    s.potassiumLabel,
                    'mg',
                    helper,
                  ),
                  _buildMicroField(
                    _magnesiumTextController,
                    s.magnesiumLabel,
                    'mg',
                    helper,
                  ),
                  _buildMicroField(
                    _vitaminDTextController,
                    s.vitaminDLabel,
                    'µg',
                    helper,
                  ),
                  _buildMicroField(
                    _vitaminB12TextController,
                    s.vitaminB12Label,
                    'µg',
                    helper,
                  ),
                ],
              ),
            ),
          ]),
        ],
        if (!_editOnly && !_returnTemplate) ...[
          const SizedBox(height: 16),
          _SaveForLaterField(
            value: _saveForLater,
            onChanged: (value) => setState(() => _saveForLater = value),
          ),
        ],
      ],
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    String unit, {
    String? helper,
    VoidCallback? onChange,
  }) => TextFormField(
    controller: controller,
    inputFormatters: CustomTextInputFormatter.doubleOnly(),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(
      labelText: label,
      suffixText: unit,
      helperText: helper,
      border: const OutlineInputBorder(),
    ),
    onChanged: (_) => setState(() {
      onChange?.call();
    }),
  );

  Widget _normalizedPreview(
    List<(TextEditingController, String, String)> fields,
  ) {
    final s = S.of(context);
    final amount = double.tryParse(_basisText);
    final valid = amount != null && amount.isFinite && amount > 0;
    final factor = factorTo100gFromBase(_basisText);
    final metricUnit = selectedUnit == 'ml' ? s.milliliterUnit : s.gramUnit;
    final theme = Theme.of(context);
    final palette = theme.brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final accent = theme.colorScheme.primary;
    final highlighted = valid && factor != 1;
    return Semantics(
      identifier: 'edit-meal-normalized-preview',
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: highlighted
              ? accent.withValues(alpha: 0.12)
              : palette.surfaceSubtle,
          borderRadius: Dimens.borderRadiusL,
          border: highlighted
              ? Border.all(color: accent.withValues(alpha: 0.35))
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                '${s.loggingNutritionPer100(metricUnit)}${highlighted ? "  ×${factor.toStringAsFixed(2)}" : ""}',
                style: theme.textTheme.titleSmall,
              ),
              if (valid)
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    for (final (controller, label, unit) in fields)
                      Text(
                        '$label ${((double.tryParse(controller.text) ?? 0) * factor).toStringAsFixed(1)} $unit',
                        style: const TextStyle(fontFeatures: kTabularFigures),
                      ),
                  ],
                )
              else
                Text(s.labelScanValuesError),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMicroField(
    TextEditingController controller,
    String label,
    String unit,
    String? helperText,
  ) {
    return TextFormField(
      onChanged: (_) => _editedMicros.add(controller),
      controller: controller,
      inputFormatters: CustomTextInputFormatter.doubleOnly(),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        helperText: helperText,
        border: const OutlineInputBorder(borderRadius: Dimens.borderRadiusM),
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    );
  }

  /// Returns "0" for empty / whitespace-only text, otherwise the original
  /// string. Used on the Simple-mode save path so a blank macro field is
  /// stored as an explicit 0 — see the surrounding comment at the call
  /// site for why "empty means zero" is the right default in Simple mode.
  String _simpleFieldOrZero(String text) {
    return text.trim().isEmpty ? '0' : text;
  }

  void _setPreset(double amount) {
    _presetBasis = amount;
    _baseQuantityTextController.text = _displayAmount(
      amount.toInt().toString(),
    );
  }

  String _metricAmount(String value) => _usesImperialUnits && value.isNotEmpty
      ? _convertToMetric(value, selectedUnit)
      : value;
  String _displayAmount(String value) => _usesImperialUnits && value.isNotEmpty
      ? _convertToImperial(value, selectedUnit)
      : value;

  String get _basisText {
    if (_isTotal) return _metricAmount(_mealQuantityTextController.text);
    if (_presetBasis != null) return _presetBasis.toString();
    final text = _baseQuantityTextController.text.trim();
    return text.isEmpty ? '100' : _metricAmount(text);
  }

  void _refreshMicros() {
    final factor = factorTo100gFromBase(_basisText);
    for (final entry in _originalMicros.entries) {
      if (!_editedMicros.contains(entry.key)) {
        entry.key.text = entry.value == null
            ? ''
            : (entry.value! / factor).toString();
      }
    }
  }

  String _massUnitSuffix(BuildContext context) {
    final s = S.of(context);
    if (selectedUnit == 'ml') {
      return _usesImperialUnits ? s.flOzUnit : s.milliliterUnit;
    }
    return _usesImperialUnits ? s.ozUnit : s.gramUnit;
  }

  /// Set while a save runs, so a second tap on Save before the first one has
  /// navigated away does nothing. A second run would build the meal again
  /// from the same pre-edit [_mealEntity]: after a barcode clear that is a
  /// fresh internal id matching no entry, and the library got a copy.
  bool _saving = false;

  Future<void> _onSavePressed(bool usesImperialUnits) async {
    if (_saving) return;
    _saving = true;
    try {
      await _save(usesImperialUnits);
    } finally {
      _saving = false;
    }
  }

  Future<void> _save(bool usesImperialUnits) async {
    try {
      // Validate meal name: non-empty and contains at least one letter (#211, #214)
      if (!FoodNameValidator.isValid(_nameTextController.text)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.of(context).mealNameValidationError)),
        );
        return;
      }

      // Validate barcode shape if the user typed or scanned one (#167).
      // Empty is fine — the field is optional. 8-14 digits required;
      // EAN-13 check digit must verify for codes of that exact length.
      final rawBarcode = _barcodeTextController.text.trim();
      if (rawBarcode.isNotEmpty) {
        if (!isBarcodeFormatValid(rawBarcode)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(S.of(context).customMealBarcodeInvalid)),
          );
          return;
        }
        if (!isEan13CheckDigitValid(rawBarcode)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(S.of(context).barcodeInvalidEan13CheckDigit),
            ),
          );
          return;
        }
      }

      final simple = _formMode == CustomMealFormMode.simple;
      final baseText = _basisText;
      final basis = double.tryParse(baseText);
      final energy = double.tryParse(_kcalTextController.text);
      final kcal =
          energy != null && context.read<EnergyUnitProvider>().usesKilojoules
          ? UnitCalc.kjToKcal(energy)
          : energy;
      final macros = [
        _carbsTextController,
        _fatTextController,
        _proteinTextController,
      ];
      final values = macros.map((c) => double.tryParse(c.text) ?? 0.0).toList();
      final edited = [
        _kcalTextController,
        ...macros,
        ..._editedMicros,
        _mealQuantityTextController,
        _servingQuantityTextController,
      ];
      if (basis == null ||
          !basis.isFinite ||
          basis <= 0 ||
          edited.any(
            (c) =>
                c.text.isNotEmpty &&
                !(double.tryParse(c.text)?.isFinite ?? false),
          ) ||
          edited.any((c) => (double.tryParse(c.text) ?? 0) < 0) ||
          values.any((v) => v > basis) ||
          values.reduce((a, b) => a + b) > basis * 1.05 ||
          (kcal ?? 0) > basis * 9) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.of(context).labelScanValuesError)),
        );
        return;
      }
      if (!simple && kcal != null && macros.every((c) => c.text.isNotEmpty)) {
        final expected = 4 * values[0] + 9 * values[1] + 4 * values[2];
        if ((kcal - expected).abs() > 0.05 * math.max(kcal, expected)) {
          final confirmed = await _showAtwaterWarningDialog();
          if (!mounted || confirmed != true) return;
        }
      }
      String core(String text) => simple ? _simpleFieldOrZero(text) : text;
      String? micro(TextEditingController c) =>
          _editedMicros.contains(c) ? c.text : null;
      final serving = _metricAmount(_servingQuantityTextController.text);
      final newMealEntity = _editMealBloc
          .createNewMealEntity(
            _mealEntity,
            _nameTextController.text,
            _brandsTextController.text,
            _metricAmount(_mealQuantityTextController.text),
            serving.isEmpty && (basis != 100 || simple) ? baseText : serving,
            baseText,
            selectedUnit,
            core(kcal?.toString() ?? ''),
            core(macros[0].text),
            core(macros[1].text),
            core(macros[2].text),
            fiberText: micro(_fiberTextController),
            saturatedFatText: micro(_saturatedFatTextController),
            sugarsText: micro(_sugarsTextController),
            sodiumText: micro(_sodiumTextController),
            calciumText: micro(_calciumTextController),
            ironText: micro(_ironTextController),
            potassiumText: micro(_potassiumTextController),
            magnesiumText: micro(_magnesiumTextController),
            vitaminDText: micro(_vitaminDTextController),
            vitaminB12Text: micro(_vitaminB12TextController),
            barcodeOverride: rawBarcode,
            localImagePathOverride: _localImagePath,
            clearLocalImagePath: _localImageCleared && _localImagePath == null,
          )
          .withPortions(_builtInPortions);

      // Persist custom meal template (#267). Skipped for one-off entries
      // (#249) when the user has turned off "Save for next time" — the
      // intake itself is still logged below, but no template is kept.
      final shouldPersistTemplate =
          _editOnly || _returnTemplate || _saveForLater;
      if (newMealEntity.source == MealSourceEntity.custom &&
          shouldPersistTemplate) {
        await _editMealBloc.saveCustomMeal(
          newMealEntity,
          previous: _mealEntity,
        );
      }

      if (shouldPersistTemplate) await _savePortions(newMealEntity);
      final result = newMealEntity.withPortions([
        ...newMealEntity.portions,
        for (final entry in _portions.entries)
          MealPortionEntity(
            label: entry.key,
            gramWeight: entry.value.amount,
            localized: true,
          ),
      ]);
      if (!mounted) return;
      if (_returnTemplate) {
        Navigator.of(context).pop(result);
      } else if (_editOnly) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil(
          NavigationOptions.mealDetailRoute,
          namedRouteOrFirst(NavigationOptions.addMealRoute),
          arguments: MealDetailScreenArguments(
            result,
            _intakeTypeEntity,
            _day,
            usesImperialUnits,
            logTray: _logTray,
          ),
        );
      }
    } catch (exception, stacktrace) {
      log.warning("Error while creating new meal entity");
      Sentry.captureException(exception, stackTrace: stacktrace);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(S.of(context).errorMealSave)));
    }
  }

  /// Push a lightweight `MobileScanner` page that returns the first product
  /// barcode it sees, then drop the value into the barcode TextField. The
  /// scan-time validator on the field handles bad codes (8–14 digits,
  /// EAN-13 check digit) — we don't double-validate here so the user can
  /// see and edit the raw scanned value before saving.
  Future<void> _scanBarcodeIntoField() async {
    log.fine('Opening edit-meal barcode scanner');
    final navigator = Navigator.of(context);
    final result = await navigator.push<String?>(
      MaterialPageRoute(builder: (_) => const _EditMealBarcodeScanPage()),
    );
    log.fine('Edit-meal barcode scanner returned: $result');
    if (result == null) return;
    if (!mounted) return;
    setState(() {
      _barcodeTextController.text = result;
    });
    log.fine(
      'Barcode text controller after set: ${_barcodeTextController.text}',
    );
  }

  Widget _buildRemoteMealImage() {
    return ClipOval(
      child: CachedNetworkImage(
        cacheManager: locator<CacheManager>(),
        width: 120,
        height: 120,
        placeholder: (context, string) => const DefaultMealImage(),
        errorWidget: (context, exception, stacktrace) =>
            const DefaultMealImage(),
        fit: BoxFit.cover,
        imageUrl: _mealEntity.mainImageUrl ?? "",
      ),
    );
  }

  Future<void> _onPickMealImage(ImageSource source) async {
    // For custom meals the entity's `code` is a stable UUID seeded at
    // MealEntity.empty() time; we use it as the photo's filename so a
    // re-edit of the same meal lands at the same on-disk slug. If the
    // user has typed a real barcode into the code field, fall back to
    // the entity's original code rather than the in-progress text — the
    // photo identity is the meal, not the barcode.
    final ownerId = _mealEntity.code;
    if (ownerId == null) return;
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source);
      if (picked == null) return;
      final relative = await UserImageStorage.importFrom(
        kind: UserImageKind.meal,
        ownerId: ownerId,
        sourcePath: picked.path,
      );
      // Bust the in-memory Image.file cache so the new picture shows up
      // immediately instead of redrawing previous bytes for this path.
      FileImage(File(await UserImageStorage.absolutePath(relative))).evict();
      if (!mounted) return;
      setState(() {
        _localImagePath = relative;
        _localImageCleared = false;
      });
    } catch (e, st) {
      // Pick / encode failure is rare; surfacing a SnackBar from inside
      // the picker flow felt noisier than the failure deserves. The user
      // can simply tap the picker again.
      log.warning('Failed to pick meal image', e, st);
    }
  }

  Future<void> _onRemoveMealImage() async {
    final current = _localImagePath;
    if (current == null) return;
    await UserImageStorage.delete(current);
    if (!mounted) return;
    setState(() {
      _localImagePath = null;
      _localImageCleared = true;
    });
  }

  Future<bool?> _showAtwaterWarningDialog() {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(S.of(dialogContext).inconsistentNutritionWarningTitle),
          content: Text(S.of(dialogContext).inconsistentNutritionWarningBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(S.of(dialogContext).inconsistentNutritionWarningEdit),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                S.of(dialogContext).inconsistentNutritionWarningSaveAnyway,
              ),
            ),
          ],
        );
      },
    );
  }

  List<MealPortionEntity> get _builtInPortions => _mealEntity.portions
      .where((p) => _originalPortions[p.label]?.amount != p.gramWeight)
      .toList();

  Future<void> _savePortions(MealEntity updated) async {
    final prefs = FoodEntryPreferences.current;
    if (prefs == null) return;
    final moved =
        updated.code != _mealEntity.code ||
        updated.isLiquid != _mealEntity.isLiquid ||
        (updated.code == null &&
            (updated.name != _mealEntity.name ||
                updated.brands != _mealEntity.brands));
    for (final entry in _portions.entries) {
      if (moved || entry.value != _originalPortions[entry.key]) {
        await prefs.savePortion(
          updated,
          entry.key,
          entry.value.amount,
          unit: entry.value.unit,
        );
      }
    }
    for (final name in _originalPortions.keys) {
      if (moved || !_portions.containsKey(name)) {
        await prefs.deletePortion(_mealEntity, name);
      }
    }
  }

  String _convertToImperial(String value, String unit) {
    final double quantityValue = double.tryParse(value) ?? 0.0;
    switch (unit) {
      case 'g':
        return (UnitCalc.gToOz(quantityValue)).toStringAsFixed(2);
      case 'ml':
        return (UnitCalc.mlToFlOz(quantityValue)).toStringAsFixed(2);
      default:
        return value;
    }
  }

  String _convertToMetric(String value, String unit) {
    final double quantityValue = double.tryParse(value) ?? 0.0;
    switch (unit) {
      case 'g':
        return UnitCalc.ozToG(quantityValue).toString();
      case 'ml':
        return UnitCalc.flOzToMl(quantityValue).toString();
      default:
        return value;
    }
  }
}

class EditMealScreenArguments {
  final DateTime day;
  final MealEntity mealEntity;
  final IntakeTypeEntity intakeTypeEntity;
  final bool usesImperialUnits;
  final bool editOnly;
  final String? templateName;

  /// The add-food screen's "To log" list, handed on to the detail screen a
  /// new food opens in so that it adds there instead of logging.
  final LogTray? logTray;

  EditMealScreenArguments(
    this.day,
    this.mealEntity,
    this.intakeTypeEntity,
    this.usesImperialUnits, {
    this.editOnly = false,
    this.templateName,
    this.logTray,
  });
}

/// "Save for next time" toggle shown on the create-and-log path (#249).
/// Defaults to off: the intake is logged today, and the user opts in here
/// to also keep the meal as a reusable template in the custom-meal list.
/// Leaving it off is the right call for one-off entries like a friend's
/// homemade dish or a restaurant meal that won't come back round.
class _SaveForLaterField extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SaveForLaterField({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    return AppCard(
      color: palette.surfaceMuted,
      onTap: () => onChanged(!value),
      padding: const EdgeInsets.fromLTRB(
        Dimens.spacing8,
        Dimens.spacing12,
        Dimens.spacing16,
        Dimens.spacing12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            identifier: 'edit-meal-save-for-later',
            child: Checkbox(
              value: value,
              onChanged: (newValue) => onChanged(newValue ?? false),
            ),
          ),
          const SizedBox(width: Dimens.spacing4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: Dimens.spacing12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.recipeSaveForLaterLabel,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: Dimens.spacing4),
                  Text(
                    s.recipeSaveForLaterDescription,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Minimal camera page used by [_EditMealScreenState._scanBarcodeIntoField].
/// Pops itself with the first product barcode it detects, or returns null
/// when the user taps the back button. We keep this private to the edit-meal
/// flow rather than reusing the full ScannerScreen because that screen runs
/// its own lookup-and-route logic that wouldn't fit a "give me the raw
/// string" use case.
class _EditMealBarcodeScanPage extends StatefulWidget {
  const _EditMealBarcodeScanPage();

  @override
  State<_EditMealBarcodeScanPage> createState() =>
      _EditMealBarcodeScanPageState();
}

class _EditMealBarcodeScanPageState extends State<_EditMealBarcodeScanPage>
    with WidgetsBindingObserver {
  static final _log = Logger('EditMealBarcodeScan');
  final MobileScannerController _controller = MobileScannerController();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        unawaited(_controller.stop());
      case AppLifecycleState.resumed:
        unawaited(_controller.start());
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _onDetect(BarcodeCapture capture) {
    _log.fine(
      'onDetect: ${capture.barcodes.length} barcodes; '
      'types=${capture.barcodes.map((b) => b.type.name).toList()}; '
      'rawValues=${capture.barcodes.map((b) => b.rawValue).toList()}',
    );
    if (_done) return;
    for (final b in capture.barcodes) {
      // Accept any non-null raw value. ML Kit's type classifier is reliable
      // for QR / data-matrix but sometimes labels a valid retail barcode as
      // `BarcodeType.unknown` depending on print quality and camera angle —
      // filtering strictly by `BarcodeType.product` was silently dropping
      // those. The save-time validator on the edit-meal screen does the
      // real "is this a valid barcode" check.
      final raw = b.rawValue;
      if (raw != null && raw.isNotEmpty) {
        _log.fine('Popping with rawValue=$raw (type=${b.type.name})');
        _done = true;
        Navigator.of(context).pop(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(S.of(context).customMealBarcodeScanButton)),
      body: MobileScanner(controller: _controller, onDetect: _onDetect),
    );
  }
}
