import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:opennutritracker/core/domain/entity/user_activity_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/activity_card.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/presentation/widgets/share_qr_dialog.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/add_activity/presentation/add_activity_screen.dart';
import 'package:opennutritracker/features/home/domain/entity/shared_activity_payload.dart';
import 'package:opennutritracker/generated/l10n.dart';

enum _ActivityPopupMenuSelection { onCopy, onShare, onImport }

class ActivityVerticalList extends StatefulWidget {
  final DateTime day;
  final String title;
  final List<UserActivityEntity> userActivityList;
  final Function(BuildContext, UserActivityEntity) onItemLongPressedCallback;
  final Function(BuildContext, UserActivityEntity)? onItemTappedCallback;
  final Function(bool isDragging)? onItemDragCallback;
  final void Function(UserActivityEntity activity, bool isDragging)?
  onItemDragEntityCallback;
  final void Function(UserActivityEntity activity)? onDeleteActivityCallback;
  final Function(UserActivityEntity)? onCopyActivityCallback;

  const ActivityVerticalList({
    super.key,
    required this.day,
    required this.title,
    required this.userActivityList,
    required this.onItemLongPressedCallback,
    this.onItemTappedCallback,
    this.onItemDragCallback,
    this.onItemDragEntityCallback,
    this.onDeleteActivityCallback,
    this.onCopyActivityCallback,
  });

  @override
  State<ActivityVerticalList> createState() => _ActivityVerticalListState();
}

class _ActivityVerticalListState extends State<ActivityVerticalList> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final palette = theme.brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final totalBurnedKcal = widget.userActivityList.fold<double>(
      0,
      (sum, activity) => sum + activity.burnedKcal,
    );
    final hasActivities = widget.userActivityList.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimens.spacing16,
        vertical: Dimens.spacing4,
      ),
      child: AppCard(
        variant: AppCardVariant.outlined,
        borderRadius: 24,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            ColoredBox(
              color: Colors.transparent,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        UserActivityEntity.getIconData(),
                        size: 18,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: Dimens.spacing8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AutoSizeText(
                            widget.title,
                            maxLines: 1,
                            minFontSize: 14,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: palette.textStrong,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            EnergyDisplay.formatWithUnit(
                              context,
                              totalBurnedKcal,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: palette.textMuted,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      identifier: 'activity-section-add',
                      container: true,
                      child: IconButton.filledTonal(
                        tooltip: S.of(context).addToSectionLabel(widget.title),
                        onPressed: () => Navigator.of(context).pushNamed(
                          NavigationOptions.addActivityRoute,
                          arguments: AddActivityScreenArguments(
                            day: widget.day,
                          ),
                        ),
                        style: IconButton.styleFrom(
                          foregroundColor: accent,
                          backgroundColor: accent.withValues(alpha: 0.12),
                        ),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ),
                    Semantics(
                      identifier: 'activity-section-menu',
                      container: true,
                      child: PopupMenuButton<_ActivityPopupMenuSelection>(
                        icon: Icon(
                          Icons.more_vert_rounded,
                          color: palette.textMuted,
                        ),
                        shape: Dimens.shapeM,
                        onSelected: (_ActivityPopupMenuSelection selection) async {
                          switch (selection) {
                            case _ActivityPopupMenuSelection.onCopy:
                              for (final activity in widget.userActivityList) {
                                widget.onCopyActivityCallback!(activity);
                              }
                            case _ActivityPopupMenuSelection.onShare:
                              if (context.mounted) {
                                final code =
                                    SharedActivityPayload.fromUserActivityList(
                                      widget.userActivityList,
                                    ).toJsonString();
                                await showDialog(
                                  context: context,
                                  builder: (_) => ShareQrDialog(
                                    title: S.of(context).shareActivityLabel,
                                    code: code,
                                    fileBaseName: 'workout_qr',
                                  ),
                                );
                              }
                            case _ActivityPopupMenuSelection.onImport:
                              if (context.mounted) {
                                Navigator.of(context).pushNamed(
                                  NavigationOptions.importActivityScannerRoute,
                                );
                              }
                          }
                        },
                        itemBuilder: (BuildContext context) =>
                            <PopupMenuEntry<_ActivityPopupMenuSelection>>[
                              if (widget.onCopyActivityCallback != null &&
                                  widget.userActivityList.isNotEmpty)
                                PopupMenuItem<_ActivityPopupMenuSelection>(
                                  value: _ActivityPopupMenuSelection.onCopy,
                                  child: Text(S.of(context).dialogCopyLabel),
                                ),
                              if (widget.userActivityList.isNotEmpty)
                                PopupMenuItem<_ActivityPopupMenuSelection>(
                                  value: _ActivityPopupMenuSelection.onShare,
                                  child: Text(S.of(context).shareActivityLabel),
                                ),
                              PopupMenuItem<_ActivityPopupMenuSelection>(
                                value: _ActivityPopupMenuSelection.onImport,
                                child: Text(S.of(context).importActivityLabel),
                              ),
                            ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (hasActivities)
              Divider(
                height: 1,
                thickness: Dimens.hairline,
                color: palette.border,
              ),
            for (final (index, userActivity)
                in widget.userActivityList.indexed) ...[
              if (index > 0)
                Divider(
                  height: 1,
                  thickness: Dimens.hairline,
                  color: palette.border,
                ),
              ActivityCard(
                activityEntity: userActivity,
                onItemLongPressed: widget.onItemLongPressedCallback,
                onItemTapped: widget.onItemTappedCallback,
                onItemDragCallback: widget.onItemDragCallback,
                onItemDragEntityCallback: widget.onItemDragEntityCallback,
                onDelete: widget.onDeleteActivityCallback == null
                    ? null
                    : () => widget.onDeleteActivityCallback!(userActivity),
                firstListElement: index == 0,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
