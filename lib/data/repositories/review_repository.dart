import '../models/review.dart';
import '../../core/config/api_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/api_service.dart';
import '../../core/storage/storage_service.dart';

class ReviewRepository {
  final ApiService _apiService;
  final StorageService? cache;

  ReviewRepository(this._apiService, {this.cache});

  Future<PartnerReviewsPage> getBusinessReviews({
    required int businessId,
    int? branchId,
    String? filter,
    String? search,
    int page = 0,
    int? size,
  }) async {
    final cacheKey =
        'reviews_${businessId}_${branchId ?? 'all'}_${filter ?? 'ALL'}_${search ?? ''}';
    try {
      final raw = await _apiService.getBusinessReviews(
        businessId,
        branchId: branchId,
        filter: filter,
        search: search,
        page: page,
        size: size ?? AppConfig.incidentPageSize,
      );
      if (page == 0) await cache?.writeCache(cacheKey, raw);
      return PartnerReviewsPage.fromJson(raw);
    } on ApiException catch (e) {
      if (page == 0 && e.isOffline) {
        final cached = await cache?.readCache(cacheKey);
        if (cached is Map<String, dynamic>) {
          return PartnerReviewsPage.fromJson(cached, fromCache: true);
        }
      }
      rethrow;
    }
  }
}
