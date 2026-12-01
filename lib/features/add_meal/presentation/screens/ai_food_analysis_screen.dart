import 'package:opennutritracker/features/meal_detail/util/food_entry_preferences.dart';
import 'package:opennutritracker/features/meal_detail/util/meal_quantity_converter.dart';
import 'package:opennutritracker/features/meal_detail/util/portion_display.dart';
import 'package:opennutritracker/features/add_meal/util/portion_unit.dart';
import 'package:opennutritracker/features/add_meal/presentation/voice/voice_input_button.dart';
import 'package:opennutritracker/core/presentation/widgets/meal_type_selector.dart';
import 'package:opennutritracker/core/presentation/widgets/food_quantity_dialog.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:opennutritracker/core/presentation/widgets/ambient_canvas.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:opennutritracker/core/domain/entity/recipe_ingredient_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/presentation/widgets/app_modal_sheet.dart';
import 'package:opennutritracker/core/utils/ai_credential_storage.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/add_meal/data/ai_food_analysis_api.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/ai_food_draft.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/nutrition_label_draft.dart';
import 'package:opennutritracker/features/add_meal/domain/meal_photo_interpreter.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/run_ai_endpoint_probe_usecase.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/search_products_usecase.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_screen.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';
import 'package:opennutritracker/features/add_meal/presentation/log_tray.dart';
import 'package:opennutritracker/features/add_meal/presentation/screens/bulk_add_screen.dart';
import 'package:opennutritracker/features/add_meal/util/meal_photo_encoder.dart';
import 'package:opennutritracker/features/edit_meal/presentation/bloc/edit_meal_bloc.dart';
import 'package:opennutritracker/features/recipes/presentation/screens/recipe_builder_screen.dart';
import 'package:opennutritracker/features/settings/presentation/widgets/ai_assist_dialog.dart';
import 'package:opennutritracker/generated/l10n.dart';

class AiFoodAnalysisScreen extends StatefulWidget {
  final Future<List<AiFoodDraft>> Function(String, MealPhoto?, AiSelection)?
  reader;
  final Future<List<MealEntity>> Function(String)? search;
  final Future<MealPhoto?> Function(ImageSource, AiSelection?)? photoPicker;
  final Future<void> Function(MealEntity)? onSaveCustom;

  const AiFoodAnalysisScreen({
    super.key,
    this.reader,
    this.search,
    this.photoPicker,
    this.onSaveCustom,
  });

  @override
  State<AiFoodAnalysisScreen> createState() => _AiFoodAnalysisScreenState();
}

class _AiFoodAnalysisScreenState extends State<AiFoodAnalysisScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _rows = <_FoodRow>[];
  late BulkAddScreenArguments _args;
  late IntakeTypeEntity _type;
  final _voice = GlobalKey<VoiceInputButtonState>();
  bool _initialized = false;
  bool _busy = false;
  bool _adding = false;
  bool _photoMode = false;
  Uint8List? _image;
  MealPhoto? _photo;
  String? _error;
  AiAssistSummary? _summary;
  String? _model;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _args =
        ModalRoute.of(context)!.settings.arguments as BulkAddScreenArguments;
    _type = _args.intakeTypeEntity;
    _text.text = _args.initialText ?? '';
    _photoMode = _args.startWithPhoto;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _refreshConfiguration();
      if (!mounted) return;
      if (_photoMode) {
        await _pickPhoto();
      } else if (_text.text.trim().isNotEmpty) {
        await _analyze();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _text.dispose();
    for (final row in _rows) {
      row.amount.dispose();
    }
    super.dispose();
  }

  Future<void> _refreshConfiguration() async {
    final storage = locator<AiCredentialStorage>();
    final summary = await storage.readSummary();
    final model = await storage.readModel();
    if (mounted) {
      setState(() {
        _summary = summary;
        _model = model;
      });
    }
  }

  Future<void> _configure() async {
    await AiAssistDialog.show(
      context,
      locator<AiCredentialStorage>(),
      probeRunner: locator.isRegistered<AiEndpointProbeRunner>()
          ? locator<AiEndpointProbeRunner>()
          : null,
    );
    await _refreshConfiguration();
    if (mounted) setState(() => _error = null);
  }

  Future<void> _pickPhoto() async {
    if (_busy) return;
    final s = S.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AppModalSheet(
        identifier: 'ai-food-photo-source',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.aiFoodPhotoTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Semantics(
              identifier: 'ai-food-camera',
              child: ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(s.mealImageTakePhoto),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ),
            Semantics(
              identifier: 'ai-food-gallery',
              child: ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(s.mealImagePickFromGallery),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _busy = true);
    MealPhoto? photo;
    try {
      final selection = await locator<AiCredentialStorage>().readSelection();
      if (widget.photoPicker != null) {
        photo = await widget.photoPicker!(source, selection);
      } else {
        final picked = await ImagePicker().pickImage(source: source);
        if (picked == null) return;
        photo = await MealPhotoEncoder.encodeAndDiscardSource(
          picked.path,
          format: MealPhotoFormat.forProvider(
            selection?.provider ?? AiProvider.ownServer,
          ),
        );
        if (photo == null) throw const FormatException('Unreadable photo');
      }
      if (!mounted || photo == null) return;
      setState(() {
        _image = photo!.bytes;
        _photo = photo;
        _photoMode = true;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = s.labelScanReadError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted && photo != null) await _analyze(photo: photo);
  }

  Future<void> _analyze({MealPhoto? photo}) async {
    _voice.currentState?.cancel();
    if (_photoMode) photo ??= _photo;
    if (_busy || (photo == null && _text.text.trim().isEmpty)) return;
    final selection = await locator<AiCredentialStorage>().readSelection();
    if (!mounted) return;
    if (selection == null) {
      await _refreshConfiguration();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final drafts = widget.reader != null
          ? await widget.reader!(_text.text.trim(), photo, selection)
          : await AiFoodAnalysisApi(locator<http.Client>()).analyze(
              selection: selection,
              text: _text.text.trim(),
              photo: photo,
            );
      final rows = <_FoodRow>[];
      for (final draft in drafts) {
        List<MealEntity> matches = const [];
        try {
          matches = widget.search != null
              ? await widget.search!(draft.meal.name!)
              : (await locator<SearchProductsUseCase>().searchFDCFoodByString(
                  draft.meal.name!,
                  forResolution: true,
                )).meals;
        } catch (_) {
          /* The estimate remains reviewable offline. */
        }
        matches = matches
            .where(
              (m) =>
                  m.isLiquid == draft.meal.isLiquid &&
                  m.nutriments.energyKcal100 != null &&
                  m.nutriments.proteins100 != null &&
                  m.nutriments.fat100 != null &&
                  m.nutriments.carbohydrates100 != null,
            )
            .toList();
        final exact = matches
            .where(
              (m) =>
                  m.name?.trim() == draft.meal.name?.trim() &&
                  (m.brands ?? '') == (draft.meal.brands ?? '') &&
                  m.nutriments.energyKcal100 != null &&
                  m.nutriments.proteins100 != null &&
                  m.nutriments.fat100 != null &&
                  m.nutriments.carbohydrates100 != null,
            )
            .firstOrNull;
        rows.add(_FoodRow(draft, exact, matches));
      }
      if (!mounted) {
        for (final row in rows) {
          row.amount.dispose();
        }
        return;
      }
      for (final row in _rows) {
        row.amount.dispose();
      }
      setState(() {
        _rows
          ..clear()
          ..addAll(rows);
        if (_rows.isEmpty) _error = S.of(context).aiFoodEmpty;
      });
    } on MealInterpreterException catch (e) {
      if (!mounted) return;
      final s = S.of(context);
      setState(
        () => _error = switch (e.failure) {
          MealInterpreterFailure.auth => s.labelScanAuthError,
          MealInterpreterFailure.billing => s.labelScanBillingError,
          MealInterpreterFailure.unsupported =>
            photo == null ? s.aiFoodModelUnsupported : s.labelScanVisionError,
          MealInterpreterFailure.insecureDestination =>
            s.aiAssistModelsInsecureLabel,
          _ => s.aiFoodRequestFailed,
        },
      );
    } catch (_) {
      if (mounted) setState(() => _error = S.of(context).aiFoodRequestFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Iterable<_FoodRow> get _checked => _rows.where((row) => row.checked);

  List<LogTrayItem>? _items() {
    if (_checked.isEmpty || _checked.any((row) => row.baseQuantity == null)) {
      setState(() => _error = S.of(context).aiFoodAmountError);
      return null;
    }
    return [
      for (final row in _checked)
        LogTrayItem(
          meal: row.meal,
          amount: row.baseQuantity!,
          unit: storedUnit(row.unit),
          selectionUnit: row.unit,
          intakeType: _type,
          amountLabel: logTrayAmountLabel(
            context,
            row.quantity!,
            row.unit,
            row.meal,
          ),
        ),
    ];
  }

  Future<void> _refine(_FoodRow row) async {
    final result = await showFoodQuantitySheet(
      context: context,
      meal: row.meal,
      day: _args.day,
      type: _type,
      usesImperialUnits: _args.usesImperialUnits,
      initialQuantity: (row.quantity ?? 0, row.unit),
      allowMealTypeChange: false,
      requireCompleteNutrition: false,
    );
    if (result == null || !mounted) return;
    setState(() {
      row.meal = result.meal;
      row.unit = result.selectionUnit ?? result.unit;
      row.setAmount(
        result.amount / convertQuantityToBaseUnit(1, row.unit, row.meal),
      );
    });
  }

  Future<void> _add() async {
    if (_adding || _busy) return;
    final items = _items();
    if (items == null) return;
    final tray = _args.logTray;
    if (tray != null) {
      tray.addAll(items);
      Navigator.pop(context);
    } else {
      setState(() => _adding = true);
      await Navigator.pushNamed(
        context,
        NavigationOptions.addMealRoute,
        arguments: AddMealScreenArguments(
          AddMealExtension.fromIntakeTypeEntity(_type),
          _args.day,
          initialItems: items,
        ),
      );
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _openIngredientMatches() async {
    if (_text.text.trim().isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        settings: RouteSettings(
          arguments: BulkAddScreenArguments(
            _type,
            _args.day,
            _args.usesImperialUnits,
            initialText: _text.text.trim(),
            logTray: _args.logTray,
            databaseMatchOnly: true,
          ),
        ),
        builder: (_) => const BulkAddScreen(),
      ),
    );
  }

  Future<void> _saveRecipe() async {
    final items = _items();
    if (items == null) return;
    await Navigator.pushNamed(
      context,
      NavigationOptions.recipeBuilderRoute,
      arguments: RecipeBuilderArguments(
        initialIngredients: [
          for (final row in _checked)
            RecipeIngredientEntity(
              snapshotMeal: recordedPortion(row.meal, row.unit),
              amount: row.quantity!,
              unit: storedUnit(row.unit),
              convertedAmountG: row.baseQuantity!,
            ),
        ],
      ),
    );
  }

  Future<void> _saveCustom(_FoodRow row) async {
    if (row.saving || row.saved) return;
    setState(() => row.saving = true);
    final bloc = widget.onSaveCustom == null ? locator<EditMealBloc>() : null;
    try {
      final meal = row.meal.source == MealSourceEntity.custom
          ? row.meal
          : NutritionLabelDraft(
              name: row.meal.name ?? '',
              brand: row.meal.brands ?? '',
              basisQuantity: 100,
              basisUnit: row.meal.isLiquid ? 'ml' : 'g',
              energy: row.meal.nutriments.energyKcal100,
              protein: row.meal.nutriments.proteins100,
              fat: row.meal.nutriments.fat100,
              carbs: row.meal.nutriments.carbohydrates100,
            ).toMeal();
      if (widget.onSaveCustom != null) {
        await widget.onSaveCustom!(meal);
      } else {
        await bloc!.saveCustomMeal(meal);
      }
      if (mounted) {
        setState(() => row.saved = true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(S.of(context).labelScanSaved)));
      }
    } catch (_) {
      if (mounted) setState(() => _error = S.of(context).labelScanSaveError);
    } finally {
      await bloc?.close();
      if (mounted) setState(() => row.saving = false);
    }
  }

  Future<void> _chooseMatch(_FoodRow row) async {
    final selected = await showModalBottomSheet<MealEntity>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AppModalSheet(
        identifier: 'ai-food-match',
        child: Semantics(
          identifier: 'ai-food-match-list',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                identifier: 'ai-food-match-estimate',
                child: ListTile(
                  title: Text(S.of(context).aiFoodEstimate),
                  subtitle: Text(row.draft.meal.name!),
                  onTap: () => Navigator.pop(context, row.draft.meal),
                ),
              ),
              for (final match in row.matches)
                Semantics(
                  identifier: 'ai-food-match-${row.matches.indexOf(match)}',
                  child: ListTile(
                    title: Text(match.name ?? ''),
                    subtitle: Text(
                      '${match.brands ?? ''} · '
                      '${EnergyDisplay.formatWithUnit(context, match.nutriments.energyKcal100 ?? 0)} / 100 ${match.mealUnit ?? 'g'}',
                    ),
                    onTap: () => Navigator.pop(context, match),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      row.replaceMeal(selected);
      row.isEstimate = identical(selected, row.draft.meal);
      row.edited = false;
      row.saved = false;
    });
  }

  Future<void> _edit(_FoodRow row) async {
    final result = await showModalBottomSheet<MealEntity>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NutritionEditor(meal: row.meal),
    );
    if (result != null && mounted) {
      setState(() {
        row.replaceMeal(result);
        row.edited = true;
        row.isEstimate = false;
        row.saved = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final connected = _summary?.enabled == true;
    final hasPhoto = _photoMode && _image != null;
    return AmbientCanvas(
      child: Scaffold(
        extendBodyBehindAppBar: true,
        extendBody: true,
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          flexibleSpace: const GlassSurface(
            intensity: GlassIntensity.subtle,
            borderRadius: BorderRadius.zero,
            showShadow: false,
            child: SizedBox.expand(),
          ),
          title: Text(
            s.aiFoodRecognitionTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            SizedBox(
              width: 100,
              child: MealTypeSelector(
                identifier: 'bulk-add-meal-type',
                value: _type,
                onChanged: _busy || _adding
                    ? null
                    : (type) => setState(() => _type = type),
              ),
            ),
            Semantics(
              identifier: 'ai-food-configure',
              child: IconButton(
                onPressed: _busy ? null : _configure,
                tooltip: s.labelScanAiSettings,
                icon: const Icon(Icons.settings_outlined),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              16,
              kToolbarHeight + 12,
              16,
              _rows.isNotEmpty ? 96 : 16,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Semantics(
                identifier: 'ai-food-mode',
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: true, label: Text(s.aiFoodPhotoTitle)),
                    ButtonSegment(
                      value: false,
                      label: Text(s.aiFoodTextVoiceMode),
                    ),
                  ],
                  selected: {_photoMode},
                  onSelectionChanged: _busy
                      ? null
                      : (mode) {
                          _voice.currentState?.cancel();
                          setState(() => _photoMode = mode.single);
                        },
                ),
              ),
              const SizedBox(height: 12),
              if (_photoMode && !hasPhoto)
                Container(
                  height: 136,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.photo_camera_outlined,
                    size: 40,
                    color: colors.primary,
                  ),
                ),
              if (hasPhoto)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(
                          _image!,
                          height: 180,
                          fit: BoxFit.contain,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Semantics(
                          identifier: 'ai-food-remove-photo',
                          child: TextButton.icon(
                            onPressed: _busy
                                ? null
                                : () {
                                    setState(() {
                                      _image = null;
                                      _photo = null;
                                      _photoMode = false;
                                    });
                                    _scroll.jumpTo(0);
                                  },
                            icon: const Icon(Icons.close_rounded),
                            label: Text(s.mealImageRemove),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (!_photoMode || hasPhoto)
                Semantics(
                  identifier: 'ai-food-description',
                  child: TextField(
                    controller: _text,
                    minLines: _photoMode ? 1 : 4,
                    maxLines: _photoMode ? 2 : 4,
                    enabled: !_busy,
                    decoration: InputDecoration(
                      labelText: _photoMode
                          ? s.aiFoodPhotoNote
                          : s.aiFoodDescriptionLabel,
                      hintText: s.aiFoodDescriptionHint,
                      suffixIcon: _photoMode
                          ? null
                          : VoiceInputButton(
                              key: _voice,
                              controller: _text,
                              onDictated: (_) {},
                            ),
                      filled: true,
                      fillColor: colors.surfaceContainerLow,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (_photoMode && !hasPhoto)
                Semantics(
                  identifier: 'ai-food-pick-photo',
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(s.labelScanPick),
                  ),
                )
              else
                Semantics(
                  identifier: 'ai-food-analyze',
                  child: FilledButton.icon(
                    onPressed: _busy || !connected ? null : () => _analyze(),
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(s.aiFoodAnalyze),
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _photoMode
                    ? (!hasPhoto
                          ? const SizedBox.shrink()
                          : Semantics(
                              identifier: 'ai-food-pick-photo',
                              child: TextButton.icon(
                                onPressed: _busy ? null : _pickPhoto,
                                icon: const Icon(Icons.photo_camera_outlined),
                                label: Text(s.aiFoodReplacePhoto),
                              ),
                            ))
                    : Semantics(
                        identifier: 'ai-food-match-ingredients',
                        child: TextButton.icon(
                          onPressed: _busy ? null : _openIngredientMatches,
                          icon: const Icon(Icons.manage_search_rounded),
                          label: Text(s.aiFoodMatchIngredients),
                        ),
                      ),
              ),
              if (_summary != null)
                Text(
                  connected
                      ? [s.aiFoodConnected, ?_model].join(' · ')
                      : _summary?.configured == true
                      ? s.aiFoodPaused
                      : s.aiFoodConfigureHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              if (_busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(s.aiFoodAnalyzing),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              if (_rows.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(s.labelScanReview, style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(s.aiFoodReviewHint, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 12),
                Semantics(
                  identifier: 'ai-food-results',
                  child: AppCard(
                    variant: AppCardVariant.outlined,
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < _rows.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _resultCard(_rows[i], i),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  identifier: 'ai-food-save-recipe',
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _saveRecipe,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(s.saveAsMealLabel),
                  ),
                ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: _rows.isEmpty ? null : _summaryBar(context),
      ),
    );
  }

  Widget _summaryBar(BuildContext context) {
    final s = S.of(context);
    final kcal = _checked.fold<double>(
      0,
      (sum, row) =>
          sum +
          (row.baseQuantity ?? 0) * (row.meal.nutriments.energyPerUnit ?? 0),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: GlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.aiFoodSelectionTotal(
                    _checked.length,
                    EnergyDisplay.formatWithUnit(context, kcal),
                  ),
                ),
              ),
              Expanded(
                child: Semantics(
                  container: true,
                  identifier: 'bulk-add-submit',
                  child: Semantics(
                    identifier: 'ai-food-add',
                    child: FilledButton(
                      onPressed: _busy || _adding || _checked.isEmpty
                          ? null
                          : _add,
                      child: Text(
                        s.aiFoodAddReviewed,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultCard(_FoodRow row, int index) {
    final s = S.of(context);
    final n = row.meal.nutriments;
    final factor = (row.baseQuantity ?? 0) / 100;
    String g(double? v) => v == null ? '—' : (v * factor).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                identifier: 'ai-food-check-$index',
                child: Checkbox(
                  value: row.checked,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => row.checked = value ?? false),
                ),
              ),
              Expanded(
                child: Text(
                  row.meal.name ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          Text(
            row.edited
                ? s.aiFoodCorrected
                : row.isEstimate
                ? s.aiFoodEstimate
                : s.aiFoodDatabase,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 12),
          Semantics(
            identifier: 'ai-food-amount-$index',
            child: TextField(
              controller: row.amount,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: s.loggingConfirmAmount,
                suffixText: logTrayUnitLabel(context, row.unit, row.meal),
                helperText: row.draft.amountEstimated
                    ? s.aiFoodWeightEstimated
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            identifier: 'ai-food-unit-$index',
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'serving', label: Text(s.foodPortionMode)),
                ButtonSegment(value: 'g', label: Text(s.gramUnit)),
                ButtonSegment(value: 'ml', label: Text(s.milliliterUnit)),
              ],
              selected: {isPortionUnit(row.unit) ? 'serving' : row.unit},
              onSelectionChanged: _busy
                  ? null
                  : (units) => setState(() => row.changeUnit(units.single)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            EnergyDisplay.formatWithUnit(
              context,
              (n.energyKcal100 ?? 0) * factor,
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            '${s.proteinLabel} ${g(n.proteins100)} g · '
            '${s.fatLabel} ${g(n.fat100)} g · ${s.carbsLabel} ${g(n.carbohydrates100)} g',
          ),
          if (row.isEstimate && row.draft.notes.isNotEmpty)
            Text(row.draft.notes, style: Theme.of(context).textTheme.bodySmall),
          Wrap(
            spacing: 4,
            children: [
              Semantics(
                identifier: 'ai-food-refine-$index',
                child: TextButton(
                  onPressed: _busy || row.saving ? null : () => _refine(row),
                  child: Text(s.loggingConfirmAmount),
                ),
              ),
              Semantics(
                identifier: 'ai-food-edit-$index',
                child: TextButton(
                  onPressed: _busy || row.saving ? null : () => _edit(row),
                  child: Text(s.aiFoodEditNutrition),
                ),
              ),
              if (row.matches.isNotEmpty)
                Semantics(
                  identifier: 'ai-food-replace-$index',
                  child: TextButton(
                    onPressed: _busy || row.saving
                        ? null
                        : () => _chooseMatch(row),
                    child: Text(s.aiFoodChooseMatch),
                  ),
                ),
              Semantics(
                identifier: 'ai-food-custom-$index',
                child: TextButton(
                  onPressed: _busy || row.saved || row.saving
                      ? null
                      : () => _saveCustom(row),
                  child: Text(row.saved ? s.aiFoodSaved : s.aiFoodSaveCustom),
                ),
              ),
              Semantics(
                identifier: 'ai-food-remove-$index',
                child: IconButton(
                  tooltip: s.dialogDeleteLabel,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _busy || row.saving
                      ? null
                      : () => setState(() {
                          _rows.remove(row);
                          row.amount.dispose();
                        }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FoodRow {
  final AiFoodDraft draft;
  MealEntity meal;
  final List<MealEntity> matches;
  final TextEditingController amount;
  bool checked = true;
  bool saved = false;
  late String unit;
  bool edited = false;
  bool isEstimate;
  bool saving = false;
  _FoodRow(this.draft, MealEntity? match, this.matches)
    : isEstimate = match == null,
      meal = _withPortions(match ?? draft.meal),
      amount = TextEditingController(
        text: draft.amount.toString().replaceFirst(RegExp(r'\.0$'), ''),
      ) {
    unit = meal.isLiquid ? 'ml' : 'g';
  }

  static MealEntity _withPortions(MealEntity meal) =>
      FoodEntryPreferences.current?.withCustomPortions(meal) ?? meal;

  double? get quantity {
    final value = double.tryParse(amount.text.replaceAll(',', '.'));
    return value != null && value.isFinite && value > 0 ? value : null;
  }

  double? get baseQuantity {
    final count = quantity;
    if (count == null) return null;
    final base = convertQuantityToBaseUnit(count, unit, meal);
    return base.isFinite && base > 0 && base <= 10000 ? base : null;
  }

  void setAmount(double value) {
    amount.text = value.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  void changeUnit(String selected) {
    if (selected == 'serving' && isPortionUnit(unit)) return;
    final base = baseQuantity;
    if (selected == 'serving') {
      final index = defaultPortionIndex(meal);
      unit = index != null
          ? portionUnit(index)
          : meal.scalableServingQuantity != null
          ? 'serving'
          : defaultServingUnit;
    } else {
      unit = selected;
    }
    if (base != null) {
      setAmount(base / convertQuantityToBaseUnit(1, unit, meal));
    }
  }

  void replaceMeal(MealEntity replacement) {
    final base = baseQuantity;
    meal = _withPortions(replacement);
    unit = meal.isLiquid ? 'ml' : 'g';
    if (base != null) setAmount(base);
  }
}

class _NutritionEditor extends StatefulWidget {
  final MealEntity meal;
  const _NutritionEditor({required this.meal});
  @override
  State<_NutritionEditor> createState() => _NutritionEditorState();
}

class _NutritionEditorState extends State<_NutritionEditor> {
  late final List<TextEditingController> fields;
  final form = GlobalKey<FormState>();
  @override
  void initState() {
    super.initState();
    final n = widget.meal.nutriments;
    fields = [
      widget.meal.name ?? '',
      '${n.energyKcal100 ?? ''}',
      '${n.proteins100 ?? ''}',
      '${n.fat100 ?? ''}',
      '${n.carbohydrates100 ?? ''}',
    ].map((v) => TextEditingController(text: v)).toList();
  }

  @override
  void dispose() {
    for (final field in fields) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final labels = [
      s.recipeNameLabel,
      s.kcalLabel,
      s.proteinLabel,
      s.fatLabel,
      s.carbsLabel,
    ];

    return AppModalSheet(
      identifier: 'ai-food-edit',
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.aiFoodEditNutrition,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(s.aiFoodPerHundred),
            for (var i = 0; i < fields.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  identifier: 'ai-food-edit-field-$i',
                  child: TextFormField(
                    controller: fields[i],
                    decoration: InputDecoration(labelText: labels[i]),
                    keyboardType: i == 0
                        ? TextInputType.text
                        : const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      if (i == 0) {
                        return (v ?? '').trim().isEmpty
                            ? s.aiFoodAmountError
                            : null;
                      }
                      final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                      return n == null ||
                              !n.isFinite ||
                              n < 0 ||
                              n > (i == 1 ? 1000 : 100)
                          ? s.labelScanValuesError
                          : null;
                    },
                  ),
                ),
              ),
            const SizedBox(height: 20),
            Semantics(
              identifier: 'ai-food-edit-save',
              child: FilledButton(
                onPressed: () {
                  if (!form.currentState!.validate()) return;
                  double v(int i) =>
                      double.parse(fields[i].text.replaceAll(',', '.'));
                  final draft = NutritionLabelDraft(
                    name: fields[0].text.trim(),
                    brand: widget.meal.brands ?? '',
                    basisQuantity: 100,
                    basisUnit: widget.meal.isLiquid ? 'ml' : 'g',
                    energy: v(1),
                    protein: v(2),
                    fat: v(3),
                    carbs: v(4),
                  );
                  if (draft.canSave) Navigator.pop(context, draft.toMeal());
                },
                child: Text(s.buttonSaveLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
