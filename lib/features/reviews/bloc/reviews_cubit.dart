import 'package:easy_localization/easy_localization.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/api_exception.dart';
import '../../../data/models/review.dart';
import '../../../data/repositories/review_repository.dart';

class ReviewsState extends Equatable {
  final int businessId;
  final int? branchId;
  final String filter;
  final String search;
  final List<PartnerReview> reviews;
  final PartnerReviewStats stats;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final bool fromCache;
  final String? error;

  const ReviewsState({
    this.businessId = 0,
    this.branchId,
    this.filter = 'ALL',
    this.search = '',
    this.reviews = const [],
    this.stats = const PartnerReviewStats(),
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.fromCache = false,
    this.error,
  });

  ReviewsState copyWith({
    int? businessId,
    int? branchId,
    bool clearBranch = false,
    String? filter,
    String? search,
    List<PartnerReview>? reviews,
    PartnerReviewStats? stats,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    bool? fromCache,
    String? error,
    bool clearError = false,
  }) {
    return ReviewsState(
      businessId: businessId ?? this.businessId,
      branchId: clearBranch ? null : (branchId ?? this.branchId),
      filter: filter ?? this.filter,
      search: search ?? this.search,
      reviews: reviews ?? this.reviews,
      stats: stats ?? this.stats,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      fromCache: fromCache ?? this.fromCache,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [
        businessId,
        branchId,
        filter,
        search,
        reviews,
        stats.averageRating,
        stats.totalReviews,
        stats.moodIndex,
        isLoading,
        isLoadingMore,
        hasMore,
        fromCache,
        error,
      ];
}

class ReviewsCubit extends Cubit<ReviewsState> {
  final ReviewRepository _repository;
  int _nextPage = 0;

  ReviewsCubit(this._repository) : super(const ReviewsState());

  Future<void> load({
    required int businessId,
    int? branchId,
    bool keepBranch = false,
    String? filter,
    String? search,
    bool showSpinner = true,
  }) async {
    final targetBranch = keepBranch ? state.branchId : branchId;
    final targetFilter = filter ?? state.filter;
    final targetSearch = search ?? state.search;

    if (businessId <= 0) {
      emit(state.copyWith(
        businessId: businessId,
        isLoading: false,
        error: 'errors.no_business'.tr(),
      ));
      return;
    }

    emit(state.copyWith(
      businessId: businessId,
      branchId: targetBranch,
      clearBranch: targetBranch == null,
      filter: targetFilter,
      search: targetSearch,
      isLoading: showSpinner,
      clearError: true,
    ));

    _nextPage = 0;
    try {
      final page = await _repository.getBusinessReviews(
        businessId: businessId,
        branchId: targetBranch,
        filter: targetFilter,
        search: targetSearch,
        page: 0,
      );
      _nextPage = 1;
      emit(state.copyWith(
        reviews: page.items,
        stats: page.stats,
        isLoading: false,
        isLoadingMore: false,
        hasMore: !page.isLast && !page.fromCache,
        fromCache: page.fromCache,
        clearError: true,
      ));
    } on ApiException catch (e) {
      emit(state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: e.message,
      ));
    } catch (_) {
      emit(state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        error: 'errors.unknown'.tr(),
      ));
    }
  }

  Future<void> setFilter(String filter) => load(
        businessId: state.businessId,
        keepBranch: true,
        filter: filter,
      );

  Future<void> setBranch(int? branchId) => load(
        businessId: state.businessId,
        branchId: branchId,
      );

  Future<void> setSearch(String search) => load(
        businessId: state.businessId,
        keepBranch: true,
        search: search,
        showSpinner: false,
      );

  Future<void> refresh() => load(
        businessId: state.businessId,
        keepBranch: true,
        showSpinner: state.reviews.isEmpty,
      );

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore || state.businessId <= 0) {
      return;
    }
    emit(state.copyWith(isLoadingMore: true));
    try {
      final page = await _repository.getBusinessReviews(
        businessId: state.businessId,
        branchId: state.branchId,
        filter: state.filter,
        search: state.search,
        page: _nextPage,
      );
      _nextPage++;
      final seen = state.reviews.map((r) => r.reviewId).toSet();
      final merged = [
        ...state.reviews,
        ...page.items.where((r) => seen.add(r.reviewId)),
      ];
      emit(state.copyWith(
        reviews: merged,
        stats: page.stats,
        isLoadingMore: false,
        hasMore: !page.isLast && !page.fromCache,
      ));
    } catch (_) {
      emit(state.copyWith(isLoadingMore: false));
    }
  }
}
