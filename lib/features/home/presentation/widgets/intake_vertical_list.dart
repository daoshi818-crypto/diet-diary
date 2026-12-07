import 'package:opennutritracker/features/add_meal/presentation/add_meal_screen.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:opennutritracker/core/data/repository/recipe_repository.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/tracked_day_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_profiles_usecase.dart';
import 'package:opennutritracker/core/presentation/widgets/copy_dialog.dart';
import 'package:opennutritracker/core/presentation/widgets/copy_to_profile_sheet.dart';
import 'package:opennutritracker/core/presentation/widgets/delete_all_dialog.dart';
import 'package:opennutritracker/core/presentation/widgets/intake_card.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/usecase/update_intake_usecase.dart';
import 'package:opennutritracker/core/data/dbo/intake_type_dbo.dart';
import 'package:opennutritracker/core/presentation/widgets/share_qr_dialog.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/core/utils/tracked_day_lock.dart';
import 'package:opennutritracker/core/utils/vertical_list_popup_menu_selections.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/calendar_day_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/diary_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/widgets/diary_sort_type.dart';
import 'package:opennutritracker/features/home/domain/entity/shared_meal_payload.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/features/home/presentation/screens/import_meal_scanner_screen.dart';
import 'package:opennutritracker/features/home/presentation/widgets/shared_meal_import_dialogs.dart';
import 'package:opennutritracker/features/home/presentation/widgets/shared_meal_importer.dart';
import 'package:opennutritracker/features/meal_detail/presentation/bloc/meal_detail_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';

class IntakeVerticalList extends StatefulWidget {
  final DateTime day;
  final String title;
  final IconData listIcon;
  final AddMealType addMealType;
  final List<IntakeEntity> intakeList;
  final bool usesImperialUnits;
  final bool showMealMacros;
  final Function(IntakeEntity intake, TrackedDayEntity? trackedDayEntity)
  onDeleteIntakeCallback;
  final Function(BuildContext, IntakeEntity)? onItemLongPressedCallback;
  final Function(bool)? onItemDragCallback;
  final void Function(IntakeEntity intake, bool isDragging)?
  onItemDragEntityCallback;
  final Function(BuildContext, IntakeEntity, bool)? onItemTappedCallback;
  final Function(
    IntakeEntity intake,
    TrackedDayEntity? trackedDayEntity,
    AddMealType? type,
  )?
  onCopyIntakeCallback;
  final TrackedDayEntity? trackedDayEntity;
  // #150: optional recommended kcal target for this meal section. When
  // supplied and > 0, the section header shows "consumed / target kcal" so
  // someone scanning the day can see at a glance whether breakfast (or any
  // other meal) sat inside the share they had planned for it.
  final double? mealKcalTarget;

  /// Current sort applied to [intakeList]. When non-null (and
  /// [onSortTypeChanged] is also provided), a small sort menu is rendered in
  /// the section header. Callers are responsible for sorting [intakeList]
  /// before it reaches the widget — this field only drives the menu's
  /// highlighted selection.
  final DiarySortType? sortType;

  /// Called when the user picks a new sort option from the section header.
  /// When null, the sort menu is hidden.
  final ValueChanged<DiarySortType>? onSortTypeChanged;

  const IntakeVerticalList({
    super.key,
    required this.day,
    required this.title,
    required this.listIcon,
    required this.addMealType,
    required this.intakeList,
    required this.usesImperialUnits,
    this.showMealMacros = true,
    required this.onDeleteIntakeCallback,
    this.onItemLongPressedCallback,
    this.onItemDragCallback,
    this.onItemDragEntityCallback,
    this.onItemTappedCallback,
    this.onCopyIntakeCallback,
    this.trackedDayEntity,
    this.mealKcalTarget,
    this.sortType,
    this.onSortTypeChanged,
  });

  /// Whether a meal section is rendered on Home and in the Diary. A 0 % share
  /// hides an empty section the user opted out of (OMAD, two-meal), but one
  /// that already holds intakes always shows: otherwise those entries count
  /// toward the day's totals with no way to see, edit or delete them (#1305).
  static bool isShown({
    required int sharePct,
    required List<IntakeEntity> intakes,
  }) => sharePct > 0 || intakes.isNotEmpty;

  @override
  State<IntakeVerticalList> createState() => _IntakeVerticalListState();
}

class _IntakeVerticalListState extends State<IntakeVerticalList> {
  late MealDetailBloc _mealDetailBloc;
  late HomeBloc _homeBloc;

  @override
  void initState() {
    _mealDetailBloc = locator<MealDetailBloc>();
    _homeBloc = locator<HomeBloc>();
    super.initState();
  }

  double get totalKcal {
    return widget.intakeList.fold(
      0,
      (previousValue, element) => previousValue + element.totalKcal,
    );
  }

  double get totalCarbsGram {
    return widget.intakeList.fold(
      0,
      (previousValue, element) => previousValue + element.totalCarbsGram,
    );
  }

  double get totalFatsGram {
    return widget.intakeList.fold(
      0,
      (previousValue, element) => previousValue + element.totalFatsGram,
    );
  }

  double get totalProteinsGram {
    return widget.intakeList.fold(
      0,
      (previousValue, element) => previousValue + element.totalProteinsGram,
    );
  }

  // #150: only show a header when we have something to say — either some
  // food was logged, or a recommended target exists so the section can read
  // "0 / 600 kcal" before anything is logged.
  bool get _hasMealKcalTarget =>
      widget.mealKcalTarget != null && widget.mealKcalTarget! > 0;

  bool get _shouldShowHeaderSummary => totalKcal > 0 || _hasMealKcalTarget;

  (String, String?) _buildHeaderSummary(BuildContext context) {
    final consumed = EnergyDisplay.formatValue(context, totalKcal);
    final kcalLine = _hasMealKcalTarget
        ? S
              .of(context)
              .diaryMealKcalConsumedOfTarget(
                consumed,
                EnergyDisplay.formatValue(context, widget.mealKcalTarget!),
              )
        : EnergyDisplay.formatWithUnit(context, totalKcal);
    if (widget.showMealMacros && totalKcal > 0) {
      return (
        kcalLine,
        '${totalCarbsGram.toInt()} ${S.of(context).carbsLabelShort}  '
            '${totalFatsGram.toInt()} ${S.of(context).fatLabelShort}  '
            '${totalProteinsGram.toInt()} ${S.of(context).proteinLabelShort}',
      );
    }
    return (kcalLine, null);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final accent = Theme.of(context).colorScheme.primary;
    final textTheme = Theme.of(context).textTheme;
    final summary = _shouldShowHeaderSummary
        ? _buildHeaderSummary(context)
        : widget.intakeList.isEmpty
        ? (S.of(context).loggingMealEmpty, null)
        : null;
    final hasIntakes = widget.intakeList.isNotEmpty;
    final largeText = MediaQuery.textScalerOf(context).scale(12) > 18;
    final hasSort = widget.onSortTypeChanged != null && hasIntakes;
    final addLabel = S.of(context).loggingRecordMeal;
    void addFood() => Navigator.of(context).pushNamed(
      NavigationOptions.addMealRoute,
      arguments: AddMealScreenArguments(widget.addMealType, widget.day),
    );

    Widget summaryText(String text, {int? maxLines}) => Text(
      text,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimens.spacing16,
        vertical: Dimens.spacing4,
      ),
      child: DragTarget<IntakeEntity>(
        onWillAcceptWithDetails: (details) =>
            details.data.type != widget.addMealType.getIntakeType(),
        onAcceptWithDetails: (details) => _onItemDropped(details.data),
        builder: (context, candidateData, rejectedData) => AppCard(
          variant: AppCardVariant.outlined,
          borderRadius: 24,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ColoredBox(
                color: candidateData.isNotEmpty
                    ? accent.withValues(alpha: 0.12)
                    : Colors.transparent,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final hasSortColumn = widget.onSortTypeChanged != null;
                      final showAddLabel =
                          !largeText &&
                          constraints.maxWidth >= (hasSortColumn ? 390 : 325);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  widget.listIcon,
                                  size: 18,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(width: Dimens.spacing8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleMedium?.copyWith(
                                        color: palette.textStrong,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (!largeText && summary != null)
                                      summaryText(summary.$1, maxLines: 1),
                                    if (!largeText && summary?.$2 != null)
                                      summaryText(summary!.$2!),
                                  ],
                                ),
                              ),
                              if (hasSort)
                                SizedBox(
                                  width: 48,
                                  child: _buildSortMenu(context),
                                ),
                              Semantics(
                                identifier: 'intake-section-add',
                                container: true,
                                child: showAddLabel
                                    ? FilledButton.tonalIcon(
                                        onPressed: addFood,
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 18,
                                        ),
                                        label: Text(addLabel),
                                        style: FilledButton.styleFrom(
                                          foregroundColor: accent,
                                          backgroundColor: accent.withValues(
                                            alpha: 0.12,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                        ),
                                      )
                                    : IconButton.filledTonal(
                                        tooltip: addLabel,
                                        onPressed: addFood,
                                        style: IconButton.styleFrom(
                                          foregroundColor: accent,
                                          backgroundColor: accent.withValues(
                                            alpha: 0.12,
                                          ),
                                        ),
                                        icon: const Icon(Icons.add_rounded),
                                      ),
                              ),
                              Semantics(
                                identifier: 'intake-section-menu',
                                // Tight bounds: without this the node inherits the flex
                                // Row's full-width box and coordinate taps miss the button.
                                container: true,
                                child: PopupMenuButton<VerticalListPopupMenuSelections>(
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    color: palette.textMuted,
                                  ),
                                  shape: Dimens.shapeM,
                                  onSelected: (VerticalListPopupMenuSelections selection) async {
                                    // The section as it was when the menu was used: the
                                    // Diary can move on to another day while a dialog is
                                    // open (#1360), rebuilding this list for that day.
                                    final intakes = widget.intakeList;
                                    final onDeleteIntake =
                                        widget.onDeleteIntakeCallback;
                                    final trackedDay = widget.trackedDayEntity;
                                    switch (selection) {
                                      case VerticalListPopupMenuSelections
                                          .onCopy:
                                        final copyDialog = CopyDialog(
                                          initialValue: widget.addMealType,
                                        );
                                        final selectedMealType =
                                            await showDialog<AddMealType>(
                                              context: context,
                                              builder: (context) => copyDialog,
                                            );
                                        if (selectedMealType != null) {
                                          for (IntakeEntity intake in intakes) {
                                            widget.onCopyIntakeCallback!(
                                              intake,
                                              null,
                                              selectedMealType,
                                            );
                                          }
                                        }
                                        break;
                                      case VerticalListPopupMenuSelections
                                          .onDelete:
                                        final shouldDeleteIntakes =
                                            await showDialog<bool>(
                                              context: context,
                                              builder: (context) =>
                                                  const DeleteAllDialog(),
                                            );
                                        if (shouldDeleteIntakes == true) {
                                          for (IntakeEntity intake in intakes) {
                                            onDeleteIntake(intake, trackedDay);
                                          }
                                          break;
                                        }
                                      case VerticalListPopupMenuSelections
                                          .onShare:
                                        if (context.mounted) {
                                          await _shareIntakes(
                                            intakes,
                                            title: S.of(context).shareMealLabel,
                                            fileBaseName: 'meal_qr',
                                          );
                                        }
                                      case VerticalListPopupMenuSelections
                                          .onImport:
                                        if (context.mounted) {
                                          Navigator.of(context).pushNamed(
                                            NavigationOptions
                                                .importMealScannerRoute,
                                            arguments:
                                                ImportMealScannerArguments(
                                                  widget.addMealType
                                                      .getIntakeType(),
                                                  widget.addMealType,
                                                  widget.day,
                                                ),
                                          );
                                        }
                                      case VerticalListPopupMenuSelections
                                          .onImportCode:
                                        final payload =
                                            await showDialog<SharedMealPayload>(
                                              context: context,
                                              builder: (_) =>
                                                  const SharedMealCodeDialog(),
                                            );
                                        if (payload != null &&
                                            context.mounted) {
                                          final imported =
                                              await SharedMealImporter(
                                                context,
                                                widget.addMealType
                                                    .getIntakeType(),
                                                widget.addMealType,
                                                widget.day,
                                              ).importPayload(payload);
                                          if (imported && context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  S
                                                      .of(context)
                                                      .importMealSuccessLabel,
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                    }
                                  },
                                  itemBuilder: (BuildContext context) =>
                                      <
                                        PopupMenuEntry<
                                          VerticalListPopupMenuSelections
                                        >
                                      >[
                                        if (widget.onCopyIntakeCallback !=
                                                null &&
                                            totalKcal > 0)
                                          PopupMenuItem<
                                            VerticalListPopupMenuSelections
                                          >(
                                            value:
                                                VerticalListPopupMenuSelections
                                                    .onCopy,
                                            child: Text(
                                              S.of(context).dialogCopyLabel,
                                            ),
                                          ),
                                        if (totalKcal > 0)
                                          PopupMenuItem<
                                            VerticalListPopupMenuSelections
                                          >(
                                            value:
                                                VerticalListPopupMenuSelections
                                                    .onDelete,
                                            child: Text(
                                              S.of(context).deleteAllLabel,
                                            ),
                                          ),
                                        if (totalKcal > 0)
                                          PopupMenuItem<
                                            VerticalListPopupMenuSelections
                                          >(
                                            value:
                                                VerticalListPopupMenuSelections
                                                    .onShare,
                                            child: Text(
                                              S.of(context).shareMealLabel,
                                            ),
                                          ),
                                        PopupMenuItem<
                                          VerticalListPopupMenuSelections
                                        >(
                                          value: VerticalListPopupMenuSelections
                                              .onImport,
                                          child: Text(
                                            S.of(context).importMealLabel,
                                          ),
                                        ),
                                        PopupMenuItem<
                                          VerticalListPopupMenuSelections
                                        >(
                                          value: VerticalListPopupMenuSelections
                                              .onImportCode,
                                          child: Semantics(
                                            identifier:
                                                'intake-import-meal-code',
                                            child: Text(
                                              S.of(context).pasteCodeLabel,
                                            ),
                                          ),
                                        ),
                                      ],
                                ),
                              ),
                            ],
                          ),
                          if (largeText && summary != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 40,
                              ),
                              child: summaryText(summary.$1),
                            ),
                          if (largeText && summary?.$2 != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 40,
                              ),
                              child: summaryText(summary!.$2!),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (hasIntakes)
                Divider(
                  height: 1,
                  thickness: Dimens.hairline,
                  color: palette.border,
                ),
              for (final (index, intakeEntity)
                  in widget.intakeList.indexed) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    thickness: Dimens.hairline,
                    color: palette.border,
                  ),
                LongPressDraggable<IntakeEntity>(
                  key: ValueKey(intakeEntity.id),
                  data: intakeEntity,
                  onDragStarted: () {
                    widget.onItemDragCallback?.call(true);
                    widget.onItemDragEntityCallback?.call(intakeEntity, true);
                  },
                  onDragEnd: (_) {
                    widget.onItemDragCallback?.call(false);
                    widget.onItemDragEntityCallback?.call(intakeEntity, false);
                  },
                  onDraggableCanceled: (_, _) {
                    widget.onItemDragCallback?.call(false);
                    widget.onItemDragEntityCallback?.call(intakeEntity, false);
                  },
                  feedback: Material(
                    color: palette.surface,
                    borderRadius: Dimens.borderRadiusM,
                    elevation: 8,
                    child: SizedBox(
                      width:
                          MediaQuery.sizeOf(context).width -
                          Dimens.spacing16 * 2,
                      child: Opacity(
                        opacity: 0.9,
                        child: IntakeCard(
                          key: ValueKey('fb-${intakeEntity.id}'),
                          intake: intakeEntity,
                          firstListElement: false,
                          usesImperialUnits: widget.usesImperialUnits,
                          sortType: widget.sortType,
                        ),
                      ),
                    ),
                  ),
                  childWhenDragging: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Dimens.spacing16,
                      vertical: Dimens.spacing4,
                    ),
                    child: Container(
                      height: 76,
                      decoration: BoxDecoration(
                        color: palette.surfaceMuted,
                        borderRadius: Dimens.borderRadiusM,
                        border: Border.all(
                          color: palette.border,
                          width: Dimens.hairline,
                        ),
                      ),
                    ),
                  ),
                  child: IntakeCard(
                    key: ValueKey(intakeEntity.id),
                    intake: intakeEntity,
                    onItemLongPressed: widget.onItemLongPressedCallback,
                    onItemTapped: widget.onItemTappedCallback,
                    onChangeMealType: (type) =>
                        _changeMealType(intakeEntity, type),
                    onShare: () => _shareIntakes(
                      [intakeEntity],
                      title: S.of(context).shareFoodLabel,
                      fileBaseName: 'food_qr',
                    ),
                    onDelete: () => widget.onDeleteIntakeCallback(
                      intakeEntity,
                      widget.trackedDayEntity,
                    ),
                    firstListElement: false,
                    usesImperialUnits: widget.usesImperialUnits,
                    sortType: widget.sortType,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareIntakes(
    List<IntakeEntity> intakes, {
    required String title,
    required String fileBaseName,
  }) async {
    final code = SharedMealPayload.fromIntakeList(
      intakes,
      recipeRepository: locator<RecipeRepository>(),
    ).toJsonString();
    final hasOtherProfiles =
        locator<GetProfilesUsecase>().getProfiles().length > 1;
    await showDialog(
      context: context,
      builder: (_) => ShareQrDialog(
        title: title,
        code: code,
        fileBaseName: fileBaseName,
        onCopyToProfile: hasOtherProfiles
            ? () => showCopyToProfileSheet(context, intakes)
            : null,
      ),
    );
  }

  Widget _buildSortMenu(BuildContext context) {
    final current = widget.sortType ?? DiarySortType.timeAdded;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    return Semantics(
      identifier: 'diary-section-sort-menu',
      child: PopupMenuButton<DiarySortType>(
        tooltip: S.of(context).diarySortByLabel,
        icon: Icon(Icons.sort_rounded, color: palette.textMuted),
        shape: Dimens.shapeM,
        initialValue: current,
        onSelected: (sort) => widget.onSortTypeChanged?.call(sort),
        itemBuilder: (context) => <PopupMenuEntry<DiarySortType>>[
          CheckedPopupMenuItem<DiarySortType>(
            value: DiarySortType.timeAdded,
            checked: current == DiarySortType.timeAdded,
            child: Text(S.of(context).diarySortByTime),
          ),
          CheckedPopupMenuItem<DiarySortType>(
            value: DiarySortType.kcal,
            checked: current == DiarySortType.kcal,
            child: Text(S.of(context).diarySortByKcal),
          ),
          CheckedPopupMenuItem<DiarySortType>(
            value: DiarySortType.protein,
            checked: current == DiarySortType.protein,
            child: Text(S.of(context).diarySortByProtein),
          ),
          CheckedPopupMenuItem<DiarySortType>(
            value: DiarySortType.carbs,
            checked: current == DiarySortType.carbs,
            child: Text(S.of(context).diarySortByCarbs),
          ),
          CheckedPopupMenuItem<DiarySortType>(
            value: DiarySortType.fat,
            checked: current == DiarySortType.fat,
            child: Text(S.of(context).diarySortByFat),
          ),
        ],
      ),
    );
  }

  Future<void> _changeMealType(
    IntakeEntity intake,
    IntakeTypeEntity type,
  ) async {
    await withTrackedDayLockOnProfile(() async {
      await locator<UpdateIntakeUsecase>().updateIntake(intake.id, {
        'type': IntakeTypeDBO.fromIntakeTypeEntity(type),
      });
    });
    locator<HomeBloc>().add(const LoadItemsEvent());
    locator<DiaryBloc>().add(const LoadDiaryYearEvent());
    locator<CalendarDayBloc>().add(const RefreshCalendarDayEvent());
  }

  Future<void> _onItemDropped(IntakeEntity entity) async {
    // One move under one tracked-day lock (#1317): taken apart, a profile
    // switch queued during the add could run before the delete, which
    // would then debit the incoming profile and leave the outgoing one
    // with the entry in both meals. The refreshes below wait for both,
    // so Home does not reload with the entry in both meals either.
    await withTrackedDayLockOnProfile(() async {
      await _mealDetailBloc.addIntake(
        context,
        entity.unit,
        entity.amount.toString(),
        widget.addMealType.getIntakeType(),
        entity.meal,
        entity.dateTime,
      );
      await _homeBloc.deleteIntakeItem(entity);
    });

    // Refresh Home Page
    locator<HomeBloc>().add(const LoadItemsEvent());

    // Refresh Diary Page
    locator<DiaryBloc>().add(const LoadDiaryYearEvent());
    locator<CalendarDayBloc>().add(RefreshCalendarDayEvent());
  }
}
