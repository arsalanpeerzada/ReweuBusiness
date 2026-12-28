import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../data/models/auth_models.dart';
import '../../../data/models/review.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../theme/app_palette.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../../incidents/bloc/incident_feed_bloc.dart';
import '../../incidents/widgets/branch_selector_sheet.dart';
import '../bloc/reviews_cubit.dart';
import '../widgets/review_card.dart';

class ReviewsScreen extends StatefulWidget {
  final int businessId;
  final VoidCallback? onSwitchToIncidents;

  const ReviewsScreen({
    super.key,
    required this.businessId,
    this.onSwitchToIncidents,
  });

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _searchDebounce;
  List<BranchSummary> _branches = [];
  int _currentBusinessId = 0;

  @override
  void initState() {
    super.initState();
    _currentBusinessId = widget.businessId;
    _scrollController.addListener(_onScroll);
    _initReviews();
  }

  @override
  void didUpdateWidget(covariant ReviewsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.businessId > 0 && widget.businessId != _currentBusinessId) {
      _currentBusinessId = widget.businessId;
      _initReviews();
    }
  }

  Future<void> _initReviews() async {
    final storage = context.read<StorageService>();
    final authRepo = context.read<AuthRepository>();

    if (_currentBusinessId <= 0) {
      _currentBusinessId = storage.getBusinessId() ?? 0;
    }

    if (_currentBusinessId <= 0) {
      try {
        final businesses = await authRepo.getUserBusinesses();
        if (businesses.isNotEmpty) {
          _currentBusinessId = businesses.first.id;
        }
      } catch (_) {}
    }

    if (_currentBusinessId > 0) {
      try {
        final branches = await authRepo.getBranches(_currentBusinessId);
        if (mounted) {
          setState(() => _branches = branches);
        }
      } catch (_) {}
    }

    if (mounted) {
      context.read<ReviewsCubit>().load(businessId: _currentBusinessId);
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 320) {
      context.read<ReviewsCubit>().loadMore();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        context.read<ReviewsCubit>().setSearch(value.trim());
      }
    });
  }

  Future<void> _pickBranch(int? currentBranchId) async {
    HapticFeedback.lightImpact();
    final chosen = await showBranchSelector(
      context,
      branches: _branches,
      selectedBranchId: currentBranchId,
    );
    if (chosen == null || !mounted) return;
    context.read<ReviewsCubit>().setBranch(chosen == -1 ? null : chosen);
  }

  String _branchLabel(int? selectedBranchId) {
    if (selectedBranchId == null) return 'common.all_branches'.tr();
    final match = _branches.where((b) => b.id == selectedBranchId);
    return match.isNotEmpty && match.first.name.isNotEmpty
        ? match.first.name
        : 'common.branch'.tr();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return BlocBuilder<ReviewsCubit, ReviewsState>(
      builder: (context, state) {
        return Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            titleSpacing: AppSpacing.spaceMD,
            title: Semantics(
              header: true,
              label: 'reviews.title'.tr(),
              child: AppLogo(
                height: 24,
                showBadge: true,
                badgeText: 'common.badge'.tr(),
              ),
            ),
            actions: [
              if (_branches.length > 1)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: _buildAppBarBranchButton(context, state.branchId),
                ),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'common.refresh'.tr(),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  context.read<ReviewsCubit>().refresh();
                },
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Elevated Hero Reputation Card
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.spaceMD,
                  6,
                  AppSpacing.spaceMD,
                  10,
                ),
                child: _ReputationHeroCard(
                  stats: state.stats,
                  onViewIncidents: widget.onSwitchToIncidents ??
                      () => context.go('/incidents'),
                ),
              ),

              // Search & Left-aligned Filter Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMD),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search, size: 20),
                        hintText: 'reviews.search_hint'.tr(),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                tooltip: 'common.clear'.tr(),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                  context.read<ReviewsCubit>().setSearch('');
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip(context, 'ALL', 'reviews.filter_all'.tr(), state.filter),
                          const SizedBox(width: 8),
                          _buildFilterChip(context, 'LOW', 'reviews.filter_low'.tr(), state.filter),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            context,
                            'POSITIVE',
                            'reviews.filter_positive'.tr(),
                            state.filter,
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            context,
                            'HAS_INCIDENT',
                            'reviews.filter_incident'.tr(),
                            state.filter,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),

              if (state.fromCache) const OfflineBanner(),

              // Reviews List
              Expanded(
                child: _buildBody(context, state),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAppBarBranchButton(BuildContext context, int? selectedBranchId) {
    final palette = context.palette;
    final isFiltered = selectedBranchId != null;
    final label = _branchLabel(selectedBranchId);
    return Semantics(
      button: true,
      label: 'branches.filter_semantics'.tr(args: [label]),
      excludeSemantics: true,
      child: Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _pickBranch(selectedBranchId),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isFiltered ? palette.primary.withValues(alpha: 0.14) : palette.surfaceContainer,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isFiltered ? palette.primary : palette.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isFiltered ? palette.brandText : palette.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: palette.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    String key,
    String label,
    String currentFilter,
  ) {
    final palette = context.palette;
    final selected = currentFilter == key;
    final isIncidentFilter = key == 'HAS_INCIDENT';

    final Color bg;
    final Color fg;
    final Color border;

    if (isIncidentFilter && selected) {
      bg = palette.severityCritical;
      fg = palette.onSeverity;
      border = palette.severityCritical;
    } else if (selected) {
      bg = palette.primary;
      fg = palette.onPrimary;
      border = palette.primary;
    } else if (isIncidentFilter) {
      bg = palette.severityCritical.withValues(alpha: 0.10);
      fg = palette.severityCritical;
      border = palette.severityCritical.withValues(alpha: 0.32);
    } else {
      bg = palette.surfaceContainer;
      fg = palette.textSecondary;
      border = palette.border;
    }

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        onTap: () {
          HapticFeedback.selectionClick();
          context.read<ReviewsCubit>().setFilter(key);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(color: border, width: selected ? 1.4 : 1.0),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ReviewsState state) {
    final palette = context.palette;

    if (state.isLoading && state.reviews.isEmpty) {
      final placeholder = PartnerReview(
        reviewId: 0,
        rating: 4.5,
        reviewText: 'Loading customer feedback for your business branches.',
        createdAt: DateTime.now(),
        authorName: 'Customer Name',
        branchName: 'Main Branch',
        dimensions: const [
          ReviewDimensionChip(name: 'Quality', score: 5),
          ReviewDimensionChip(name: 'Speed', score: 4),
        ],
      );
      return Skeletonizer(
        enabled: true,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMD),
          itemCount: 4,
          itemBuilder: (_, _) => ReviewCard(review: placeholder),
        ),
      );
    }

    if (state.error != null && state.reviews.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceLG),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 48, color: palette.textSecondary),
              const SizedBox(height: 12),
              Text(
                'reviews.load_error'.tr(),
                style: AppTypography.h3(context),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                state.error!,
                style: AppTypography.bodySmall(context),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.primary,
                  foregroundColor: palette.onPrimary,
                ),
                onPressed: () => context.read<ReviewsCubit>().refresh(),
                child: Text('common.retry'.tr()),
              ),
            ],
          ),
        ),
      );
    }

    if (state.reviews.isEmpty) {
      return RefreshIndicator(
        color: palette.primary,
        onRefresh: () => context.read<ReviewsCubit>().refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.spaceXL),
          children: [
            const SizedBox(height: 60),
            Icon(Icons.rate_review_outlined, size: 52, color: palette.textHint),
            const SizedBox(height: 14),
            Text(
              'reviews.empty_title'.tr(),
              style: AppTypography.h3(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'reviews.empty_subtitle'.tr(),
              style: AppTypography.bodySmall(context),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: palette.primary,
      onRefresh: () => context.read<ReviewsCubit>().refresh(),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.spaceMD,
          4,
          AppSpacing.spaceMD,
          AppSpacing.spaceLG,
        ),
        itemCount: state.reviews.length + (state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.reviews.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: CircularProgressIndicator(color: palette.primary, strokeWidth: 2),
              ),
            );
          }
          final review = state.reviews[index];
          return ReviewCard(
            review: review,
            onOpenIncident: review.hasIncident
                ? () => context.push('/incidents/${review.incidentId}')
                : null,
          );
        },
      ),
    );
  }
}

class _ReputationHeroCard extends StatelessWidget {
  final PartnerReviewStats stats;
  final VoidCallback onViewIncidents;

  const _ReputationHeroCard({
    required this.stats,
    required this.onViewIncidents,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final total = stats.totalReviews;
    final star5 = stats.starCounts[5] ?? 0;
    final star4 = stats.starCounts[4] ?? 0;
    final star3 = stats.starCounts[3] ?? 0;
    final star2 = stats.starCounts[2] ?? 0;
    final star1 = stats.starCounts[1] ?? 0;
    final sumStars = star5 + star4 + star3 + star2 + star1;

    final happyPct = sumStars > 0 ? ((star5 + star4) * 100 / sumStars).round() : stats.moodIndex.round();
    final neutralPct = sumStars > 0 ? (star3 * 100 / sumStars).round() : 0;
    final lowPct = sumStars > 0 ? ((star2 + star1) * 100 / sumStars).round() : 0;

    final fullStars = stats.averageRating.round().clamp(0, 5);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.isDark ? const Color(0xFF171A21) : palette.surface,
            palette.surface,
            palette.primary.withValues(alpha: palette.isDark ? 0.11 : 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.primary.withValues(alpha: palette.isDark ? 0.28 : 0.35),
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
      child: Column(
        children: [
          Row(
            children: [
              // Large Rating + 5-star row
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    stats.averageRating.toStringAsFixed(1),
                    style: AppTypography.h1(context).copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(5, (i) {
                      return Icon(
                        Icons.star_rounded,
                        size: 13,
                        color: i < fullStars
                            ? palette.primaryVariant
                            : palette.textHint.withValues(alpha: 0.35),
                      );
                    }),
                  ),
                ],
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                width: 1,
                height: 36,
                color: palette.border,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'reviews.total_count'.tr(args: ['$total']),
                      style: AppTypography.bodyMedium(context).copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'reviews.positive_mood'.tr(args: ['${stats.moodIndex.round()}']),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: stats.moodIndex >= 60
                            ? palette.sentimentExcellent
                            : stats.moodIndex >= 40
                                ? palette.sentimentAverage
                                : palette.sentimentTerrible,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              BlocBuilder<IncidentFeedBloc, IncidentFeedState>(
                builder: (context, feedState) {
                  int openCount = 0;
                  if (feedState is IncidentFeedLoaded) {
                    openCount = feedState.incidents
                        .where((i) => i.status.toUpperCase() == 'OPEN')
                        .length;
                  }
                  return TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: palette.severityCriticalContainer,
                      foregroundColor: palette.severityCritical,
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: palette.severityCritical.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    onPressed: onViewIncidents,
                    child: Text(
                      openCount > 0
                          ? 'reviews.open_incidents_count'.tr(args: ['$openCount'])
                          : 'reviews.view_incidents'.tr(),
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.severityCritical,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),

          // Micro 5★-1★ Sentiment Bar
          if (sumStars > 0) ...[
            const SizedBox(height: 11),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 7,
                child: Row(
                  children: [
                    if (star5 > 0)
                      Expanded(
                        flex: star5,
                        child: Container(color: palette.sentimentExcellent),
                      ),
                    if (star4 > 0)
                      Expanded(
                        flex: star4,
                        child: Container(color: palette.sentimentGood),
                      ),
                    if (star3 > 0)
                      Expanded(
                        flex: star3,
                        child: Container(color: palette.sentimentAverage),
                      ),
                    if (star2 > 0)
                      Expanded(
                        flex: star2,
                        child: Container(color: palette.sentimentPoor),
                      ),
                    if (star1 > 0)
                      Expanded(
                        flex: star1,
                        child: Container(color: palette.sentimentTerrible),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _SentimentLegendDot(
                  color: palette.sentimentExcellent,
                  label: 'reviews.sentiment_happy'.tr(args: ['$happyPct']),
                ),
                _SentimentLegendDot(
                  color: palette.sentimentAverage,
                  label: 'reviews.sentiment_neutral'.tr(args: ['$neutralPct']),
                ),
                _SentimentLegendDot(
                  color: palette.sentimentTerrible,
                  label: 'reviews.sentiment_low'.tr(args: ['$lowPct']),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SentimentLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _SentimentLegendDot({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}
