import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:opennutritracker/core/domain/entity/user_activity_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/swipe_action_row.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// A logged activity, rendered as a grouped row to match the meal rows: an
/// accent icon chip, the activity name and duration, and the burned energy.
class ActivityCard extends StatelessWidget {
  static const double thumbSize = 40;

  final UserActivityEntity activityEntity;
  final Function(BuildContext, UserActivityEntity) onItemLongPressed;
  final Function(BuildContext, UserActivityEntity)? onItemTapped;
  final Function(bool isDragging)? onItemDragCallback;
  final void Function(UserActivityEntity activity, bool isDragging)?
  onItemDragEntityCallback;
  final VoidCallback? onDelete;
  final bool firstListElement;

  const ActivityCard({
    super.key,
    required this.activityEntity,
    required this.onItemLongPressed,
    required this.firstListElement,
    this.onItemTapped,
    this.onItemDragCallback,
    this.onItemDragEntityCallback,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final accent = Theme.of(context).colorScheme.primary;
    final textTheme = Theme.of(context).textTheme;
    final hasDrag =
        onItemDragCallback != null || onItemDragEntityCallback != null;

    final rowContent = InkWell(
      onTap: onItemTapped != null
          ? () => onItemTapped!(context, activityEntity)
          : null,
      onLongPress: !hasDrag
          ? () => onItemLongPressed(context, activityEntity)
          : null,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 10, 9),
        child: Row(
          children: [
            Container(
              width: thumbSize,
              height: thumbSize,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                activityEntity.physicalActivityEntity.displayIcon,
                color: accent,
                size: 22,
              ),
            ),
            const SizedBox(width: Dimens.spacing12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AutoSizeText(
                    activityEntity.physicalActivityEntity.getName(context),
                    style: textTheme.titleSmall?.copyWith(
                      color: palette.textStrong,
                    ),
                    maxLines: 1,
                    minFontSize: 11,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${activityEntity.duration.toInt()} ${S.of(context).minuteShortLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Dimens.spacing8),
            Text(
              EnergyDisplay.formatWithUnit(context, activityEntity.burnedKcal),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium?.copyWith(
                color: palette.textStrong,
                fontWeight: FontWeight.w700,
                fontFeatures: kTabularFigures,
              ),
            ),
            if (onItemTapped != null || onDelete != null) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: palette.textMuted.withValues(alpha: 0.7),
              ),
            ],
          ],
        ),
      ),
    );

    final row = onDelete == null
        ? rowContent
        : SwipeActionRow(
            surfaceColor: palette.surface,
            actions: [
              SwipeActionItem(
                identifier: 'activity-swipe-delete',
                icon: Icons.delete_outline_rounded,
                label: S.of(context).dialogDeleteLabel,
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                onTap: onDelete!,
              ),
            ],
            child: rowContent,
          );

    if (!hasDrag) return row;

    return LongPressDraggable<UserActivityEntity>(
      data: activityEntity,
      onDragStarted: () {
        onItemDragCallback?.call(true);
        onItemDragEntityCallback?.call(activityEntity, true);
      },
      onDragEnd: (_) {
        onItemDragCallback?.call(false);
        onItemDragEntityCallback?.call(activityEntity, false);
      },
      onDraggableCanceled: (velocity, offset) {
        onItemDragCallback?.call(false);
        onItemDragEntityCallback?.call(activityEntity, false);
      },
      feedback: Material(
        color: palette.surface,
        borderRadius: Dimens.borderRadiusM,
        elevation: 8,
        child: SizedBox(
          width: MediaQuery.sizeOf(context).width - Dimens.spacing16 * 2,
          child: Opacity(opacity: 0.9, child: rowContent),
        ),
      ),
      childWhenDragging: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Dimens.spacing12,
          vertical: Dimens.spacing4,
        ),
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            color: palette.surfaceMuted,
            borderRadius: Dimens.borderRadiusM,
            border: Border.all(color: palette.border, width: Dimens.hairline),
          ),
        ),
      ),
      child: row,
    );
  }
}
