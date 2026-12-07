import 'dart:async';
import 'package:opennutritracker/features/add_meal/data/food_catalog_updater.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/core/presentation/widgets/add_item_bottom_sheet.dart';
import 'package:opennutritracker/core/presentation/widgets/ambient_canvas.dart';
import 'package:opennutritracker/core/presentation/widgets/demo_mode_banner.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:opennutritracker/core/presentation/widgets/home_drag_delete_scope.dart';
import 'package:opennutritracker/core/presentation/widgets/main_tab_scroll_inset.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/health_rationale_service.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/meal_type_suggester.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/diary/diary_page.dart';
import 'package:opennutritracker/core/presentation/widgets/home_appbar.dart';
import 'package:opennutritracker/features/home/home_page.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/diary_bloc.dart';
import 'package:opennutritracker/core/presentation/widgets/main_appbar.dart';
import 'package:opennutritracker/features/profile/profile_page.dart';
import 'package:opennutritracker/features/trends/presentation/trends_page.dart';
import 'package:opennutritracker/generated/l10n.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _selectedPageIndex = 0;
  Timer? _catalogTimer;
  DateTime? _diaryDate;
  bool _isDemoData = false;
  final HomeDragDeleteController _dragDeleteController =
      HomeDragDeleteController();

  /// Guards against two lifecycle events asking the platform at once. The
  /// platform side clears the flag on read, so a race would not open the
  /// screen twice — but it would spend two channel round trips finding out.
  bool _checkingHealthRationale = false;

  late List<Widget> _bodyPages;
  late List<PreferredSizeWidget> _appbarPages;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadConfigDrivenUi();
    _checkCatalog();
    _catalogTimer = Timer.periodic(
      const Duration(minutes: 10),
      (_) => _checkCatalog(),
    );
  }

  @override
  void dispose() {
    _catalogTimer?.cancel();
    _dragDeleteController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // The activity is singleTop, so Health Connect reaching a process that is
    // already running never rebuilds this screen — a resume is the only signal
    // that an intent arrived.
    if (state == AppLifecycleState.resumed) {
      _maybeOpenHealthRationale();
      _checkCatalog();
    }
  }

  void _checkCatalog() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    if (locator.isRegistered<FoodCatalogUpdater>()) {
      unawaited(locator<FoodCatalogUpdater>().check());
    }
  }

  // Checked once per screen instance rather than kept live — leaving demo mode
  // always replaces this whole screen with the onboarding route (see
  // DemoModeBanner), so there is no in-place transition to react to.
  //
  // The policy-change notice #887 specified is deliberately **not** shown for
  // revision 1. #887's reasoning stands on the record and was not refuted —
  // the corrections name recipients that were always receiving data, so users
  // were under-informed for the whole time rather than recently — but the call
  // was made not to spend a first-launch dialog on it. The mechanism itself is
  // kept, not deleted: `URLConst.policyRevision`, the seeding in
  // `OnboardingBloc.saveOnboardingData` and `PolicyChangeDialog` are all still
  // live and tested, so a future revision that does warrant telling people can
  // restore this by calling the dialog again. What is gone is one call, not
  // the ability to notify.
  Future<void> _loadConfigDrivenUi() async {
    final config = await locator<GetConfigUsecase>().getConfig();
    if (!mounted) return;
    setState(() => _isDemoData = config.isDemoData);
    await _maybeOpenHealthRationale();
  }

  /// Opens the health-sync screen when Health Connect asked the app to explain
  /// what it wants health data for (#927).
  ///
  /// Health Connect starts the app rather than rendering anything itself, so
  /// without this the user is dropped on the diary having asked a question
  /// nothing answered. The screen names the data, says what it is used for,
  /// and links the privacy policy.
  Future<void> _maybeOpenHealthRationale() async {
    if (_checkingHealthRationale) return;
    _checkingHealthRationale = true;
    final bool requested;
    try {
      requested = await HealthRationaleService.consumePendingRequest();
    } finally {
      _checkingHealthRationale = false;
    }
    if (!requested || !mounted) return;
    await Navigator.of(context).pushNamed(NavigationOptions.healthSyncRoute);
  }

  @override
  void didChangeDependencies() {
    _bodyPages = [
      const HomePage(bottomPadding: 96),
      DiaryPage(onDateChanged: (date) => _diaryDate = date),
      const TrendsPage(),
      const ProfilePage(),
    ];
    _appbarPages = [
      const HomeAppbar(),
      MainAppbar(title: S.of(context).diaryLabel, iconData: Icons.book_rounded),
      MainAppbar(
        title: S.of(context).trendsLabel,
        iconData: Icons.insights_rounded,
      ),
      MainAppbar(
        title: S.of(context).youLabel,
        iconData: Icons.account_circle_rounded,
      ),
    ];
    super.didChangeDependencies();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final navHeight =
        64 + (MediaQuery.textScalerOf(context).scale(12) - 12).clamp(0, 16);
    final appBar = _appbarPages[_selectedPageIndex];
    final topInset = _isDemoData
        ? null
        : MediaQuery.paddingOf(context).top +
              appBar.preferredSize.height +
              Dimens.spacing12;
    return HomeDragDeleteHost(
      controller: _dragDeleteController,
      child: AmbientCanvas(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: !_isDemoData,
          extendBody: !_isDemoData,
          appBar: appBar,
          body: Column(
            children: [
              if (_isDemoData) const DemoModeBanner(),
              Expanded(
                child: MainTabScrollInset(
                  top: topInset,
                  child: IndexedStack(
                    index: _selectedPageIndex,
                    children: _bodyPages,
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: ListenableBuilder(
            listenable: _dragDeleteController,
            builder: (context, _) {
              final isDragging =
                  _selectedPageIndex == 0 && _dragDeleteController.isDragging;
              return SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: AnimatedSwitcher(
                    duration: disableAnimations
                        ? Duration.zero
                        : AppMotion.durationShort,
                    switchInCurve: AppMotion.emphasized,
                    switchOutCurve: AppMotion.emphasizedExit,
                    child: isDragging
                        ? _buildDeleteDock(
                            context,
                            navHeight.toDouble(),
                            palette,
                          )
                        : _buildNavDock(context, navHeight.toDouble(), palette),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNavDock(
    BuildContext context,
    double navHeight,
    AppPalette palette,
  ) {
    return Row(
      key: const ValueKey('main-nav-dock'),
      children: [
        Expanded(
          child: GlassSurface(
            key: const ValueKey('main-floating-nav-bar'),
            intensity: GlassIntensity.regular,
            borderRadius: BorderRadius.circular(32),
            child: SizedBox(
              height: navHeight,
              child: Row(
                children: [
                  _NavItem(
                    id: 'nav-home',
                    icon: Icons.home_outlined,
                    selectedIcon: Icons.home_rounded,
                    label: S.of(context).homeLabel,
                    index: 0,
                    selectedIndex: _selectedPageIndex,
                    palette: palette,
                    onTap: _setPage,
                  ),
                  _NavItem(
                    id: 'nav-diary',
                    icon: Icons.book_outlined,
                    selectedIcon: Icons.book_rounded,
                    label: S.of(context).diaryLabel,
                    index: 1,
                    selectedIndex: _selectedPageIndex,
                    palette: palette,
                    onTap: _setPage,
                  ),
                  _NavItem(
                    id: 'nav-trends',
                    icon: Icons.insights_outlined,
                    selectedIcon: Icons.insights_rounded,
                    label: S.of(context).trendsLabel,
                    index: 2,
                    selectedIndex: _selectedPageIndex,
                    palette: palette,
                    onTap: _setPage,
                  ),
                  _NavItem(
                    id: 'nav-you',
                    icon: Icons.account_circle_outlined,
                    selectedIcon: Icons.account_circle_rounded,
                    label: S.of(context).youLabel,
                    index: 3,
                    selectedIndex: _selectedPageIndex,
                    palette: palette,
                    onTap: _setPage,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _addButton(context),
      ],
    );
  }

  Widget _buildDeleteDock(
    BuildContext context,
    double navHeight,
    AppPalette palette,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final s = S.of(context);
    return DragTarget<Object>(
      key: const ValueKey('home-drag-delete-dock'),
      onWillAcceptWithDetails: (_) => true,
      onMove: (_) => HapticFeedback.selectionClick(),
      onAcceptWithDetails: (details) {
        HapticFeedback.mediumImpact();
        unawaited(_dragDeleteController.acceptDrop(details.data));
      },
      builder: (context, candidateData, rejectedData) {
        final hovered = candidateData.isNotEmpty;
        return Semantics(
          identifier: 'home-drag-delete-dock',
          container: true,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.durationShort,
            curve: AppMotion.emphasized,
            height: navHeight,
            decoration: BoxDecoration(
              color: hovered
                  ? scheme.error
                  : scheme.error.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: Colors.white.withValues(alpha: hovered ? 0.58 : 0.34),
                width: hovered ? 1.8 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: scheme.error.withValues(alpha: hovered ? 0.45 : 0.30),
                  blurRadius: hovered ? 24 : 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    hovered
                        ? Icons.delete_forever_rounded
                        : Icons.delete_rounded,
                    size: 26,
                    color: scheme.onError,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      hovered ? s.homeDragDeleteReady : s.homeDragDeleteHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: scheme.onError,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _addButton(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'fab-add-item',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(scheme.primary, Colors.white, 0.14)!,
              scheme.primary,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.primary.withValues(alpha: 0.36),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: SizedBox.square(
          dimension: 58,
          child: FloatingActionButton(
            onPressed: () => _onFabPressed(context),
            tooltip: S.of(context).addLabel,
            backgroundColor: Colors.transparent,
            foregroundColor: scheme.onPrimary,
            elevation: 0,
            focusElevation: 0,
            hoverElevation: 0,
            highlightElevation: 0,
            shape: CircleBorder(
              side: BorderSide(
                color: Colors.white.withValues(alpha: 0.34),
                width: 1.25,
              ),
            ),
            child: const Icon(Icons.add_rounded, size: 26),
          ),
        ),
      ),
    );
  }

  void _setPage(int selectedIndex) {
    _dragDeleteController.endDrag();
    setState(() {
      _selectedPageIndex = selectedIndex;
    });
  }

  Future<void> _onFabPressed(BuildContext context) async {
    final config = await locator<GetConfigUsecase>().getConfig();
    if (!context.mounted) return;
    final day = _selectedPageIndex == 1
        ? (_diaryDate ?? locator<DiaryBloc>().currentDay)
        : locator<HomeBloc>().currentDay;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // A tall sheet (large font) stops below the status bar.
      useSafeArea: true,
      builder: (BuildContext context) {
        return AddItemBottomSheet(
          day: day,
          showActivityTracking: config.showActivityTracking,
          usesImperialUnits: config.usesImperialFoodUnits,
          suggestedType: MealTypeSuggester.suggestFromTime(
            DateTime.now(),
            mealSharesPct: config.mealKcalSharesPct,
          ),
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  final String id;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int index;
  final int selectedIndex;
  final AppPalette palette;
  final void Function(int) onTap;

  const _NavItem({
    required this.id,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.index,
    required this.selectedIndex,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selected = index == selectedIndex;
    final accent = Theme.of(context).colorScheme.primary;
    final color = selected ? accent : palette.textMuted;
    return Expanded(
      child: Semantics(
        identifier: id,
        container: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => onTap(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: 0.13)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    selected ? selectedIcon : icon,
                    color: color,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
