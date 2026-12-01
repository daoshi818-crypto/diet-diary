import 'package:opennutritracker/core/utils/id_generator.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';

class NutritionLabelDraft {
  final String name;
  final String brand;
  final double? basisQuantity;
  final String basisUnit;
  final double? servingQuantity;
  final bool printedServingBasis;
  final String servingUnit;
  final String servingName;
  final double? energy;
  final String energyUnit;
  final double? protein;
  final double? fat;
  final double? carbs;
  final double? fiber;
  final double? sodiumMg;
  final String notes;

  const NutritionLabelDraft({
    this.name = '',
    this.brand = '',
    this.basisQuantity,
    this.basisUnit = 'g',
    this.servingQuantity,
    this.printedServingBasis = false,
    this.servingUnit = 'g',
    this.servingName = '',
    this.energy,
    this.energyUnit = 'kcal',
    this.protein,
    this.fat,
    this.carbs,
    this.fiber,
    this.sodiumMg,
    this.notes = '',
  });

  factory NutritionLabelDraft.fromJson(Map<String, dynamic> json) {
    double? number(String key) {
      final value = json[key];
      if (value == null) return null;
      final n = value is num
          ? value.toDouble()
          : value is String
          ? double.tryParse(value)
          : null;
      if (n == null || !n.isFinite || n < 0) {
        throw FormatException('Invalid label field: $key');
      }
      return n;
    }

    String text(String key) =>
        json[key] is String ? (json[key] as String).trim() : '';
    final unit = text('basisUnit');
    final energyUnit = text('energyUnit');
    if (!['g', 'ml'].contains(unit) || !['kcal', 'kJ'].contains(energyUnit)) {
      throw const FormatException('Unsupported nutrition label units');
    }
    final verified = _verifiedBasis(json, number('basisQuantity'), unit);
    // Only an explicit per-serving header with a verified physical measure
    // supplies a serving size. Net weight and counts alone cannot scale it.
    final perServing =
        verified != null &&
        RegExp(
          r'每份|per\s+serving|serving size',
          caseSensitive: false,
        ).hasMatch(text('basisText'));
    return NutritionLabelDraft(
      name: text('name'),
      brand: text('brand'),
      basisQuantity: verified,
      basisUnit: unit,
      printedServingBasis: perServing,
      servingUnit: unit,
      energy: number('energy'),
      energyUnit: energyUnit,
      protein: number('protein'),
      fat: number('fat'),
      carbs: number('carbs'),
      fiber: number('fiber'),
      sodiumMg: number('sodiumMg'),
      notes: text('notes'),
    );
  }

  static double? _verifiedBasis(
    Map<String, dynamic> json,
    double? quantity,
    String unit,
  ) {
    if (!json.containsKey('basisText')) return quantity;
    final text = json['basisText'];
    if (text is! String ||
        RegExp(
          r'净含量|net\s*(?:weight|content)',
          caseSensitive: false,
        ).hasMatch(text) ||
        !RegExp(r'每|per|serving', caseSensitive: false).hasMatch(text)) {
      return null;
    }
    final matches = RegExp(
      r'(?<![\d.<>=≤≥])([0-9]+(?:\.[0-9]+)?)\s*(毫升|millilit(?:er|re)s?|ml|克|grams?|g)(?![a-z])',
      caseSensitive: false,
    ).allMatches(text);
    final bases = matches
        .map(
          (m) => (
            double.parse(m[1]!),
            RegExp(r'^(?:毫升|ml|millilit)', caseSensitive: false).hasMatch(m[2]!)
                ? 'ml'
                : 'g',
          ),
        )
        .toSet();
    if (bases.length != 1) return null;
    final printed = bases.single;
    if (printed.$2 != unit || quantity != printed.$1) return null;
    return quantity;
  }

  double? get physicalBasis {
    if (basisUnit != 'serving') return basisQuantity;
    if (servingQuantity == null || basisQuantity == null) return null;
    return basisQuantity! * servingQuantity!;
  }

  bool get canSave {
    final basis = physicalBasis;
    if (name.isEmpty ||
        basis == null ||
        !basis.isFinite ||
        basis <= 0 ||
        basis > 10000 ||
        !['g', 'ml', 'serving'].contains(basisUnit) ||
        !['g', 'ml'].contains(servingUnit) ||
        (servingQuantity != null &&
            (!servingQuantity!.isFinite || servingQuantity! <= 0)) ||
        (servingName.isNotEmpty && servingQuantity == null) ||
        !['kcal', 'kJ'].contains(energyUnit)) {
      return false;
    }
    final required = [energy, protein, fat, carbs];
    if (required.any((n) => n == null || !n.isFinite || n < 0)) return false;
    if ([fiber, sodiumMg].any((n) => n != null && (!n.isFinite || n < 0))) {
      return false;
    }
    final scale = 100 / basis;
    return (protein! + fat! + carbs!) * scale <= 105 &&
        energy! * scale / (energyUnit == 'kJ' ? 4.184 : 1) <= 1000 &&
        [protein!, fat!, carbs!, ?fiber].every((n) => n * scale <= 100) &&
        (sodiumMg == null || sodiumMg! * scale <= 100000);
  }

  MealEntity toMeal() {
    if (!canSave) throw const FormatException('Review required label values');
    final scale = 100 / physicalBasis!;
    return MealEntity(
      code: IdGenerator.getUniqueID(),
      name: name,
      brands: brand.isEmpty ? null : brand,
      url: null,
      mealQuantity: null,
      mealUnit: basisUnit == 'serving' ? servingUnit : basisUnit,
      servingQuantity: servingQuantity,
      servingUnit: servingQuantity == null ? null : servingUnit,
      servingSize: servingName.isEmpty ? null : servingName,
      source: MealSourceEntity.custom,
      nutriments: MealNutrimentsEntity(
        energyKcal100: energy! * scale / (energyUnit == 'kJ' ? 4.184 : 1),
        carbohydrates100: carbs! * scale,
        fat100: fat! * scale,
        proteins100: protein! * scale,
        fiber100: fiber == null ? null : fiber! * scale,
        sodium100: sodiumMg == null ? null : sodiumMg! * scale,
        sugars100: null,
        saturatedFat100: null,
      ),
    );
  }
}
