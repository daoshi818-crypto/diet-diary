import 'dart:convert';

import 'package:opennutritracker/core/utils/hive_db_provider.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_portion_entity.dart';
import 'package:opennutritracker/features/add_meal/util/portion_unit.dart';
import 'package:opennutritracker/features/meal_detail/util/portion_display.dart';

class FoodEntryPreferences {
  final HiveDBProvider _db;

  FoodEntryPreferences(this._db);

  static FoodEntryPreferences? get current =>
      locator.isRegistered<FoodEntryPreferences>()
      ? locator<FoodEntryPreferences>()
      : null;

  String _foodKey(MealEntity food) => jsonEncode([
    food.source.name,
    food.backendSource,
    food.code ?? [food.name, food.brands],
    food.isLiquid,
  ]);

  String _customKey(MealEntity food) => 'portions:${_foodKey(food)}';
  String _lastKey(MealEntity food) =>
      'last:${_db.activeProfileId}:${_foodKey(food)}';

  String _batchKey(String query) =>
      'batch:${_db.activeProfileId}:${jsonEncode(query)}';

  String? batchMatch(String query) => _db.foodEntryBox.get(_batchKey(query));

  Future<void> rememberBatchMatch(String query, String identity) =>
      _db.foodEntryBox.put(_batchKey(query), identity);

  Map<String, dynamic> _storedPortions(MealEntity food) {
    final raw = _db.foodEntryBox.get(_customKey(food));
    return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
  }

  Map<String, double> customPortions(MealEntity food) =>
      _storedPortions(food).map((label, value) {
        // Older entries stored the amount directly in the food's base unit.
        final amount = value is num ? value : value['amount'] as num;
        return MapEntry(label, amount.toDouble());
      });

  String? customPortionUnit(MealEntity food, String name) {
    final value = _storedPortions(food)[name];
    return value is Map<String, dynamic> ? value['unit'] as String? : null;
  }

  MealEntity withCustomPortions(MealEntity food) {
    final custom = customPortions(food);
    if (custom.isEmpty) return food;
    final original = [...food.portions];
    final base = food.scalableServingQuantity;
    if (original.isEmpty && base != null && base.isFinite && base > 0) {
      original.add(
        MealPortionEntity(
          label: food.servingSize?.trim().isNotEmpty == true
              ? food.servingSize!
              : '1 serving',
          gramWeight: base,
          localized: food.servingSizeIsLocalized,
        ),
      );
    }
    return food.withPortions([
      ...original,
      for (final entry in custom.entries)
        if (!original.any(
          (p) => p.label == entry.key && p.gramWeight == entry.value,
        ))
          MealPortionEntity(
            label: entry.key,
            gramWeight: entry.value,
            localized: true,
          ),
    ]);
  }

  Future<void> savePortion(
    MealEntity food,
    String name,
    double amount, {
    String? unit,
  }) {
    if (!amount.isFinite || amount <= 0 || name.trim().isEmpty) {
      throw ArgumentError('A portion requires a name and positive amount.');
    }
    if (unit != null && unit != 'g' && unit != 'ml') {
      throw ArgumentError.value(unit, 'unit');
    }
    // With a 1:1 fallback, the amount also represents the food's base unit.
    return _db.foodEntryBox.put(
      _customKey(food),
      jsonEncode({
        ..._storedPortions(food),
        name: {'amount': amount, 'unit': unit ?? (food.isLiquid ? 'ml' : 'g')},
      }),
    );
  }

  Future<void> deletePortion(MealEntity food, String name) async {
    final custom = _storedPortions(food);
    if (!custom.containsKey(name)) return;
    custom.remove(name);
    await _db.foodEntryBox.put(_customKey(food), jsonEncode(custom));
    if (_db.foodEntryBox.get(_lastKey(food)) == 'portion:$name') {
      await _db.foodEntryBox.delete(_lastKey(food));
    }
  }

  String? lastUnit(MealEntity food) {
    final value = _db.foodEntryBox.get(_lastKey(food));
    if (value == null) return null;
    if (value == 'g' || value == 'oz') return value;
    if (value == 'ml' || value == 'fl.oz') return value;
    if (value == defaultServingUnit) return value;
    if (value == 'serving') {
      return food.portions.isEmpty && (food.scalableServingQuantity ?? 0) > 0
          ? value
          : null;
    }
    for (final i in visiblePortionIndices(food)) {
      if (_signature(food.portions[i]) == value) return portionUnit(i);
    }
    return null;
  }

  Future<void> remember(MealEntity food, String unit) {
    final index = effectivePortionIndex(unit);
    final value =
        isPortionUnit(unit) && index >= 0 && index < food.portions.length
        ? _signature(food.portions[index])
        : unit == defaultServingUnit
        ? unit
        : storedUnit(unit);
    return _db.foodEntryBox.put(_lastKey(food), value);
  }

  String _signature(MealPortionEntity portion) => 'portion:${portion.label}';
}
