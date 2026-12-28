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
import '../../../data/models/incident.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../theme/app_palette.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';
import '../../auth/sign_out.dart';
import '../bloc/incident_feed_bloc.dart';
import '../widgets/branch_selector_sheet.dart';
import '../widgets/incident_card.dart';

class IncidentFeedScreen extends StatefulWidget {
  final int businessId;

  const IncidentFeedScreen({super.key, required this.businessId});

  @override
  State<IncidentFeedScreen> createState() => _IncidentFeedScreenState();
}

class _IncidentFeedScreenState extends State<IncidentFeedScreen> {
  String _selectedStatus = 'OPEN';
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _searchQuery = '';
  int _currentBusinessId = 0;
  int? _selectedBranchId;
  List<BranchSummary> _branches = [];

  @override
  void initState() {
    super.initState();
    _currentBusinessId = widget.businessId;
    _selectedBranchId = context.read<StorageService>().getBranchId();
    _scrollController.addListener(_onScroll);
    _initFeed();
  }

  @override
  void didUpdateWidget(covariant IncidentFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Switching business on the profile screen navigates back here with a
    // new id; reload for it.
    if (oldWidget.businessId != widget.businessId && widget.businessId > 0) {
      _currentBusinessId = widget.businessId;
      _selectedBranchId = null;
      _branches = [];
      _initFeed();
    }
  }

  Future<void> _initFeed() async {
    final storage = context.read<StorageService>();
    final authRepo = context.read<AuthRepository>();
    final feedBloc = context.read<IncidentFeedBloc>();

    List<BusinessSummary> businesses = [];
    try {
      businesses = await authRepo.getUserBusinesses();
    } catch (_) {
      // Offline: fall back to the stored business and the cached feed.
    }

    if (businesses.isNotEmpty) {
      final validIds = businesses.map((b) => b.id).toSet();
      if (!validIds.contains(_currentBusinessId)) {
        _currentBusinessId = businesses.first.id;
        _selectedBranchId = null;
        await authRepo.switchBusiness(_currentBusinessId);
      }
    } else {
      final storedId = storage.getBusinessId();
      if (storedId != null && storedId > 0 && _currentBusinessId <= 0) {
        _currentBusinessId = storedId;
      }
    }

    feedBloc.add(
      FetchIncidentsEvent(
        businessId: _currentBusinessId,
        branchId: _selectedBranchId,
        status: _selectedStatus,
      ),
    );

    _loadBranches();
  }

  Future<void> _loadBranches() async {
    if (_currentBusinessId <= 0) return;
    try {
      final branches = await context.read<AuthRepository>().getBranches(_currentBusinessId);
      if (!mounted) return;
      setState(() => _branches = branches);
      if (_selectedBranchId != null && !branches.any((b) => b.id == _selectedBranchId)) {
        _onBranchSelected(null);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      context.read<IncidentFeedBloc>().add(const LoadMoreIncidentsEvent());
    }
  }

  void _onTabSelected(String status) {
    if (_selectedStatus != status) {
      HapticFeedback.lightImpact();
      setState(() => _selectedStatus = status);
      context.read<IncidentFeedBloc>().add(FilterChangedEvent(status));
    }
  }

  Future<void> _openBranchSelector() async {
    HapticFeedback.lightImpact();
    final result = await showBranchSelector(
      context,
      branches: _branches,
      selectedBranchId: _selectedBranchId,
    );
    if (result == null) return;
    _onBranchSelected(result == -1 ? null : result);
  }

  void _onBranchSelected(int? branchId) {
    if (branchId == _selectedBranchId) return;
    setState(() => _selectedBranchId = branchId);
    context.read<StorageService>().saveBranchId(branchId);
    context.read<IncidentFeedBloc>().add(BranchChangedEvent(branchId));
  }

  String get _branchLabel {
    if (_selectedBranchId == null) return 'common.all_branches'.tr();
    final match = _branches.where((b) => b.id == _selectedBranchId);
    return match.isNotEmpty && match.first.name.isNotEmpty
        ? match.first.name
        : 'common.branch'.tr();
  }

  List<IncidentListResponse> _filterBySearch(List<IncidentListResponse> items) {
    if (_searchQuery.isEmpty) return items;
    final query = _searchQuery.toLowerCase();
    return items.where((i) {
      final codeMatch = i.code.toLowerCase().contains(query);
      final locationMatch = i.location?.toLowerCase().contains(query) ?? false;
      final reviewMatch = i.reviewText?.toLowerCase().contains(query) ?? false;
      final customerMatch = i.customerName?.toLowerCase().contains(query) ?? false;
      final itemMatch = i.itemName?.toLowerCase().contains(query) ?? false;
      final metricMatch = i.metrics.any((m) => m.toLowerCase().contains(query));
      return codeMatch || locationMatch || reviewMatch || customerMatch || itemMatch || metricMatch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        titleSpacing: AppSpacing.spaceMD,
        title: Semantics(
          header: true,
          label: 'auth.title'.tr(),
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
              child: _buildAppBarBranchButton(context),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'common.refresh'.tr(),
            onPressed: () {
              HapticFeedback.lightImpact();
              context.read<IncidentFeedBloc>().add(const RefreshIncidentsEvent());
            },
          ),
        ],
      ),
      body: BlocListener<IncidentFeedBloc, IncidentFeedState>(
        listenWhen: (prev, curr) =>
            curr is IncidentFeedLoaded &&
            curr.notice != null &&
            (prev is! IncidentFeedLoaded || prev.notice != curr.notice),
        listener: (context, state) {
          final notice = (state as IncidentFeedLoaded).notice!;
          if (notice.isError) {
            HapticFeedback.vibrate();
          } else {
            HapticFeedback.mediumImpact();
          }
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                backgroundColor: notice.isError ? context.palette.severityCritical : null,
                content: Text(notice.message),
              ),
            );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Command Pulse Hero Strip + Search + Left-aligned Status Chips
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMD),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  BlocBuilder<IncidentFeedBloc, IncidentFeedState>(
                    builder: (context, state) {
                      if (state is! IncidentFeedLoaded) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _CommandPulseBanner(
                          incidents: state.incidents,
                          selectedStatus: _selectedStatus,
                          onTriageTap: () => _onTabSelected(
                            _selectedStatus == 'CRITICAL' ? 'OPEN' : 'CRITICAL',
                          ),
                        ),
                      );
                    },
                  ),
                  TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _searchQuery = val.trim()),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search, size: 20),
                      hintText: 'incidents.search_hint'.tr(),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              tooltip: 'common.clear'.tr(),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Left-aligned status tabs with active count badge
                  BlocBuilder<IncidentFeedBloc, IncidentFeedState>(
                    builder: (context, state) {
                      final activeCount = state is IncidentFeedLoaded ? state.incidents.length : null;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFilterChip(
                              'CRITICAL',
                              'incidents.tab_critical'.tr(),
                              Icons.crisis_alert_rounded,
                              count: _selectedStatus == 'CRITICAL' ? activeCount : null,
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              'OPEN',
                              'incidents.tab_open'.tr(),
                              Icons.error_outline,
                              count: _selectedStatus == 'OPEN' ? activeCount : null,
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              'ACKNOWLEDGED',
                              'incidents.tab_acknowledged'.tr(),
                              Icons.pending_outlined,
                              count: _selectedStatus == 'ACKNOWLEDGED' ? activeCount : null,
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              'RESOLVED',
                              'incidents.tab_resolved'.tr(),
                              Icons.check_circle_outline,
                              count: _selectedStatus == 'RESOLVED' ? activeCount : null,
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              'ALL',
                              'incidents.tab_all'.tr(),
                              Icons.list_alt_rounded,
                              count: _selectedStatus == 'ALL' ? activeCount : null,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),

            // Incident List
            Expanded(
              child: BlocBuilder<IncidentFeedBloc, IncidentFeedState>(
                builder: (context, state) {
                  if (state is IncidentFeedLoading || state is IncidentFeedInitial) {
                    return _buildSkeletonLoader();
                  } else if (state is IncidentFeedLoaded) {
                    return _buildList(context, state);
                  } else if (state is IncidentFeedError) {
                    return _buildError(context, state);
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBarBranchButton(BuildContext context) {
    final palette = context.palette;
    final isFiltered = _selectedBranchId != null;
    return Semantics(
      button: true,
      label: 'branches.filter_semantics'.tr(args: [_branchLabel]),
      excludeSemantics: true,
      child: Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _openBranchSelector,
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
                    _branchLabel,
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

  Widget _buildList(BuildContext context, IncidentFeedLoaded state) {
    final filtered = _filterBySearch(state.incidents);
    final showFooter = state.hasMore || state.isLoadingMore;

    return Column(
      children: [
        if (state.fromCache) const OfflineBanner(),
        Expanded(
          child: RefreshIndicator(
            color: context.palette.primary,
            onRefresh: () async {
              final done = Completer<void>();
              context.read<IncidentFeedBloc>().add(RefreshIncidentsEvent(completer: done));
              await done.future;
            },
            child: filtered.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.45,
                        child: _buildEmptyState(),
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.spaceMD,
                      4,
                      AppSpacing.spaceMD,
                      AppSpacing.spaceLG,
                    ),
                    itemCount: filtered.length + (showFooter ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= filtered.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceMD),
                          child: Center(
                            child: state.isLoadingMore
                                ? CircularProgressIndicator(color: context.palette.primary)
                                : TextButton(
                                    onPressed: () => context
                                        .read<IncidentFeedBloc>()
                                        .add(const LoadMoreIncidentsEvent()),
                                    child: Text('incidents.load_more'.tr()),
                                  ),
                          ),
                        );
                      }
                      final incident = filtered[index];
                      return IncidentCard(
                        incident: incident,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          context.push('/incidents/${incident.id}');
                        },
                        onQuickAcknowledge: incident.status == 'OPEN' && !state.fromCache
                            ? () {
                                HapticFeedback.mediumImpact();
                                context.read<IncidentFeedBloc>().add(QuickAcknowledgeEvent(incident.id));
                              }
                            : null,
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context, IncidentFeedError state) {
    final isAccessDenied = state.isAccessDenied;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.spaceLG),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isAccessDenied ? Icons.store_outlined : Icons.wifi_off_outlined,
              size: 48,
              color: isAccessDenied ? context.palette.primary : context.palette.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              isAccessDenied ? 'incidents.permission_title'.tr() : 'incidents.load_error_title'.tr(),
              style: AppTypography.h3(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              state.message,
              style: AppTypography.bodySmall(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.palette.primary,
                    foregroundColor: context.palette.onPrimary,
                  ),
                  onPressed: () => _initFeed(),
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: Text('common.retry'.tr()),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/profile'),
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  label: Text('profile.title'.tr()),
                ),
                if (isAccessDenied)
                  TextButton.icon(
                    onPressed: () => signOut(context),
                    icon: const Icon(Icons.logout, size: 18),
                    label: Text('auth.sign_in_again'.tr()),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(
    String status,
    String label,
    IconData icon, {
    int? count,
  }) {
    final isSelected = _selectedStatus == status;
    final isCritical = status == 'CRITICAL';

    final Color bgColor;
    final Color borderColor;
    final Color iconColor;
    final Color textColor;

    if (isCritical) {
      if (isSelected) {
        bgColor = context.palette.severityCritical;
        borderColor = context.palette.severityCritical;
        iconColor = context.palette.onSeverity;
        textColor = context.palette.onSeverity;
      } else {
        bgColor = context.palette.severityCritical.withValues(alpha: 0.12);
        borderColor = context.palette.severityCritical.withValues(alpha: 0.35);
        iconColor = context.palette.severityCritical;
        textColor = context.palette.severityCritical;
      }
    } else {
      if (isSelected) {
        bgColor = context.palette.primary;
        borderColor = context.palette.primary;
        iconColor = context.palette.onPrimary;
        textColor = context.palette.onPrimary;
      } else {
        bgColor = context.palette.surfaceContainer;
        borderColor = context.palette.border;
        iconColor = context.palette.textSecondary;
        textColor = context.palette.textPrimary;
      }
    }

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        onTap: () => _onTabSelected(status),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(
              color: borderColor,
              width: isSelected || isCritical ? 1.4 : 1,
            ),
            boxShadow: isCritical && isSelected
                ? [
                    BoxShadow(
                      color: context.palette.severityCritical.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: textColor,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: textColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    return Skeletonizer(
      enabled: true,
      child: ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.spaceMD),
        itemCount: 4,
        itemBuilder: (context, index) => Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.spaceMD),
          padding: const EdgeInsets.all(AppSpacing.spaceMD),
          decoration: BoxDecoration(
            color: context.palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Bone.text(words: 2),
                  Bone.square(size: 24),
                ],
              ),
              const SizedBox(height: 12),
              const Bone.multiText(lines: 2),
              const SizedBox(height: 10),
              Row(
                children: const [
                  Bone.button(width: 96, height: 24),
                  SizedBox(width: 8),
                  Bone.button(width: 86, height: 24),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final statusLabel = 'incidents.status_word_${_selectedStatus.toLowerCase()}'.tr();
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.palette.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.task_alt_outlined,
              size: 48,
              color: context.palette.brandText,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isNotEmpty ? 'incidents.no_matches_title'.tr() : 'incidents.empty_title'.tr(),
            style: AppTypography.h2(context),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceLG),
            child: Text(
              _searchQuery.isNotEmpty
                  ? 'incidents.no_matches_body'.tr()
                  : statusLabel.isEmpty
                      ? 'incidents.empty_body_all'.tr()
                      : 'incidents.empty_body'.tr(args: [statusLabel]),
              style: AppTypography.bodySmall(context),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommandPulseBanner extends StatelessWidget {
  final List<IncidentListResponse> incidents;
  final String selectedStatus;
  final VoidCallback onTriageTap;

  const _CommandPulseBanner({
    required this.incidents,
    required this.selectedStatus,
    required this.onTriageTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final total = incidents.length;
    final criticalCount =
        incidents.where((i) => i.severity.toUpperCase() == 'CRITICAL').length;
    final highCount =
        incidents.where((i) => i.severity.toUpperCase() == 'HIGH').length;
    final mediumCount =
        incidents.where((i) => i.severity.toUpperCase() == 'MEDIUM').length;

    final isClear = total == 0;
    final accent = isClear
        ? palette.sentimentExcellent
        : criticalCount > 0
            ? palette.severityCritical
            : palette.severityHigh;

    final headline = isClear
        ? 'incidents.command_all_clear'.tr()
        : selectedStatus == 'RESOLVED'
            ? 'incidents.command_resolved_count'.tr(args: ['$total'])
            : 'incidents.command_action_count'.tr(args: ['$total']);

    final breakdown = <Widget>[];
    void addPart(int count, String label, Color color) {
      if (count <= 0) return;
      if (breakdown.isNotEmpty) {
        breakdown.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('•', style: TextStyle(color: palette.textHint, fontSize: 12)),
          ),
        );
      }
      breakdown.add(
        Text(
          '$count $label',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
        ),
      );
    }

    addPart(criticalCount, 'severity.critical'.tr(), palette.severityCritical);
    addPart(highCount, 'severity.high'.tr(), palette.severityHigh);
    addPart(mediumCount, 'severity.medium'.tr(), palette.severityMedium);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: palette.isDark ? 0.15 : 0.08),
            palette.surface,
            palette.primary.withValues(alpha: palette.isDark ? 0.07 : 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: isClear
                ? Icon(Icons.verified_rounded, size: 18, color: accent)
                : _LivePulseDot(color: accent),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: AppTypography.bodyMedium(context).copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                if (breakdown.isNotEmpty)
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: breakdown,
                  )
                else
                  Text(
                    'incidents.command_monitoring'.tr(),
                    style: AppTypography.caption(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (!isClear && (criticalCount > 0 || selectedStatus == 'CRITICAL')) ...[
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor:
                    selectedStatus == 'CRITICAL' ? palette.primary : palette.severityCritical,
                foregroundColor:
                    selectedStatus == 'CRITICAL' ? palette.onPrimary : palette.onSeverity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
              onPressed: onTriageTap,
              child: Text(
                selectedStatus == 'CRITICAL'
                    ? 'incidents.tab_open'.tr()
                    : 'reviews.triage_cta'.tr(),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LivePulseDot extends StatefulWidget {
  final Color color;

  const _LivePulseDot({required this.color});

  @override
  State<_LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<_LivePulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 1.0).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
      ),
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.5),
              blurRadius: 6,
            ),
          ],
        ),
      ),
    );
  }
}
