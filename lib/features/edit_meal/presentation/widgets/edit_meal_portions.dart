import 'package:flutter/material.dart';
import 'package:opennutritracker/core/utils/custom_text_input_formatter.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_portion_entity.dart';
import 'package:opennutritracker/generated/l10n.dart';

typedef EditMealPortion = ({double amount, String unit});

/// Edits the screen's draft. The parent persists it with the meal on Save.
class EditMealPortions extends StatelessWidget {
  final Map<String, EditMealPortion> portions;
  final List<MealPortionEntity> builtIn;
  final String unit;
  final VoidCallback onChanged;

  const EditMealPortions({
    super.key,
    required this.portions,
    required this.builtIn,
    required this.unit,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    String unitLabel(String unit) =>
        unit == 'ml' ? s.milliliterUnit : s.gramUnit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.foodPortionSpec, style: Theme.of(context).textTheme.titleMedium),
        for (final p in builtIn)
          ListTile(
            title: Text(p.label),
            subtitle: Text('${p.gramWeight} ${unitLabel(unit)}'),
          ),
        for (final e in portions.entries)
          ListTile(
            title: Text(e.key),
            subtitle: Text('${e.value.amount} ${unitLabel(e.value.unit)}'),
            trailing: Semantics(
              container: true,
              identifier: 'edit-meal-portion-delete-${e.key}',
              child: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: s.foodDeleteCustomPortion(e.key),
                onPressed: () {
                  portions.remove(e.key);
                  onChanged();
                },
              ),
            ),
          ),
        Semantics(
          container: true,
          identifier: 'edit-meal-portion-add',
          child: OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: Text(s.foodAddCustomPortionLabel),
            onPressed: () => _add(context),
          ),
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async {
    final s = S.of(context);
    var name = '';
    double? amount;
    var selected = unit;
    final names = [
      ...builtIn.map((p) => p.label),
      ...portions.keys,
    ].map((n) => n.trim().toLowerCase()).toSet();
    final result = await showDialog<(String, EditMealPortion)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final value = amount;
          final valid =
              name.isNotEmpty &&
              !names.contains(name.toLowerCase()) &&
              value != null &&
              value.isFinite &&
              value > 0 &&
              value <= 10000;
          return AlertDialog(
            scrollable: true,
            title: Text(s.foodAddCustomPortionLabel),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Semantics(
                  container: true,
                  identifier: 'edit-meal-portion-name',
                  child: TextFormField(
                    decoration: InputDecoration(labelText: s.foodPortionName),
                    maxLength: 40,
                    onChanged: (text) => update(() => name = text.trim()),
                  ),
                ),
                Semantics(
                  container: true,
                  identifier: 'edit-meal-portion-amount',
                  child: TextFormField(
                    decoration: InputDecoration(
                      labelText: s.foodPortionBaseAmount,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: CustomTextInputFormatter.doubleOnly(),
                    onChanged: (text) =>
                        update(() => amount = double.tryParse(text)),
                  ),
                ),
                Semantics(
                  container: true,
                  identifier: 'edit-meal-portion-unit',
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: 'g', label: Text(s.gramUnit)),
                      ButtonSegment(value: 'ml', label: Text(s.milliliterUnit)),
                    ],
                    selected: {selected},
                    onSelectionChanged: (v) =>
                        update(() => selected = v.single),
                  ),
                ),
              ],
            ),
            actions: [
              Semantics(
                container: true,
                identifier: 'edit-meal-portion-cancel',
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(s.dialogCancelLabel),
                ),
              ),
              Semantics(
                container: true,
                identifier: 'edit-meal-portion-confirm',
                child: FilledButton(
                  onPressed: valid
                      ? () => Navigator.pop(context, (
                          name,
                          (amount: value, unit: selected),
                        ))
                      : null,
                  child: Text(s.addLabel),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (result == null || !context.mounted) return;
    portions[result.$1] = result.$2;
    onChanged();
  }
}
