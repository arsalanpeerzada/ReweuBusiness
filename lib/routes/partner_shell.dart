import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../features/incidents/bloc/incident_feed_bloc.dart';
import '../theme/app_palette.dart';
import '../theme/app_typography.dart';

/// Persistent 4-tab shell for Reweu Partners:
/// Tab 0: Incidents (primary CMS with live open-incident badge)
/// Tab 1: Reviews (calm customer feedback)
/// Tab 2: Analytics (stacked operational & reputation KPIs)
/// Tab 3: Profile (business switcher, security, language, support)
class PartnerShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const PartnerShell({
    super.key,
    required this.navigationShell,
  });

  void _onTap(int index) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(top: BorderSide(color: palette.border, width: 1)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: palette.surface,
            indicatorColor: palette.primary.withValues(alpha: 0.16),
            surfaceTintColor: Colors.transparent,
            height: 66,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return AppTypography.caption(context).copyWith(
                color: selected ? palette.primary : palette.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                color: selected ? palette.primary : palette.textSecondary,
                size: 23,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onTap,
            destinations: [
              NavigationDestination(
                icon: _IncidentsBadgeIcon(selected: false),
                selectedIcon: _IncidentsBadgeIcon(selected: true),
                label: 'nav.incidents'.tr(),
              ),
              NavigationDestination(
                icon: const Icon(Icons.star_outline_rounded),
                selectedIcon: const Icon(Icons.star_rounded),
                label: 'nav.reviews'.tr(),
              ),
              NavigationDestination(
                icon: const Icon(Icons.insights_outlined),
                selectedIcon: const Icon(Icons.insights_rounded),
                label: 'nav.analytics'.tr(),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline_rounded),
                selectedIcon: const Icon(Icons.person_rounded),
                label: 'nav.profile'.tr(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IncidentsBadgeIcon extends StatelessWidget {
  final bool selected;

  const _IncidentsBadgeIcon({required this.selected});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final icon = Icon(
      selected ? Icons.crisis_alert_rounded : Icons.crisis_alert_outlined,
    );

    return BlocBuilder<IncidentFeedBloc, IncidentFeedState>(
      builder: (context, state) {
        int openCount = 0;
        if (state is IncidentFeedLoaded) {
          openCount = state.incidents
              .where((i) => i.status.toUpperCase() == 'OPEN')
              .length;
        }
        if (openCount <= 0) return icon;

        return Badge(
          backgroundColor: palette.severityCritical,
          textColor: palette.onSeverity,
          label: Text(
            openCount > 99 ? '99+' : '$openCount',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
          ),
          child: icon,
        );
      },
    );
  }
}
