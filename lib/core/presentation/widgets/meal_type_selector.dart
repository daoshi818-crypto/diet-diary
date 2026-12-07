import 'package:flutter/material.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';

class MealTypeSelector extends StatelessWidget {
  final IntakeTypeEntity value;
  final ValueChanged<IntakeTypeEntity>? onChanged;
  final String identifier;

  const MealTypeSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.identifier = 'meal-type-selector',
  });

  String _selectedLabel(BuildContext context) {
    for (final type in AddMealType.values) {
      if (type.getIntakeType() == value) {
        return type.getTypeName(context);
      }
    }
    return AddMealType.breakfastType.getTypeName(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selectedLabel = _selectedLabel(context);

    return Semantics(
      identifier: identifier,
      container: true,
      button: true,
      child: PopupMenuButton<IntakeTypeEntity>(
        enabled: onChanged != null,
        initialValue: value,
        onSelected: (type) => onChanged?.call(type),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: scheme.surface,
        elevation: 6,
        itemBuilder: (menuContext) => [
          for (final type in AddMealType.values)
            PopupMenuItem<IntakeTypeEntity>(
              value: type.getIntakeType(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 20,
                    child: type.getIntakeType() == value
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: scheme.primary,
                          )
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      type.getTypeName(menuContext),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.getIntakeType() == value
                          ? theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.85),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    selectedLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
