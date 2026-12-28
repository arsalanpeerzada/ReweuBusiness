import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/storage/storage_service.dart';
import '../../../data/models/incident_analytics.dart';
import '../../../data/models/review.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../theme/app_palette.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../bloc/incident_analytics_cubit.dart';

class IncidentAnalyticsScreen extends StatefulWidget {
  final int businessId;
  final VoidCallback? onSwitchToIncidents;
  final VoidCallback? onSwitchToReviews;

  const IncidentAnalyticsScreen({
    super.key,
    required this.businessId,
    this.onSwitchToIncidents,
    this.onSwitchToReviews,
  });

  @override
  State<IncidentAnalyticsScreen> createState() => _IncidentAnalyticsScreenState();
}

class _IncidentAnalyticsScreenState extends State<IncidentAnalyticsScreen> {
  late final IncidentAnalyticsCubit _cubit;

  int _resolvedBusinessId() {
    if (widget.businessId > 0) return widget.businessId;
    return context.read<StorageService>().getBusinessId() ?? 0;
  }

  @override
  void initState() {
    super.initState();
    _cubit = IncidentAnalyticsCubit(
      context.read<IncidentRepository>(),
      reviewRepository: context.read<ReviewRepository>(),
      businessId: _resolvedBusinessId(),
    )..load();
  }

  @override
  void didUpdateWidget(covariant IncidentAnalyticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final id = _resolvedBusinessId();
    if (id > 0 && id != _cubit.businessId) {
      _cubit.load(null, id);
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: _AnalyticsView(
        onSwitchToIncidents: widget.onSwitchToIncidents,
        onSwitchToReviews: widget.onSwitchToReviews,
      ),
    );
  }
}

/// Formats a duration in minutes as "45m", "3h 20m" or "2d 4h".
String formatMinutes(int minutes) {
  if (minutes <= 0) return '0m';
  if (minutes < 60) return 'time.short_minutes'.tr(args: ['$minutes']);
  final hours = minutes ~/ 60;
  if (hours < 24) {
    final rem = minutes % 60;
    return rem == 0
        ? 'time.short_hours'.tr(args: ['$hours'])
        : 'time.short_hours_minutes'.tr(args: ['$hours', '$rem']);
  }
  final days = hours ~/ 24;
  final remHours = hours % 24;
  return remHours == 0
      ? 'time.short_days'.tr(args: ['$days'])
      : 'time.short_days_hours'.tr(args: ['$days', '$remHours']);
}

class _AnalyticsView extends StatelessWidget {
  final VoidCallback? onSwitchToIncidents;
  final VoidCallback? onSwitchToReviews;

  const _AnalyticsView({
    this.onSwitchToIncidents,
    this.onSwitchToReviews,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text('analytics.title'.tr(), style: AppTypography.h2(context)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'common.refresh'.tr(),
            onPressed: () {
              final id = context.read<StorageService>().getBusinessId();
              context.read<IncidentAnalyticsCubit>().load(null, id);
            },
          ),
        ],
      ),
      body: BlocBuilder<IncidentAnalyticsCubit, IncidentAnalyticsState>(
        builder: (context, state) {
          return RefreshIndicator(
            color: palette.primary,
            onRefresh: () {
              final id = context.read<StorageService>().getBusinessId();
              return context.read<IncidentAnalyticsCubit>().load(null, id);
            },
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.spaceMD),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _PeriodSelector(selected: state.period),
                const SizedBox(height: 14),
                if (state.isLoading && state.data == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 80),
                    child: Center(child: CircularProgressIndicator(color: palette.primary)),
                  )
                else if (state.error != null)
                  _ErrorView(message: state.error!)
                else if (state.data != null) ...[
                  if (state.isLoading)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(color: palette.primary, minHeight: 2),
                    ),
                  if (state.data!.openIncidents > 0 || state.data!.agedOpenIncidents > 0) ...[
                    _SlaAlertStrip(
                      openCount: state.data!.openIncidents,
                      agedCount: state.data!.agedOpenIncidents,
                      onAction: onSwitchToIncidents ?? () => context.go('/incidents'),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _KpiGrid(data: state.data!, reviewStats: state.reviewStats),
                  const SizedBox(height: 16),
                  _SeverityTrend(points: state.data!.severityTrend),
                  if (state.reviewStats != null && state.reviewStats!.totalReviews > 0) ...[
                    const SizedBox(height: 16),
                    _RatingBreakdownCard(
                      stats: state.reviewStats!,
                      onViewReviews: onSwitchToReviews ?? () => context.go('/reviews'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  _PerformanceTable(
                    title: 'analytics.by_branch'.tr(),
                    nameHeader: 'common.branch'.tr(),
                    rows: state.data!.locationPerformance,
                  ),
                  const SizedBox(height: 16),
                  _PerformanceTable(
                    title: 'analytics.by_staff'.tr(),
                    nameHeader: 'analytics.staff'.tr(),
                    rows: state.data!.staffPerformance,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  final AnalyticsPeriod selected;

  const _PeriodSelector({required this.selected});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SegmentedButton<AnalyticsPeriod>(
      showSelectedIcon: false,
      segments: [
        for (final p in AnalyticsPeriod.values)
          ButtonSegment(
            value: p,
            label: Text(
              p == AnalyticsPeriod.year1
                  ? 'analytics.last_year'.tr()
                  : 'analytics.last_days'.tr(args: ['${p.days}']),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {selected},
      onSelectionChanged: (val) {
        HapticFeedback.selectionClick();
        context.read<IncidentAnalyticsCubit>().load(val.first);
      },
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? palette.primary : palette.surfaceContainer),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? palette.onPrimary : palette.textPrimary),
      ),
    );
  }
}

class _SlaAlertStrip extends StatelessWidget {
  final int openCount;
  final int agedCount;
  final VoidCallback onAction;

  const _SlaAlertStrip({
    required this.openCount,
    required this.agedCount,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasAged = agedCount > 0;
    final accent = hasAged ? palette.severityCritical : palette.severityHigh;
    final bg = hasAged ? palette.severityCriticalContainer : palette.severityHighContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.bolt_rounded, size: 18, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hasAged
                  ? 'analytics.sla_aged_alert'.tr(args: ['$agedCount', '$openCount'])
                  : 'analytics.sla_open_alert'.tr(args: ['$openCount']),
              style: AppTypography.bodySmall(context).copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: palette.textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onAction,
            child: Text(
              'analytics.sla_fix_cta'.tr(),
              style: AppTypography.bodySmall(context).copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  final IncidentAnalytics data;
  final PartnerReviewStats? reviewStats;

  const _KpiGrid({required this.data, this.reviewStats});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final percent = NumberFormat.percentPattern(Localizations.localeOf(context).toString())
        .format(data.resolutionRate);
    final tiles = <Widget>[
      _KpiTile(
        label: 'analytics.total_incidents'.tr(),
        value: '${data.totalIncidents}',
        icon: Icons.report_outlined,
        accent: palette.textPrimary,
      ),
      _KpiTile(
        label: 'analytics.resolution_rate'.tr(),
        value: percent,
        icon: Icons.task_alt_outlined,
        accent: palette.sentimentExcellent,
        progress: data.resolutionRate.clamp(0.0, 1.0),
      ),
      _KpiTile(
        label: 'analytics.mtta'.tr(),
        value: formatMinutes(data.avgReviewTimeMinutes),
        icon: Icons.visibility_outlined,
        accent: palette.brandText,
      ),
      _KpiTile(
        label: 'analytics.mttr'.tr(),
        value: formatMinutes(data.avgResolveTimeMinutes),
        icon: Icons.timer_outlined,
        accent: palette.sentimentGood,
      ),
      if (reviewStats != null) ...[
        _KpiTile(
          label: 'analytics.avg_rating'.tr(),
          value: reviewStats!.totalReviews > 0
              ? '★ ${reviewStats!.averageRating.toStringAsFixed(1)}'
              : '—',
          icon: Icons.star_outline_rounded,
          accent: reviewStats!.totalReviews > 0
              ? palette.colorForRating(reviewStats!.averageRating)
              : palette.textSecondary,
        ),
        _KpiTile(
          label: 'analytics.mood_index'.tr(),
          value: reviewStats!.totalReviews > 0
              ? '${reviewStats!.moodIndex.toStringAsFixed(0)}%'
              : '—',
          icon: Icons.sentiment_satisfied_alt_outlined,
          accent: palette.textPrimary,
        ),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 3 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final t in tiles) SizedBox(width: width, child: t)],
        );
      },
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? accent;
  final double? progress;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final valueColor = accent ?? palette.textPrimary;
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
          border: Border.all(
            color: palette.border,
            width: Theme.of(context).brightness == Brightness.light ? 0.5 : 1.0,
          ),
          boxShadow: Theme.of(context).brightness == Brightness.light
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: valueColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.caption(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                style: AppTypography.metricValue(context).copyWith(
                  fontSize: 24,
                  color: valueColor,
                ),
              ),
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: palette.surfaceContainer,
                  valueColor: AlwaysStoppedAnimation<Color>(valueColor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RatingBreakdownCard extends StatelessWidget {
  final PartnerReviewStats stats;
  final VoidCallback onViewReviews;

  const _RatingBreakdownCard({
    required this.stats,
    required this.onViewReviews,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceMD),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'analytics.rating_breakdown'.tr(),
                  style: AppTypography.h3(context),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: palette.brandText,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onViewReviews,
                child: Text(
                  'analytics.view_reviews'.tr(),
                  style: AppTypography.bodySmall(context).copyWith(
                    color: palette.brandText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final star in const [5, 4, 3, 2, 1]) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      '$star★',
                      style: AppTypography.bodySmall(context).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: stats.starPercent(star),
                        minHeight: 8,
                        backgroundColor: palette.surfaceContainer,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          star >= 4
                              ? palette.sentimentExcellent
                              : star == 3
                                  ? palette.sentimentAverage
                                  : palette.severityCritical,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${(stats.starPercent(star) * 100).round()}%',
                      textAlign: TextAlign.end,
                      style: AppTypography.caption(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SeverityTrend extends StatelessWidget {
  final List<SeverityTrendPoint> points;

  const _SeverityTrend({required this.points});

  static const _order = ['CRITICAL', 'HIGH', 'MEDIUM', 'LOW'];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final maxTotal = points.fold<int>(0, (m, p) => p.total > m ? p.total : m);
    final locale = Localizations.localeOf(context).toString();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceMD),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
        border: Border.all(
          color: palette.border,
          width: Theme.of(context).brightness == Brightness.light ? 0.5 : 1.0,
        ),
        boxShadow: Theme.of(context).brightness == Brightness.light
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text('analytics.trend'.tr(), style: AppTypography.h3(context))),
          const SizedBox(height: 12),
          if (points.isEmpty || maxTotal == 0)
            Text('analytics.no_data'.tr(), style: AppTypography.bodySmall(context))
          else ...[
            SizedBox(
              height: 140,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final p in points)
                    Expanded(
                      child: Tooltip(
                        message: '${DateFormat('MMM d', locale).format(p.date)}: ${p.total}',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              for (final sev in _order)
                                if ((p.countsBySeverity[sev] ?? 0) > 0)
                                  Container(
                                    height: 140 * (p.countsBySeverity[sev]! / maxTotal),
                                    color: palette.colorForSeverity(sev),
                                  ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(DateFormat('MMM d', locale).format(points.first.date), style: AppTypography.caption(context)),
                Text(DateFormat('MMM d', locale).format(points.last.date), style: AppTypography.caption(context)),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final sev in _order)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 10, height: 10, color: palette.colorForSeverity(sev)),
                      const SizedBox(width: 4),
                      Text('severity.${sev.toLowerCase()}'.tr(), style: AppTypography.caption(context)),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PerformanceTable extends StatelessWidget {
  final String title;
  final String nameHeader;
  final List<PerformanceRow> rows;

  const _PerformanceTable({required this.title, required this.nameHeader, required this.rows});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final percent = NumberFormat.percentPattern(Localizations.localeOf(context).toString());
    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceMD),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
        border: Border.all(
          color: palette.border,
          width: Theme.of(context).brightness == Brightness.light ? 0.5 : 1.0,
        ),
        boxShadow: Theme.of(context).brightness == Brightness.light
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: AppTypography.h3(context))),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            Text('analytics.no_data'.tr(), style: AppTypography.bodySmall(context))
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingTextStyle: AppTypography.caption(context).copyWith(fontWeight: FontWeight.w600),
                dataTextStyle: AppTypography.bodySmall(context).copyWith(color: palette.textPrimary),
                columnSpacing: 20,
                horizontalMargin: 0,
                columns: [
                  DataColumn(label: Text(nameHeader)),
                  DataColumn(label: Text('analytics.col_incidents'.tr()), numeric: true),
                  DataColumn(label: Text('analytics.col_resolved'.tr()), numeric: true),
                  DataColumn(label: Text('analytics.mtta_short'.tr()), numeric: true),
                  DataColumn(label: Text('analytics.mttr_short'.tr()), numeric: true),
                ],
                rows: [
                  for (final r in rows)
                    DataRow(cells: [
                      DataCell(Text(r.name.isNotEmpty ? r.name : '-')),
                      DataCell(Text('${r.incidents}')),
                      DataCell(Text(percent.format(r.percentResolved > 1 ? r.percentResolved / 100 : r.percentResolved))),
                      DataCell(Text(formatMinutes(r.avgReviewMinutes))),
                      DataCell(Text(formatMinutes(r.avgResolveMinutes))),
                    ]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;

  const _ErrorView({required this.message});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Icon(Icons.insights_outlined, size: 48, color: palette.textSecondary),
          const SizedBox(height: 16),
          Text('analytics.load_error'.tr(), style: AppTypography.h3(context), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(message, style: AppTypography.bodySmall(context), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.primary,
              foregroundColor: palette.onPrimary,
            ),
            onPressed: () => context.read<IncidentAnalyticsCubit>().load(),
            icon: const Icon(Icons.refresh, size: 18),
            label: Text('common.retry'.tr()),
          ),
        ],
      ),
    );
  }
}
