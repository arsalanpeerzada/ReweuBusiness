/// Mirrors `PartnerReviewsPageResponse` (`GET /api/reviews/business/{businessId}`).
class PartnerReview {
  final int reviewId;
  final double rating;
  final String reviewText;
  final DateTime createdAt;
  final String authorName;
  final String? authorAvatarUrl;
  final int? branchId;
  final String? branchName;
  final String? itemName;
  final String reviewSource;
  final List<ReviewDimensionChip> dimensions;
  final int? incidentId;
  final String? incidentCode;
  final String? incidentSeverity;
  final String? incidentStatus;

  const PartnerReview({
    required this.reviewId,
    required this.rating,
    required this.reviewText,
    required this.createdAt,
    required this.authorName,
    this.authorAvatarUrl,
    this.branchId,
    this.branchName,
    this.itemName,
    this.reviewSource = 'APP',
    this.dimensions = const [],
    this.incidentId,
    this.incidentCode,
    this.incidentSeverity,
    this.incidentStatus,
  });

  bool get hasIncident => incidentId != null && incidentId! > 0;

  factory PartnerReview.fromJson(Map<String, dynamic> json) {
    final dims = (json['dimensions'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ReviewDimensionChip.fromJson)
        .toList();

    return PartnerReview(
      reviewId: _toInt(json['reviewId']),
      rating: _toDouble(json['rating']),
      reviewText: json['reviewText']?.toString() ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      authorName: json['authorName']?.toString().trim().isNotEmpty == true
          ? json['authorName'].toString().trim()
          : 'Customer',
      authorAvatarUrl: json['authorAvatarUrl']?.toString(),
      branchId: json['branchId'] != null ? _toInt(json['branchId']) : null,
      branchName: json['branchName']?.toString(),
      itemName: json['itemName']?.toString(),
      reviewSource: json['reviewSource']?.toString() ?? 'APP',
      dimensions: dims,
      incidentId: json['incidentId'] != null ? _toInt(json['incidentId']) : null,
      incidentCode: json['incidentCode']?.toString(),
      incidentSeverity: json['incidentSeverity']?.toString(),
      incidentStatus: json['incidentStatus']?.toString(),
    );
  }
}

class ReviewDimensionChip {
  final String name;
  final int score;

  const ReviewDimensionChip({required this.name, required this.score});

  factory ReviewDimensionChip.fromJson(Map<String, dynamic> json) {
    return ReviewDimensionChip(
      name: json['name']?.toString() ?? '',
      score: _toInt(json['score']),
    );
  }
}

class PartnerReviewStats {
  final double averageRating;
  final int totalReviews;
  final double moodIndex;
  final Map<int, int> starCounts;

  const PartnerReviewStats({
    this.averageRating = 0,
    this.totalReviews = 0,
    this.moodIndex = 0,
    this.starCounts = const {5: 0, 4: 0, 3: 0, 2: 0, 1: 0},
  });

  double starPercent(int star) {
    if (totalReviews <= 0) return 0;
    return (starCounts[star] ?? 0) / totalReviews;
  }

  factory PartnerReviewStats.fromJson(Map<String, dynamic> json) {
    final counts = <int, int>{5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    final rawStars = json['starCounts'];
    if (rawStars is Map) {
      rawStars.forEach((k, v) {
        final star = int.tryParse(k.toString());
        if (star != null && star >= 1 && star <= 5) {
          counts[star] = _toInt(v);
        }
      });
    }
    return PartnerReviewStats(
      averageRating: _toDouble(json['averageRating']),
      totalReviews: _toInt(json['totalReviews']),
      moodIndex: _toDouble(json['moodIndex']),
      starCounts: counts,
    );
  }
}

class PartnerReviewsPage {
  final List<PartnerReview> items;
  final bool isLast;
  final int totalElements;
  final PartnerReviewStats stats;
  final bool fromCache;

  const PartnerReviewsPage({
    required this.items,
    required this.isLast,
    required this.totalElements,
    required this.stats,
    this.fromCache = false,
  });

  factory PartnerReviewsPage.fromJson(Map<String, dynamic> json, {bool fromCache = false}) {
    final items = (json['content'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PartnerReview.fromJson)
        .toList();
    return PartnerReviewsPage(
      items: items,
      isLast: json['last'] != false,
      totalElements: _toInt(json['totalElements']),
      stats: PartnerReviewStats.fromJson(json),
      fromCache: fromCache,
    );
  }
}

int _toInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

double _toDouble(dynamic v) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0.0;
}
