import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:opennutritracker/core/data/data_source/custom_meal_data_source.dart';
import 'package:opennutritracker/core/data/dbo/meal_dbo.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/data/repository/favourite_meal_repository.dart';
import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/entity/app_theme_entity.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/edit_meal/presentation/bloc/edit_meal_bloc.dart';
import 'package:opennutritracker/features/edit_meal/presentation/edit_meal_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_l10n.dart';

/// Editing a custom meal hands the library the meal as it was before the
/// edit, so the save replaces that entry even when the edit changed what the
/// meal is found by — its barcode, or its name when it has none (#1403).
/// `custom_meal_data_source_test.dart` covers what the library does with it.
void main() {
  final getIt = GetIt.instance;
  late _RecordingCustomMealDataSource dataSource;
  late _RecordingIntakeRepository intakeRepository;

  setUp(() {
    dataSource = _RecordingCustomMealDataSource();
    intakeRepository = _RecordingIntakeRepository();
    getIt.registerFactory<EditMealBloc>(
      () => EditMealBloc(
        _FakeGetConfigUsecase(),
        dataSource,
        _FakeConfigRepository(),
        _FakeFavouriteMealRepository(),
        intakeRepository,
      ),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  MealEntity customMeal({
    required String? code,
    required String name,
    String unit = 'gml',
  }) => MealEntity(
    code: code,
    name: name,
    url: null,
    mealQuantity: '100',
    mealUnit: unit,
    servingQuantity: 100,
    servingUnit: unit,
    servingSize: '',
    nutriments: const MealNutrimentsEntity(
      energyKcal100: 370,
      carbohydrates100: 60,
      fat100: 7,
      proteins100: 13,
      sugars100: null,
      saturatedFat100: null,
      fiber100: null,
    ),
    source: MealSourceEntity.custom,
  );

  /// Opens the editor the way the custom meal list does (`editOnly`).
  Future<void> pumpEditor(WidgetTester tester, MealEntity meal) async {
    dataSource.library.add(MealDBO.fromMealEntity(meal));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<EnergyUnitProvider>(
        create: (_) => EnergyUnitProvider(),
        child: MaterialApp(
          localizationsDelegates: const [S.delegate],
          supportedLocales: S.supportedLocales,
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('custom meals')),
            ),
            MaterialPageRoute<void>(
              settings: RouteSettings(
                arguments: EditMealScreenArguments(
                  DateTime(2026, 10, 18),
                  meal,
                  IntakeTypeEntity.breakfast,
                  false,
                  editOnly: true,
                ),
              ),
              builder: (_) => const EditMealScreen(),
            ),
          ],
          // Without a route factory MaterialApp builds no Navigator at all.
          onGenerateRoute: (_) => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> advanced(WidgetTester tester) async {
    await tester.tap(find.text(l10nEn.customMealFormAdvanced));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, l10nEn.buttonSaveLabel));
    await tester.pumpAndSettle();
  }

  for (final mode in CustomMealFormMode.values) {
    for (final unit in ['g', 'ml']) {
      testWidgets('$mode previews and saves a 30 $unit nutrition label', (
        tester,
      ) async {
        final meal = unit == 'g'
            ? MealEntity.empty()
            : customMeal(code: 'liquid-fixture', name: 'Milk', unit: unit);
        await pumpEditor(tester, meal);
        expect(field(l10nEn.customMealBarcodeLabel), findsNothing);
        if (mode == CustomMealFormMode.advanced) await advanced(tester);
        final basis = tester.widget<TextFormField>(
          field(l10nEn.baseQuantityLabel),
        );
        expect(basis.controller!.text, '100');
        final selector = find.descendant(
          of: find.bySemanticsIdentifier('edit-meal-unit-selector'),
          matching: find.byType(SegmentedButton<String>),
        );
        expect(tester.widget<SegmentedButton<String>>(selector).selected, {
          unit,
        });
        await tester.enterText(
          field(l10nEn.mealNameLabel),
          unit == 'g' ? 'Cereal' : 'Milk',
        );
        if (mode == CustomMealFormMode.advanced) {
          await tester.tap(find.widgetWithText(ChoiceChip, '30 $unit'));
          await tester.pump();
          await tester.tap(find.text(l10nEn.micronutrientsLabel));
          await tester.pumpAndSettle();
          await tester.enterText(field(l10nEn.fiberLabel), '2.1');
        } else {
          await tester.enterText(field(l10nEn.baseQuantityLabel), '30');
        }
        await tester.enterText(field(l10nEn.mealEnergyLabel), '128');
        await tester.enterText(field(l10nEn.mealCarbsLabel), '17.6');
        await tester.enterText(field(l10nEn.mealFatLabel), '4.3');
        await tester.enterText(field(l10nEn.mealProteinLabel), '3.4');
        await tester.pump();
        final preview = find.bySemanticsIdentifier(
          'edit-meal-normalized-preview',
        );
        expect(
          find.descendant(
            of: preview,
            matching: find.textContaining(l10nEn.loggingNutritionPer100(unit)),
          ),
          findsOneWidget,
        );
        for (final value in ['426.7', '58.7', '14.3', '11.3']) {
          expect(find.textContaining(value), findsOneWidget);
        }
        await save(tester);
        final saved = dataSource.saves.single.$1;
        expect(saved.mealUnit, unit);
        if (unit == 'g') expect(saved.servingQuantity, 30);
        expect(saved.nutriments.energyKcal100, closeTo(426.7, 0.1));
        expect(saved.nutriments.carbohydrates100, closeTo(58.7, 0.1));
        expect(saved.nutriments.fat100, closeTo(14.3, 0.1));
        expect(saved.nutriments.proteins100, closeTo(11.3, 0.1));
        if (mode == CustomMealFormMode.advanced) {
          expect(saved.nutriments.fiber100, closeTo(7, 0.01));
        }
      });
    }
  }

  testWidgets('adding a barcode saves with the meal as it was before', (
    tester,
  ) async {
    await pumpEditor(tester, customMeal(code: 'uuid-oats', name: 'Oats'));

    await advanced(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, l10nEn.customMealBarcodeLabel),
      '4006381333931',
    );
    await save(tester);

    expect(dataSource.saves, hasLength(1));
    final (saved, previous) = dataSource.saves.single;
    expect(saved.code, equals('4006381333931'));
    expect(previous?.code, equals('uuid-oats'));
    // The entries logged as the old meal move to its barcode (#1417).
    expect(intakeRepository.moves, hasLength(1));
    expect(intakeRepository.moves.single.$1, equals('uuid-oats'));
    expect(intakeRepository.moves.single.$2.code, equals('4006381333931'));
    expect(find.text('custom meals'), findsOneWidget);
  });

  testWidgets('renaming a meal without a code saves with its old name', (
    tester,
  ) async {
    await pumpEditor(tester, customMeal(code: null, name: 'Banana'));

    await tester.enterText(
      find.widgetWithText(TextFormField, l10nEn.mealNameLabel),
      'Banana, ripe',
    );
    await save(tester);

    expect(dataSource.saves, hasLength(1));
    final (saved, previous) = dataSource.saves.single;
    expect(saved.name, equals('Banana, ripe'));
    expect(previous?.code, isNull);
    expect(previous?.name, equals('Banana'));
    expect(intakeRepository.moves, hasLength(1));
    expect(intakeRepository.moves.single.$1, equals('Banana'));
    expect(intakeRepository.moves.single.$2.name, equals('Banana, ripe'));
  });

  testWidgets('blanking the barcode field removes the barcode', (tester) async {
    await pumpEditor(tester, customMeal(code: '4006381333931', name: 'Oats'));
    await advanced(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, l10nEn.customMealBarcodeLabel),
      '',
    );
    await save(tester);

    expect(dataSource.saves, hasLength(1));
    final (saved, previous) = dataSource.saves.single;
    expect(saved.code, isNotNull);
    expect(saved.code, isNot('4006381333931'));
    expect(previous?.code, equals('4006381333931'));
  });

  testWidgets('a second tap on Save while the first is saving does nothing', (
    tester,
  ) async {
    await pumpEditor(tester, customMeal(code: '4006381333931', name: 'Oats'));
    await advanced(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, l10nEn.customMealBarcodeLabel),
      '',
    );
    dataSource.gate = Completer<void>();

    final saveButton = find.widgetWithText(
      FilledButton,
      l10nEn.buttonSaveLabel,
    );
    await tester.tap(saveButton);
    await tester.pump();
    await tester.tap(saveButton);
    await tester.pump();

    dataSource.gate!.complete();
    await tester.pumpAndSettle();

    // Each run clears the barcode to a fresh id with the same pre-edit meal
    // as `previous`, so a second save would match no entry and add a copy.
    expect(dataSource.saves, hasLength(1));
    expect(find.text('custom meals'), findsOneWidget);
  });
}

class _RecordingCustomMealDataSource implements CustomMealDataSource {
  final saves = <(MealDBO, MealDBO?)>[];
  final library = <MealDBO>[];

  @override
  List<MealDBO> getAllCustomMeals() => library;

  /// When set, every save waits for it, standing in for a slow disk write.
  Completer<void>? gate;

  @override
  Future<void> saveCustomMeal(MealDBO mealDBO, {MealDBO? previous}) async {
    saves.add((mealDBO, previous));
    await gate?.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _RecordingIntakeRepository implements IntakeRepository {
  final moves = <(String, MealDBO)>[];

  @override
  Future<int> moveCustomMealInEveryProfile({
    required String fromMealKey,
    required MealDBO toMeal,
  }) async {
    moves.add((fromMealKey, toMeal));
    return 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _FakeGetConfigUsecase implements GetConfigUsecase {
  @override
  Future<ConfigEntity> getConfig() async =>
      const ConfigEntity(true, true, false, AppThemeEntity.system);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _FakeConfigRepository implements ConfigRepository {
  @override
  Future<void> setCustomMealFormMode(String mode) async {}

  @override
  Future<String?> getCustomMealFormMode() async =>
      CustomMealFormMode.simple.name;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

/// #1307 moves a favourite along with the edit; nothing is starred here.
class _FakeFavouriteMealRepository implements FavouriteMealRepository {
  @override
  Future<void> moveFavourite(MealEntity previous, MealEntity updated) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}
