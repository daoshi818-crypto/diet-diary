import 'package:flutter_test/flutter_test.dart';

import 'package:opennutritracker/features/edit_meal/presentation/bloc/edit_meal_bloc.dart';

import 'package:opennutritracker/core/data/data_source/custom_meal_data_source.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/data/repository/favourite_meal_repository.dart';
import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';

class _Config extends Fake implements ConfigRepository {}

class _GetConfig extends Fake implements GetConfigUsecase {}

class _Meals extends Fake implements CustomMealDataSource {}

class _Favourites extends Fake implements FavouriteMealRepository {}

class _Intakes extends Fake implements IntakeRepository {}

void main() {
  test(
    'the shared save transform normalizes label values and retains unedited micronutrients',
    () {
      final bloc = EditMealBloc(
        _GetConfig(),
        _Meals(),
        _Config(),
        _Favourites(),
        _Intakes(),
      );
      addTearDown(bloc.close);
      final original = bloc.createNewMealEntity(
        MealEntity.empty(),
        'Cereal',
        '',
        '',
        '',
        '100',
        'g',
        '',
        '',
        '',
        '',
        sodiumText: '18',
      );
      final meal = bloc.createNewMealEntity(
        original,
        'Cereal',
        '',
        '',
        '30',
        '30',
        'g',
        '128',
        '17.6',
        '4.3',
        '3.4',
        fiberText: '2.1',
      );
      expect(meal.nutriments.energyKcal100, closeTo(426.7, 0.1));
      expect(meal.nutriments.carbohydrates100, closeTo(58.7, 0.1));
      expect(meal.nutriments.fat100, closeTo(14.3, 0.1));
      expect(meal.nutriments.proteins100, closeTo(11.3, 0.1));
      expect(meal.nutriments.fiber100, closeTo(7, 0.0001));
      expect(meal.nutriments.sodium100, 18);
    },
  );

  group('factorTo100gFromBase (#232 regression)', () {
    test('"100" returns a factor of 1 — values round-trip unchanged', () {
      expect(factorTo100gFromBase('100'), 1.0);
    });

    test(
      '"1" returns a factor of 100 — silently multiplies the typed value',
      () {
        // Pinned as documentation of the bug shape: any caller that
        // passes "1" while expecting per-100g semantics will store 100x
        // the typed value. Simple mode used to do exactly this.
        expect(factorTo100gFromBase('1'), 100.0);
      },
    );

    test(
      'a 200g base produces 0.5 — halves a per-200g total into per-100g',
      () {
        expect(factorTo100gFromBase('200'), 0.5);
      },
    );

    test('a 50g base produces 2 — doubles a per-50g total into per-100g', () {
      expect(factorTo100gFromBase('50'), 2.0);
    });

    test('unparseable input falls back to a no-op factor of 1', () {
      expect(factorTo100gFromBase(''), 1.0);
      expect(factorTo100gFromBase('abc'), 1.0);
    });
  });

  group('factorTo100gFromBase with a zero base (#1254)', () {
    test('"0" falls back to a no-op factor of 1 instead of infinity', () {
      expect(factorTo100gFromBase('0'), 1.0);
      expect(factorTo100gFromBase('0.0'), 1.0);
    });

    test('a negative base falls back to 1', () {
      expect(factorTo100gFromBase('-50'), 1.0);
    });

    test('a nutriment typed as 0 at a zero base stays 0, not NaN', () {
      // The reported custom meal: every field 0, base quantity included.
      // 0 * (100 / 0) is NaN, which blanked the Home and Trends cards.
      final stored = 0.0 * factorTo100gFromBase('0');
      expect(stored.isNaN, isFalse);
      expect(stored, 0.0);
    });
  });
}
