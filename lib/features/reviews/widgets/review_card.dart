import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../data/models/review.dart';
import '../../../theme/app_palette.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';

class ReviewCard extends StatelessWidget {
  final PartnerReview review;
  final VoidCallback? onOpenIncident;

  const ReviewCard({
    super.key,
    required this.review,
    this.onOpenIncident,
  });

  static String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'time.just_now'.tr();
    if (diff.inMinutes < 60) return 'time.minutes_ago'.tr(args: ['${diff.inMinutes}']);
    if (diff.inHours < 24) return 'time.hours_ago'.tr(args: ['${diff.inHours}']);
    if (diff.inDays < 30) return 'time.days_ago'.tr(args: ['${diff.inDays}']);
    return DateFormat('d MMM yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ratingColor = palette.colorForRating(review.rating);
    final hasInc = review.hasIncident;
    final incColor = hasInc
        ? palette.colorForSeverity(review.incidentSeverity ?? 'HIGH')
        : palette.border;

    final branch = review.branchName?.trim();
    final item = review.itemName?.trim();
    final subtitleParts = <String>[
      if (branch != null && branch.isNotEmpty) branch,
      if (item != null && item.isNotEmpty) item,
    ];
    final subtitle = subtitleParts.join(' • ');

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.spaceMD),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hasInc ? null : palette.surface,
        gradient: hasInc
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const [0.0, 0.45, 1.0],
                colors: [
                  incColor.withValues(alpha: palette.isDark ? 0.10 : 0.05),
                  palette.surface,
                  palette.surface,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasInc ? incColor.withValues(alpha: 0.36) : palette.border,
          width: hasInc ? 1.2 : (palette.isDark ? 1.0 : 0.75),
        ),
        boxShadow: palette.isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Sentiment-Ringed Avatar + Name & Branch/Service + Rating & Time
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ratingColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ratingColor.withValues(alpha: 0.5),
                    width: 1.4,
                  ),
                ),
                child: Text(
                  _initialsFor(review.authorName),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: ratingColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.authorName,
                      style: AppTypography.bodyMedium(context).copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle.isNotEmpty) ...[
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
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: ratingColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star_rounded, size: 14, color: ratingColor),
                        const SizedBox(width: 3),
                        Text(
                          review.rating.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 12,
                            color: ratingColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _relativeTime(review.createdAt),
                    style: AppTypography.caption(context).copyWith(
                      fontSize: 11,
                      color: palette.textHint,
                    ),
                  ),
                ],
              ),
            ],
          ),

          if (review.reviewText.trim().isNotEmpty) ...[
            const SizedBox(height: 11),
            Text(
              review.reviewText.trim(),
              style: AppTypography.body(context).copyWith(
                fontSize: 13.5,
                color: palette.textPrimary.withValues(alpha: 0.92),
                height: 1.46,
              ),
            ),
          ],

          // Dynamic 2-column color-coded dimension breakdown (all dimensions)
          if (review.dimensions.isNotEmpty) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 8.0;
                final twoCols = constraints.maxWidth >= 240;
                final itemWidth = twoCols
                    ? (constraints.maxWidth - gap) / 2
                    : constraints.maxWidth;

                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final dim in review.dimensions)
                      SizedBox(
                        width: itemWidth,
                        child: _DimensionScoreTile(dimension: dim),
                      ),
                  ],
                );
              },
            ),
          ],

          if (hasInc) ...[
            const SizedBox(height: 12),
            _IncidentBridgeButton(
              code: review.incidentCode ?? '#${review.incidentId}',
              severity: review.incidentSeverity ?? 'HIGH',
              status: review.incidentStatus ?? 'OPEN',
              onTap: () {
                HapticFeedback.lightImpact();
                onOpenIncident?.call();
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _DimensionScoreTile extends StatelessWidget {
  final ReviewDimensionChip dimension;

  const _DimensionScoreTile({required this.dimension});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Color accent;
    if (dimension.score >= 4) {
      accent = palette.sentimentExcellent;
    } else if (dimension.score == 3) {
      accent = palette.sentimentAverage;
    } else {
      accent = palette.sentimentTerrible;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: palette.isDark ? 0.10 : 0.08),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: accent.withValues(alpha: 0.28),
          width: 0.9,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              dimension.name,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: palette.isDark ? palette.textPrimary.withValues(alpha: 0.88) : palette.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${dimension.score}/5',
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

class _IncidentBridgeButton extends StatelessWidget {
  final String code;
  final String severity;
  final String status;
  final VoidCallback onTap;

  const _IncidentBridgeButton({
    required this.code,
    required this.severity,
    required this.status,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = palette.colorForSeverity(severity);
    final bg = palette.containerForSeverity(severity);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: fg.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Icon(Icons.bolt_rounded, size: 16, color: fg),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'reviews.linked_incident'.tr(args: [code, severity]),
                  style: AppTypography.bodySmall(context).copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'reviews.triage_cta'.tr(),
                style: AppTypography.bodySmall(context).copyWith(
                  color: fg,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.arrow_forward_rounded, size: 14, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}
