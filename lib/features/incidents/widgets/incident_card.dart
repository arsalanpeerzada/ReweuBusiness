import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../data/models/incident.dart';
import '../../../theme/app_palette.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import 'severity_badge.dart';

class IncidentCard extends StatelessWidget {
  final IncidentListResponse incident;
  final VoidCallback onTap;
  final VoidCallback? onQuickAcknowledge;

  const IncidentCard({
    super.key,
    required this.incident,
    required this.onTap,
    this.onQuickAcknowledge,
  });

  static String formatTimeAgo(BuildContext context, DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return 'time.just_now'.tr();
    if (diff.inMinutes < 60) {
      return 'time.minutes_ago'.tr(args: ['${diff.inMinutes}']);
    } else if (diff.inHours < 24) {
      return 'time.hours_ago'.tr(args: ['${diff.inHours}']);
    } else if (diff.inDays < 30) {
      return 'time.days_ago'.tr(args: ['${diff.inDays}']);
    }
    return DateFormat('MMM d', Localizations.localeOf(context).toString()).format(dateTime);
  }

  static String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  bool get _canAcknowledge => incident.status == 'OPEN' && onQuickAcknowledge != null;

  @override
  Widget build(BuildContext context) {
    final card = _buildCard(context);
    if (!_canAcknowledge) return card;

    // Swipe right to acknowledge. The card stays in place; the feed refreshes
    // once the backend confirms.
    return Dismissible(
      key: ValueKey('incident-${incident.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        HapticFeedback.mediumImpact();
        onQuickAcknowledge!();
        return false;
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.spaceMD),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceLG),
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: context.palette.primary,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, color: context.palette.onPrimary),
            const SizedBox(width: 8),
            Text(
              'incidents.acknowledge_action'.tr(),
              style: AppTypography.button(context).copyWith(color: context.palette.onPrimary),
            ),
          ],
        ),
      ),
      child: card,
    );
  }

  Widget _buildCard(BuildContext context) {
    final palette = context.palette;
    final severityUpper = incident.severity.toUpperCase();
    final isCritical = severityUpper == 'CRITICAL';
    final isHigh = severityUpper == 'HIGH';
    final severityColor = palette.colorForSeverity(incident.severity);
    final severityContainer = palette.containerForSeverity(incident.severity);

    final location = incident.location?.trim().isNotEmpty == true
        ? incident.location!.trim()
        : 'incidents.unknown_branch'.tr();
    final hasCustomer = incident.customerName?.trim().isNotEmpty == true;
    final primaryTitle = hasCustomer ? incident.customerName!.trim() : location;

    final itemText = incident.itemName?.trim();
    final String subtitle;
    if (hasCustomer) {
      subtitle = (itemText != null && itemText.isNotEmpty) ? '$location • $itemText' : location;
    } else {
      subtitle = (itemText != null && itemText.isNotEmpty)
          ? itemText
          : 'incidents.review_id'.tr(args: ['${incident.reviewId}']);
    }

    final gradientAlpha = palette.isDark
        ? (isCritical ? 0.12 : isHigh ? 0.09 : 0.06)
        : (isCritical ? 0.06 : isHigh ? 0.04 : 0.03);
    final borderColor = isCritical
        ? severityColor.withValues(alpha: palette.isDark ? 0.42 : 0.48)
        : isHigh
            ? severityColor.withValues(alpha: palette.isDark ? 0.30 : 0.35)
            : palette.border;

    final parsedMetrics = incident.parsedMetrics;

    return Semantics(
      button: true,
      label: 'incidents.card_semantics'.tr(args: [
        incident.code.isNotEmpty ? incident.code : '#${incident.id}',
        SeverityBadge.labelFor(incident.severity),
        location,
      ]),
      hint: _canAcknowledge ? 'incidents.swipe_hint'.tr() : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.spaceMD),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0.0, 0.45, 1.0],
            colors: [
              severityColor.withValues(alpha: gradientAlpha),
              palette.surface,
              palette.surface,
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: isCritical ? 1.25 : 1.0,
          ),
          boxShadow: palette.isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left 4px severity stripe
                    Container(
                      width: 4,
                      color: severityColor,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header: Customer Avatar + Name + Branch/Item | Severity + Rating
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: severityContainer,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: severityColor.withValues(alpha: 0.45),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: hasCustomer
                                      ? Text(
                                          _initialsFor(primaryTitle),
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: severityColor,
                                          ),
                                        )
                                      : Icon(
                                          Icons.storefront_rounded,
                                          size: 18,
                                          color: severityColor,
                                        ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        primaryTitle,
                                        style: AppTypography.bodyMedium(context).copyWith(
                                          fontWeight: FontWeight.w700,
                                          height: 1.2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        subtitle,
                                        style: AppTypography.caption(context).copyWith(
                                          color: palette.textSecondary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    SeverityBadge(severity: incident.severity),
                                    if (incident.rating != null) ...[
                                      const SizedBox(height: 5),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.star_rounded,
                                            size: 14,
                                            color: palette.colorForRating(incident.rating!),
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            incident.rating!.toStringAsFixed(1),
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: palette.colorForRating(incident.rating!),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),

                            // Inset Review Complaint Quote Box
                            if (incident.reviewText != null &&
                                incident.reviewText!.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                                decoration: BoxDecoration(
                                  color: palette.isDark
                                      ? Colors.white.withValues(alpha: 0.04)
                                      : Colors.black.withValues(alpha: 0.03),
                                  borderRadius: const BorderRadius.only(
                                    topRight: Radius.circular(10),
                                    bottomRight: Radius.circular(10),
                                    topLeft: Radius.circular(4),
                                    bottomLeft: Radius.circular(4),
                                  ),
                                  border: Border(
                                    left: BorderSide(color: severityColor, width: 2.5),
                                  ),
                                ),
                                child: Text(
                                  '"${incident.reviewText!.trim()}"',
                                  style: AppTypography.body(context).copyWith(
                                    fontSize: 13.5,
                                    color: palette.textPrimary.withValues(alpha: 0.94),
                                    height: 1.42,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],

                            // Dynamic Color-Coded Dimension Score Pills (all dimensions)
                            if (parsedMetrics.isNotEmpty) ...[
                              const SizedBox(height: 11),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: parsedMetrics
                                    .map((metric) => _DimensionScorePill(metric: metric))
                                    .toList(),
                              ),
                            ],

                            // Clean Footer: Ticket Code • Time | Primary CTA or Status
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.only(top: 10),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: palette.isDark
                                        ? Colors.white.withValues(alpha: 0.07)
                                        : palette.borderSubtle,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${incident.code.isNotEmpty ? incident.code : '#${incident.id}'}  •  ${formatTimeAgo(context, incident.createdAt)}',
                                      style: AppTypography.caption(context).copyWith(
                                        fontFamily: 'monospace',
                                        fontSize: 11.5,
                                        color: palette.textHint,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (_canAcknowledge)
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: palette.primary,
                                        foregroundColor: palette.onPrimary,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        minimumSize: const Size(0, 34),
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                      onPressed: onQuickAcknowledge,
                                      child: Text(
                                        'incidents.acknowledge_action'.tr(),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: palette.onPrimary,
                                        ),
                                      ),
                                    )
                                  else
                                    _StatusPill(status: incident.status),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DimensionScorePill extends StatelessWidget {
  final ParsedIncidentMetric metric;

  const _DimensionScorePill({required this.metric});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final score = metric.score;

    if (score == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: palette.border, width: 0.8),
        ),
        child: Text(
          metric.label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: palette.textSecondary,
          ),
        ),
      );
    }

    final Color accent;
    if (score >= 4) {
      accent = palette.sentimentExcellent;
    } else if (score == 3) {
      accent = palette.sentimentAverage;
    } else {
      accent = palette.sentimentTerrible;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: palette.isDark ? 0.12 : 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.30), width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            metric.label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.isDark ? accent.withValues(alpha: 0.92) : palette.textPrimary,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '$score/${metric.maxScore}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final upper = status.toUpperCase();
    final isResolved = upper == 'RESOLVED' || upper == 'CLOSED';
    final isProgress = upper == 'ACKNOWLEDGED' || upper == 'REVIEWED';

    final Color color = isResolved
        ? palette.sentimentExcellent
        : isProgress
            ? palette.sentimentGood
            : palette.textSecondary;

    final key = 'status.${status.toLowerCase()}';
    final label = key.tr() == key ? status : key.tr();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isResolved
                ? Icons.check_circle_rounded
                : isProgress
                    ? Icons.timelapse_rounded
                    : Icons.circle_outlined,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
