import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../history/history_providers.dart';
import '../history/history_screen.dart';
import '../history_map/history_map_providers.dart';
import 'package:go_router/go_router.dart';

import '../../domain/activity_type.dart';
import '../history/history_filter.dart';
import '../history_map/map_activities.dart';
import '../history_map/map_default_activity.dart';
import '../home/home_providers.dart' show lastActivityTypeProvider;
import '../stats/stats_providers.dart';
import 'history_request.dart';
import 'routes.dart';
import '../share_route/incoming_route_listener.dart';
import '../home/home_screen.dart';
import '../profile/profile_edit_sheet.dart';
import '../settings/settings_screen.dart';
import '../../core/theme/app_shapes.dart';
import '../../core/theme/theme_context.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../home/greeting_selector.dart';
import '../home/greetings.dart';
import 'ride_saved_notice.dart';

/// When a ride is tapped on Home, its id is parked here; the shell switches to
/// the History tab and the History screen scrolls to it, then clears this.
final historyTargetRideProvider = NotifierProvider<HistoryTargetRide, int?>(
  HistoryTargetRide.new,
);

/// The ride id the History tab should scroll to and highlight, or null. Set by
/// Home; History clears it once it has revealed the card.
class HistoryTargetRide extends Notifier<int?> {
  @override
  int? build() => null;

  /// Parks [rideId] as the ride History should scroll to; null clears it.
  void set(int? rideId) => state = rideId;
}

/// How long the shell takes to slide to another tab.
/// Page index of the History tab in the shell's tab list.
const int _historyTab = 1;

const Duration _tabSwitchDuration = Duration(milliseconds: 250);

/// Top-level tab shell: a [PageView] of Home, History and Settings plus a
/// bottom bar. Tabs change through the bar only (a sideways swipe got in the
/// way of the maps); back retraces the visited tabs towards Home, after the
/// History tab had its turn (#32). It also shows the "Ride saved" hint (#75)
/// on whichever tab the rider is on.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final PageController _controller = PageController();

  // Notifiers instead of setState: a shell setState mid-swipe rebuilds the
  // whole PageView (all three pages) during the page animation and visibly
  // stutters. With notifiers, a page change repaints ONLY the bottom bar, and
  // the greeting re-roll ONLY the Home subtree — after the swipe has settled.
  final ValueNotifier<int> _current = ValueNotifier(0);

  // The Home greeting, re-rolled on each landing on Home. Held here, not in
  // HomeScreen: the PageView disposes Home while it's off-screen, and a fresh
  // HomeScreen picking its own greeting showed a new one while Home was still
  // sliding in (and lost the selector's no-repeat cycle). Re-rolled on
  // scroll-settle (not onPageChanged, which fires mid-animation) so Home
  // rebuilds after the swipe finishes, not during.
  final GreetingSelector _greetings = GreetingSelector();
  late final ValueNotifier<int> _greetingIndex = ValueNotifier(
    _greetings.next(skaterGreetingCount),
  );
  int _lastSettledPage = 0;

  /// Tabs visited since the last landing on Home, most recent last. Home is
  /// always the root; revisiting a tab moves it to the top instead of
  /// stacking a duplicate, so the stack never outgrows the tab count.
  final List<int> _tabHistory = [0];

  /// The mounted History tab's back handler (see
  /// [HistoryScreen.onRegisterBackHandler]).
  bool Function()? _historyBack;

  /// The shell's single back handler, so the steps run in a fixed order
  /// (issue #32): the History tab may consume it (leaving selection mode),
  /// then back retraces [_tabHistory] towards Home. Only Home lets the route
  /// pop.
  void _onBack(bool didPop) {
    if (didPop) return;
    if (_current.value == 1 && (_historyBack?.call() ?? false)) return;
    if (_current.value == 1 && _filterFromStats) {
      _reopenStats();
      return;
    }
    if (_tabHistory.length > 1) _tabHistory.removeLast();
    _goToTab(_tabHistory.last);
  }

  /// True while History shows a filter that came from the statistics (#198).
  bool _filterFromStats = false;

  /// The map's activity selection before the statistics narrowed it.
  Set<ActivityType>? _mapActivitiesBefore;

  /// Back from such a History: reset the filter, land on Home and open the
  /// statistics again where the rider left them.
  void _reopenStats() {
    _dropStatsFilter();
    _tabHistory
      ..clear()
      ..add(0);
    context.go(AppRoutes.stats);
    // Home only after the statistics have faded in over History; moving first
    // flashed Home for a moment.
    Future.delayed(routeFadeDuration, () {
      if (mounted) _controller.jumpToPage(0);
    });
  }

  /// The filter set from the statistics is temporary: it goes with the rider
  /// leaving History.
  void _dropStatsFilter() {
    if (!_filterFromStats) return;
    _filterFromStats = false;
    ref.read(historyFilterProvider.notifier).replace(const HistoryFilter());
    ref.read(mapActivitiesProvider.notifier).set(_mapActivitiesBefore);
  }

  void _goToTab(int index) {
    if (index != _historyTab) {
      _dropStatsFilter();
      ref.read(statsReturnProvider.notifier).clear();
    }
    _controller.animateToPage(
      index,
      duration: _tabSwitchDuration,
      curve: Curves.easeOut,
    );
  }

  void _onPageChanged(int index) => _current.value = index;

  /// Fired when the PageView's own scroll settles (depth 0 — inner list
  /// scrolling doesn't bubble in as a page change).
  void _onPageSettled() {
    final page = _controller.page?.round() ?? 0;
    if (page == 0 && _lastSettledPage != 0) {
      _greetingIndex.value = _greetings.next(skaterGreetingCount);
    }
    _lastSettledPage = page;
    _recordVisit(page);
  }

  void _recordVisit(int page) {
    if (page == 0) {
      _tabHistory
        ..clear()
        ..add(0);
    } else if (_tabHistory.last != page) {
      _tabHistory
        ..remove(page)
        ..add(page);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _current.dispose();
    _greetingIndex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    ref.listen(historyFilterRequestProvider, (_, request) {
      if (request == null) return;
      if (!_filterFromStats) {
        _mapActivitiesBefore = ref.read(mapActivitiesProvider);
      }
      _filterFromStats = true;
      // The map keeps its own activity choice; give it the same types, and
      // keep its start-up default from overriding them.
      ref.read(mapActivitiesProvider.notifier).set(request.activities);
      ref
          .read(mapDefaultAppliedProvider.notifier)
          .set(ref.read(lastActivityTypeProvider).value);
      ref.read(historyFilterProvider.notifier).replace(request);
      ref.read(historyMapControllerProvider).setView(HistoryView.list);
      ref.read(historyFilterRequestProvider.notifier).clear();
      _goToTab(_historyTab);
    });
    final tabs = <_TabSpec>[
      _TabSpec(Icons.home, l10n.navHome),
      _TabSpec(Icons.list, l10n.navHistory),
      _TabSpec(Icons.settings, l10n.navSettings),
    ];

    return Scaffold(
      backgroundColor: colors.surface,
      // Shell-level, so the "Ride saved" hint (#75) shows on whichever tab
      // the rider lands on after a notification stop.
      body: IncomingRouteListener(
        child: RideSavedNotice(
          child: NotificationListener<ScrollEndNotification>(
            onNotification: (n) {
              if (n.depth == 0) _onPageSettled();
              return false;
            },
            child: PageView(
              controller: _controller,
              // Tabs change through the navigation bar only: a sideways swipe
              // got in the way of panning and pinching the maps.
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: _onPageChanged,
              children: [
                ValueListenableBuilder<int>(
                  valueListenable: _greetingIndex,
                  builder: (_, greetingIndex, _) => HomeScreen(
                    greetingIndex: greetingIndex,
                    onOpenRide: (rideId) {
                      ref.read(historyTargetRideProvider.notifier).set(rideId);
                      _goToTab(_historyTab);
                    },
                    onAvatarTap: () => showAppBottomSheet<void>(
                      context: context,
                      builder: (_) => const ProfileEditSheet(),
                    ),
                  ),
                ),
                HistoryScreen(onRegisterBackHandler: (h) => _historyBack = h),
                const SettingsScreen(),
              ],
            ),
          ),
        ),
      ),
      // The back scope lives with the bottom bar so a tab change rebuilds
      // only this subtree, not the PageView.
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: _current,
        builder: (_, current, _) => PopScope(
          canPop: current == 0,
          onPopInvokedWithResult: (didPop, _) => _onBack(didPop),
          child: _BottomNav(
            tabs: tabs,
            current: current,
            onTap: _goToTab,
            colors: colors,
          ),
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec(this.icon, this.label);
  final IconData icon;
  final String label;
}

/// Custom bottom bar matching the original: a selected icon sits in a
/// `primaryContainer` pill with `primary` icon+label; unselected uses
/// `subtleText`. A 0.5dp divider tops the bar.
class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.tabs,
    required this.current,
    required this.onTap,
    required this.colors,
  });

  final List<_TabSpec> tabs;
  final int current;
  final ValueChanged<int> onTap;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(
          height: 0.5,
          thickness: 0.5,
          color: colors.onSurfaceVariant.withValues(alpha: 0.2),
        ),
        ColoredBox(
          color: colors.surface,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: _NavItem(
                        spec: tabs[i],
                        selected: i == current,
                        onTap: () => onTap(i),
                        colors: colors,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.spec,
    required this.selected,
    required this.onTap,
    required this.colors,
  });

  final _TabSpec spec;
  final bool selected;
  final VoidCallback onTap;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final tint = selected ? colors.primary : colors.subtleText;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? colors.primaryContainer : Colors.transparent,
              borderRadius: AppShapes.pill,
            ),
            child: Icon(spec.icon, color: tint, semanticLabel: spec.label),
          ),
          const SizedBox(height: 2),
          Text(
            spec.label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: tint),
          ),
        ],
      ),
    );
  }
}
