import 'package:easy_localization/easy_localization.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/api_exception.dart';
import '../../../data/models/incident_analytics.dart';
import '../../../data/models/review.dart';
import '../../../data/repositories/incident_repository.dart';
import '../../../data/repositories/review_repository.dart';

enum AnalyticsPeriod { days7, days30, days90, year1 }

extension AnalyticsPeriodX on AnalyticsPeriod {
  int get days => switch (this) {
        AnalyticsPeriod.days7 => 7,
        AnalyticsPeriod.days30 => 30,
        AnalyticsPeriod.days90 => 90,
        AnalyticsPeriod.year1 => 365,
      };
}

class IncidentAnalyticsState extends Equatable {
  final AnalyticsPeriod period;
  final bool isLoading;
  final IncidentAnalytics? data;
  final PartnerReviewStats? reviewStats;
  final String? error;

  const IncidentAnalyticsState({
    this.period = AnalyticsPeriod.days30,
    this.isLoading = false,
    this.data,
    this.reviewStats,
    this.error,
  });

  @override
  List<Object?> get props => [
        period,
        isLoading,
        data,
        reviewStats?.averageRating,
        reviewStats?.totalReviews,
        reviewStats?.moodIndex,
        error,
      ];
}

class IncidentAnalyticsCubit extends Cubit<IncidentAnalyticsState> {
  final IncidentRepository _repository;
  final ReviewRepository? _reviewRepository;
  int businessId;

  IncidentAnalyticsCubit(
    this._repository, {
    required this.businessId,
    ReviewRepository? reviewRepository,
  })  : _reviewRepository = reviewRepository,
        super(const IncidentAnalyticsState());

  Future<void> load([AnalyticsPeriod? period, int? newBusinessId]) async {
    if (newBusinessId != null && newBusinessId > 0) {
      businessId = newBusinessId;
    }
    final p = period ?? state.period;
    if (businessId <= 0) {
      emit(IncidentAnalyticsState(period: p, error: 'errors.no_business'.tr()));
      return;
    }

    emit(IncidentAnalyticsState(
      period: p,
      isLoading: true,
      data: state.data,
      reviewStats: state.reviewStats,
    ));
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: p.days - 1));
    try {
      final analyticsFuture = _repository.getAnalytics(
        businessId: businessId,
        startDate: start,
        endDate: now,
      );
      final statsFuture = _fetchReviewStatsSafe();
      final data = await analyticsFuture;
      final reviewStats = await statsFuture;
      emit(IncidentAnalyticsState(
        period: p,
        data: data,
        reviewStats: reviewStats ?? state.reviewStats,
      ));
    } on ApiException catch (e) {
      emit(IncidentAnalyticsState(period: p, error: e.message));
    } catch (_) {
      emit(IncidentAnalyticsState(period: p, error: 'errors.unknown'.tr()));
    }
  }

  Future<PartnerReviewStats?> _fetchReviewStatsSafe() async {
    final repo = _reviewRepository;
    if (repo == null) return null;
    try {
      final page = await repo.getBusinessReviews(businessId: businessId, page: 0, size: 1);
      return page.stats;
    } catch (_) {
      return null;
    }
  }
}
