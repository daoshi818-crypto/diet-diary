import 'package:opennutritracker/core/presentation/widgets/app_modal_sheet.dart';
import 'package:opennutritracker/core/presentation/widgets/ambient_canvas.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/utils/ai_credential_storage.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/add_meal/data/nutrition_label_api.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/nutrition_label_draft.dart';
import 'package:opennutritracker/features/add_meal/domain/meal_photo_interpreter.dart';
import 'package:opennutritracker/features/add_meal/domain/usecase/run_ai_endpoint_probe_usecase.dart';
import 'package:opennutritracker/features/add_meal/util/meal_photo_encoder.dart';
import 'package:opennutritracker/features/edit_meal/presentation/bloc/edit_meal_bloc.dart';
import 'package:opennutritracker/features/settings/presentation/widgets/ai_assist_dialog.dart';
import 'package:opennutritracker/generated/l10n.dart';

class NutritionLabelScreen extends StatefulWidget {
  final NutritionLabelDraft? initialDraft;
  final Future<void> Function(MealEntity)? onSave;
  final Future<NutritionLabelDraft> Function(MealPhoto, AiSelection)? reader;

  const NutritionLabelScreen({
    super.key,
    this.initialDraft,
    this.onSave,
    this.reader,
  });

  @override
  State<NutritionLabelScreen> createState() => _NutritionLabelScreenState();
}

class _NutritionLabelScreenState extends State<NutritionLabelScreen> {
  final _form = GlobalKey<FormState>();
  final _fields = {
    for (final key in [
      'name',
      'brand',
      'basis',
      'serving-quantity',
      'serving-name',
      'energy',
      'protein',
      'fat',
      'carbs',
      'fiber',
      'sodium',
    ])
      key: TextEditingController(),
  };
  String _unit = 'g';
  String _servingUnit = 'g';
  String _energyUnit = 'kcal';
  String _notes = '';
  String? _error;
  Uint8List? _image;
  bool _reading = false;
  bool _saving = false;
  bool _hasDraft = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialDraft case final draft?) _apply(draft);
  }

  void _apply(NutritionLabelDraft draft) {
    String n(double? value) =>
        value == null ? '' : value.toString().replaceFirst(RegExp(r'\.0$'), '');
    _fields['name']!.text = draft.name;
    _fields['brand']!.text = draft.brand;
    _fields['basis']!.text = draft.printedServingBasis
        ? '1'
        : n(draft.basisQuantity);
    _fields['energy']!.text = n(draft.energy);
    _fields['protein']!.text = n(draft.protein);
    _fields['fat']!.text = n(draft.fat);
    _fields['carbs']!.text = n(draft.carbs);
    _fields['fiber']!.text = n(draft.fiber);
    _fields['sodium']!.text = n(draft.sodiumMg);
    _fields['serving-quantity']!.text = n(
      draft.printedServingBasis ? draft.basisQuantity : draft.servingQuantity,
    );
    _fields['serving-name']!.text = draft.servingName;
    _servingUnit = draft.basisUnit == 'serving'
        ? draft.servingUnit
        : draft.basisUnit;
    _unit = draft.printedServingBasis ? 'serving' : draft.basisUnit;
    _energyUnit = draft.energyUnit;
    _notes = draft.notes;
    _hasDraft = true;
  }

  double? _number(String key) =>
      double.tryParse(_fields[key]!.text.replaceAll(',', '.'));

  NutritionLabelDraft get _draft => NutritionLabelDraft(
    name: _fields['name']!.text.trim(),
    brand: _fields['brand']!.text.trim(),
    basisQuantity: _number('basis'),
    basisUnit: _unit,
    servingQuantity: _number('serving-quantity'),
    servingUnit: _unit == 'serving' ? _servingUnit : _unit,
    servingName: _fields['serving-name']!.text.trim(),
    energy: _number('energy'),
    energyUnit: _energyUnit,
    protein: _number('protein'),
    fat: _number('fat'),
    carbs: _number('carbs'),
    fiber: _number('fiber'),
    sodiumMg: _number('sodium'),
  );

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _configure() async {
    await AiAssistDialog.show(
      context,
      locator<AiCredentialStorage>(),
      probeRunner: locator<AiEndpointProbeRunner>(),
    );
    if (mounted) setState(() => _error = null);
  }

  Future<void> _pick() async {
    if (_reading || _saving) return;
    final selection = await locator<AiCredentialStorage>().readSelection();
    if (!mounted) return;
    if (selection == null) {
      setState(() => _error = S.of(context).labelScanConfigureFirst);
      return;
    }
    final destination = selection.endpoint == null
        ? selection.provider.name
        : AiCredentialStorage.displayHost(selection.endpoint!) ??
              selection.provider.name;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AppModalSheet(
        identifier: 'nutrition-label-source',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(S.of(context).labelScanDisclosure(destination)),
            ),
            Semantics(
              identifier: 'nutrition-label-camera',
              child: ListTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: Text(S.of(context).mealImageTakePhoto),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
            ),
            Semantics(
              identifier: 'nutrition-label-gallery',
              child: ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(S.of(context).labelScanGallery),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() {
      _reading = true;
      _error = null;
    });
    try {
      final picked = await ImagePicker().pickImage(source: source);
      if (picked == null) return;
      final photo = await MealPhotoEncoder.encodeAndDiscardSource(
        picked.path,
        format: MealPhotoFormat.forProvider(selection.provider),
      );
      if (!mounted) return;
      if (photo == null) throw const FormatException('Unreadable image');
      final draft = widget.reader != null
          ? await widget.reader!(photo, selection)
          : await NutritionLabelApi(
              locator<http.Client>(),
            ).read(photo, selection, forceRefresh: _hasDraft);
      if (mounted) {
        setState(() {
          _image = photo.bytes;
          _apply(draft);
        });
      }
    } on MealInterpreterException catch (e) {
      if (!mounted) return;
      final s = S.of(context);
      setState(
        () => _error = switch (e.failure) {
          MealInterpreterFailure.auth => s.labelScanAuthError,
          MealInterpreterFailure.billing => s.labelScanBillingError,
          MealInterpreterFailure.unsupported ||
          MealInterpreterFailure.rejected => s.labelScanVisionError,
          MealInterpreterFailure.insecureDestination =>
            s.aiAssistModelsInsecureLabel,
          _ => s.labelScanReadError,
        },
      );
    } catch (_) {
      if (mounted) setState(() => _error = S.of(context).labelScanReadError);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _reading || !_form.currentState!.validate()) return;
    if (!_draft.canSave) {
      setState(() => _error = S.of(context).labelScanValuesError);
      return;
    }
    final meal = _draft.toMeal();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.onSave != null) {
        await widget.onSave!(meal);
      } else {
        final bloc = locator<EditMealBloc>();
        try {
          await bloc.saveCustomMeal(meal);
        } finally {
          await bloc.close();
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(S.of(context).labelScanSaved)));
      Navigator.of(context).pop(meal);
    } catch (_) {
      if (mounted) setState(() => _error = S.of(context).labelScanSaveError);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final busy = _reading || _saving;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AmbientCanvas(
      child: Scaffold(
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
          title: Text(s.labelScanTitle),
          actions: [
            Semantics(
              identifier: 'nutrition-label-configure',
              child: IconButton(
                onPressed: busy ? null : _configure,
                tooltip: s.labelScanAiSettings,
                icon: const Icon(Icons.settings_outlined),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _hasDraft
            ? Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: GlassSurface(
                      padding: const EdgeInsets.all(8),
                      child: Semantics(
                        identifier: 'nutrition-label-save',
                        child: FilledButton.icon(
                          onPressed: busy ? null : _save,
                          icon: const Icon(Icons.playlist_add_check_rounded),
                          label: Text(
                            _saving ? s.labelScanSaving : s.labelScanSave,
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null,
        body: SafeArea(
          top: false,
          child: AbsorbPointer(
            absorbing: busy,
            child: Form(
              key: _form,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      variant: AppCardVariant.outlined,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_image == null && !_hasDraft) ...[
                            Container(
                              height: 136,
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.document_scanner_outlined,
                                size: 40,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              s.labelScanIntro,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_image != null) ...[
                            Semantics(
                              identifier: 'nutrition-label-original',
                              child: InkWell(
                                onTap: () => showDialog<void>(
                                  context: context,
                                  builder: (context) => Dialog.fullscreen(
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: InteractiveViewer(
                                            child: Image.memory(
                                              _image!,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),
                                        SafeArea(
                                          child: Align(
                                            alignment: Alignment.bottomCenter,
                                            child: Semantics(
                                              identifier:
                                                  'nutrition-label-close-image',
                                              child: CloseButton(
                                                onPressed: () =>
                                                    Navigator.pop(context),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                borderRadius: BorderRadius.circular(16),
                                child: Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Image.memory(
                                        _image!,
                                        height: 80,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      s.labelScanViewOriginal,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(color: colors.primary),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          Semantics(
                            identifier: 'nutrition-label-pick',
                            child: _hasDraft
                                ? OutlinedButton.icon(
                                    onPressed: _pick,
                                    icon: const Icon(
                                      Icons.document_scanner_outlined,
                                    ),
                                    label: Text(s.labelScanAgain),
                                  )
                                : FilledButton.icon(
                                    onPressed: _pick,
                                    icon: const Icon(
                                      Icons.document_scanner_outlined,
                                    ),
                                    label: Text(s.labelScanPick),
                                  ),
                          ),
                          if (_reading) ...[
                            const SizedBox(height: 16),
                            const LinearProgressIndicator(),
                            const SizedBox(height: 8),
                            Text(s.labelScanReading),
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
                        ],
                      ),
                    ),
                    if (_hasDraft) ...[
                      const SizedBox(height: 16),
                      AppCard(
                        variant: AppCardVariant.outlined,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              s.labelScanReview,
                              style: theme.textTheme.titleLarge,
                            ),
                            if (_notes.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(_notes),
                              ),
                            const SizedBox(height: 16),
                            _field('name', s.labelScanFoodName, text: true),
                            _field(
                              'brand',
                              s.labelScanBrand,
                              text: true,
                              optional: true,
                            ),
                            Text(
                              s.labelScanBasisHint,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            _field(
                              'basis',
                              s.labelScanBasis,
                              suffix: _unit == 'serving'
                                  ? s.servingLabel
                                  : _unit,
                            ),
                            Semantics(
                              identifier: 'nutrition-label-basis-unit',
                              child: SegmentedButton<String>(
                                showSelectedIcon: false,
                                segments: [
                                  const ButtonSegment(
                                    value: 'g',
                                    label: Text('g'),
                                  ),
                                  const ButtonSegment(
                                    value: 'ml',
                                    label: Text('ml'),
                                  ),
                                  ButtonSegment(
                                    value: 'serving',
                                    label: Text(s.servingLabel),
                                  ),
                                ],
                                selected: {_unit},
                                onSelectionChanged: (v) => setState(() {
                                  if (v.single == 'serving') {
                                    _servingUnit = _unit;
                                    if (_fields['serving-quantity']!
                                        .text
                                        .isEmpty) {
                                      _fields['serving-quantity']!.text =
                                          _fields['basis']!.text;
                                    }
                                    _fields['basis']!.text = '1';
                                  } else if (_unit == 'serving') {
                                    final basis = _draft.physicalBasis;
                                    _fields['basis']!.text =
                                        basis?.toString() ?? '';
                                  }
                                  _unit = v.single;
                                }),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _field(
                              'serving-name',
                              s.foodPortionName,
                              text: true,
                              optional: true,
                            ),
                            _field(
                              'serving-quantity',
                              s.foodPortionBaseAmount,
                              suffix: _unit == 'serving' ? _servingUnit : _unit,
                              optional: _unit != 'serving',
                            ),
                            if (_unit == 'serving')
                              Semantics(
                                identifier: 'nutrition-label-serving-unit',
                                child: SegmentedButton<String>(
                                  segments: const [
                                    ButtonSegment(value: 'g', label: Text('g')),
                                    ButtonSegment(
                                      value: 'ml',
                                      label: Text('ml'),
                                    ),
                                  ],
                                  selected: {_servingUnit},
                                  onSelectionChanged: (v) =>
                                      setState(() => _servingUnit = v.single),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      AppCard(
                        variant: AppCardVariant.outlined,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              s.labelScanShortTitle,
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 12),
                            Semantics(
                              identifier: 'nutrition-label-energy-unit',
                              child: SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(
                                    value: 'kcal',
                                    label: Text('kcal'),
                                  ),
                                  ButtonSegment(value: 'kJ', label: Text('kJ')),
                                ],
                                selected: {_energyUnit},
                                onSelectionChanged: (v) =>
                                    setState(() => _energyUnit = v.single),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _pair(
                              _field(
                                'energy',
                                s.energyLabel,
                                suffix: _energyUnit,
                              ),
                              _field('protein', s.proteinLabel, suffix: 'g'),
                            ),
                            _pair(
                              _field('fat', s.fatLabel, suffix: 'g'),
                              _field('carbs', s.carbsLabel, suffix: 'g'),
                            ),
                            Semantics(
                              identifier: 'nutrition-label-optional',
                              child: _pair(
                                _field(
                                  'fiber',
                                  s.labelScanFiber,
                                  suffix: 'g',
                                  optional: true,
                                ),
                                _field(
                                  'sodium',
                                  s.labelScanSodium,
                                  suffix: 'mg',
                                  optional: true,
                                ),
                              ),
                            ),
                            Text(
                              s.labelScanNormalizeHint,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pair(Widget first, Widget second) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < MediaQuery.textScalerOf(context).scale(240)) {
        return Column(children: [first, second]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: 10),
          Expanded(child: second),
        ],
      );
    },
  );

  Widget _field(
    String key,
    String label, {
    String? suffix,
    bool text = false,
    bool optional = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Semantics(
      identifier: 'nutrition-label-$key',
      child: TextFormField(
        controller: _fields[key],
        keyboardType: text
            ? TextInputType.text
            : const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        inputFormatters: text
            ? null
            : [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          border: const OutlineInputBorder(),
          errorMaxLines: 3,
        ),
        validator: (value) {
          if (optional && (value == null || value.trim().isEmpty)) return null;
          if (text) {
            return value == null || value.trim().isEmpty
                ? S.of(context).labelScanRequired
                : null;
          }
          final n = _number(key);
          return n == null ||
                  !n.isFinite ||
                  n < 0 ||
                  ((key == 'basis' || key == 'serving-quantity') && n <= 0)
              ? S.of(context).labelScanRequired
              : null;
        },
      ),
    ),
  );
}
