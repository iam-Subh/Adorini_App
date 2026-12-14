import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/constants/domain_enums.dart';

/// A gallery item. [isOfficial] is the trust signal the whole product is built
/// around — official and buyer media arrive in separate arrays precisely so a
/// client cannot render a buyer photo under the "Official Media" badge.
class MediaItem {
  const MediaItem({
    required this.id,
    required this.url,
    required this.type,
    required this.isOfficial,
    this.altText,
  });

  factory MediaItem.fromJson(Map<String, dynamic> json) {
    return MediaItem(
      id: json['id'] as String,
      url: json['url'] as String,
      type: MediaType.fromWire(json['type'] as String),
      altText: json['altText'] as String?,
      isOfficial: json['isOfficial'] as bool,
    );
  }

  final String id;
  final String url;
  final MediaType type;
  final String? altText;
  final bool isOfficial;
}

/// A buyable size/colour combination. The cart takes [id] as its `variantId` —
/// never the product id.
class ProductVariant {
  const ProductVariant({
    required this.id,
    required this.sku,
    required this.nominalSize,
    required this.colour,
    required this.pricePaise,
    required this.stockQuantity,
    required this.inStock,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      id: json['id'] as String,
      sku: json['sku'] as String,
      nominalSize: json['nominalSize'] as int,
      colour: json['colour'] as String,
      pricePaise: json['pricePaise'] as int,
      stockQuantity: json['stockQuantity'] as int,
      inStock: json['inStock'] as bool,
    );
  }

  final String id;
  final String sku;
  final int nominalSize;
  final String colour;
  final int pricePaise;
  final int stockQuantity;
  final bool inStock;
}

class ReviewSummary {
  const ReviewSummary({
    required this.totalCount,
    required this.ratingCounts,
    required this.fitTagCounts,
    this.averageRating,
  });

  factory ReviewSummary.fromJson(Map<String, dynamic> json) {
    return ReviewSummary(
      totalCount: json['totalCount'] as int,
      // Null rather than 0 when there are no reviews — 0.0 stars reads as a
      // bad product rather than an unreviewed one.
      averageRating: (json['averageRating'] as num?)?.toDouble(),
      ratingCounts:
          (json['ratingCounts'] as Map<String, dynamic>? ?? <String, dynamic>{})
              .map((String k, dynamic v) => MapEntry<String, int>(k, v as int)),
      fitTagCounts:
          (json['fitTagCounts'] as Map<String, dynamic>? ?? <String, dynamic>{})
              .map((String k, dynamic v) => MapEntry<String, int>(k, v as int)),
    );
  }

  final int totalCount;
  final double? averageRating;
  final Map<String, int> ratingCounts;
  final Map<String, int> fitTagCounts;

  /// Powers the "most buyers say this runs small" line above the size chart.
  FitTag? get dominantFitTag {
    if (fitTagCounts.isEmpty) return null;
    final MapEntry<String, int> top = fitTagCounts.entries.reduce(
        (MapEntry<String, int> a, MapEntry<String, int> b) =>
            a.value >= b.value ? a : b);
    return top.value > 0 ? FitTag.fromWire(top.key) : null;
  }
}

class MeasurementRange {
  const MeasurementRange({required this.minCm, required this.maxCm});

  factory MeasurementRange.fromJson(Map<String, dynamic> json) {
    return MeasurementRange(
      minCm: json['minCm'] as int,
      maxCm: json['maxCm'] as int,
    );
  }

  final int minCm;
  final int maxCm;

  String get formatted => minCm == maxCm ? '$minCm' : '$minCm–$maxCm';
}

class SizeChartRow {
  const SizeChartRow({
    required this.nominalSize,
    required this.bust,
    required this.waist,
    required this.hip,
    required this.garmentLengthCm,
    required this.fitAdvice,
  });

  factory SizeChartRow.fromJson(Map<String, dynamic> json) {
    return SizeChartRow(
      nominalSize: json['nominalSize'] as int,
      bust: MeasurementRange.fromJson(json['bust'] as Map<String, dynamic>),
      waist: MeasurementRange.fromJson(json['waist'] as Map<String, dynamic>),
      hip: MeasurementRange.fromJson(json['hip'] as Map<String, dynamic>),
      garmentLengthCm: json['garmentLengthCm'] as int,
      fitAdvice: json['fitAdvice'] as String,
    );
  }

  final int nominalSize;
  final MeasurementRange bust;
  final MeasurementRange waist;
  final MeasurementRange hip;
  final int garmentLengthCm;
  final String fitAdvice;
}

class SizeChart {
  const SizeChart({
    required this.fabricType,
    required this.stretches,
    required this.measurementNote,
    required this.rows,
    this.guidanceNote,
  });

  factory SizeChart.fromJson(Map<String, dynamic> json) {
    return SizeChart(
      fabricType: FabricType.fromWire(json['fabricType'] as String),
      stretches: json['stretches'] as bool,
      guidanceNote: json['guidanceNote'] as String?,
      measurementNote: json['measurementNote'] as String,
      rows: (json['rows'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => SizeChartRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final FabricType fabricType;
  final bool stretches;
  final String? guidanceNote;
  final String measurementNote;
  final List<SizeChartRow> rows;
}

class ProductDetail {
  const ProductDetail({
    required this.id,
    required this.slug,
    required this.name,
    required this.pricePaise,
    required this.fabricType,
    required this.categoryName,
    required this.variants,
    required this.availableSizes,
    required this.availableColours,
    required this.officialMedia,
    required this.buyerMedia,
    required this.reviewSummary,
    this.isFreeSize = false,
    this.pieces,
    this.description,
    this.compareAtPricePaise,
    this.printTechnique,
    this.sizeChart,
  });

  factory ProductDetail.fromJson(Map<String, dynamic> json) {
    List<MediaItem> media(String key) =>
        (json[key] as List<dynamic>? ?? <dynamic>[])
            .map((dynamic e) => MediaItem.fromJson(e as Map<String, dynamic>))
            .toList();

    final Map<String, dynamic>? rawChart =
        json['sizeChart'] as Map<String, dynamic>?;

    return ProductDetail(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      pricePaise: json['pricePaise'] as int,
      compareAtPricePaise: json['compareAtPricePaise'] as int?,
      fabricType: FabricType.fromWire(json['fabricType'] as String),
      printTechnique:
          PrintTechnique.fromWire(json['printTechnique'] as String?),
      isFreeSize: json['isFreeSize'] as bool? ?? false,
      pieces: json['pieces'] as int?,
      categoryName:
          (json['category'] as Map<String, dynamic>)['name'] as String,
      variants: (json['variants'] as List<dynamic>? ?? <dynamic>[])
          .map(
              (dynamic e) => ProductVariant.fromJson(e as Map<String, dynamic>))
          .toList(),
      availableSizes:
          (json['availableSizes'] as List<dynamic>? ?? <dynamic>[]).cast<int>(),
      availableColours:
          (json['availableColours'] as List<dynamic>? ?? <dynamic>[])
              .cast<String>(),
      officialMedia: media('officialMedia'),
      buyerMedia: media('buyerMedia'),
      // Null when the product has no chart, or a malformed one — the UI falls
      // back to the size-enquiry form.
      sizeChart: rawChart == null ? null : SizeChart.fromJson(rawChart),
      reviewSummary:
          ReviewSummary.fromJson(json['reviewSummary'] as Map<String, dynamic>),
    );
  }

  final String id;
  final String slug;
  final String name;
  final String? description;
  final int pricePaise;
  final int? compareAtPricePaise;
  final FabricType fabricType;
  final PrintTechnique? printTechnique;
  final bool isFreeSize;
  final int? pieces;
  final String categoryName;
  final List<ProductVariant> variants;
  final List<int> availableSizes;
  final List<String> availableColours;
  final List<MediaItem> officialMedia;
  final List<MediaItem> buyerMedia;
  final SizeChart? sizeChart;
  final ReviewSummary reviewSummary;

  bool get isDiscounted =>
      compareAtPricePaise != null && compareAtPricePaise! > pricePaise;

  /// The variant to add to the cart for a chosen size/colour, or null if that
  /// combination is not stocked.
  ProductVariant? variantFor({int? size, String? colour}) {
    for (final ProductVariant v in variants) {
      final bool sizeMatches =
          isFreeSize || (size != null && v.nominalSize == size);
      final bool colourMatches =
          colour == null || availableColours.length <= 1 || v.colour == colour;
      if (sizeMatches && colourMatches) {
        return v;
      }
    }
    return null;
  }
}

class ReviewItem {
  const ReviewItem({
    required this.id,
    required this.rating,
    required this.isVerifiedPurchase,
    required this.createdAt,
    required this.media,
    this.body,
    this.fitTag,
    this.purchasedNominalSize,
    this.reviewerName,
  });

  factory ReviewItem.fromJson(Map<String, dynamic> json) {
    return ReviewItem(
      id: json['id'] as String,
      rating: json['rating'] as int,
      body: json['body'] as String?,
      fitTag: FitTag.fromWire(json['fitTag'] as String?),
      purchasedNominalSize: json['purchasedNominalSize'] as int?,
      isVerifiedPurchase: json['isVerifiedPurchase'] as bool? ?? false,
      reviewerName: json['reviewerName'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      media: (json['media'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => MediaItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final String id;
  final int rating;
  final String? body;
  final FitTag? fitTag;
  final int? purchasedNominalSize;
  final bool isVerifiedPurchase;
  final String? reviewerName;
  final DateTime createdAt;
  final List<MediaItem> media;
}

/// A photo attached to a new review, already read into memory.
class ReviewPhoto {
  const ReviewPhoto({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

class ReviewPage {
  const ReviewPage({required this.items, this.nextCursor});

  factory ReviewPage.fromJson(Map<String, dynamic> json) {
    return ReviewPage(
      items: (json['items'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => ReviewItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      nextCursor: json['nextCursor'] as String?,
    );
  }

  final List<ReviewItem> items;
  final String? nextCursor;
}

class SizeEnquiryResult {
  const SizeEnquiryResult(
      {required this.id, required this.requestedSize, required this.status});

  factory SizeEnquiryResult.fromJson(Map<String, dynamic> json) {
    return SizeEnquiryResult(
      id: json['id'] as String,
      requestedSize: json['requestedSize'] as String,
      status: json['status'] as String,
    );
  }

  final String id;
  final String requestedSize;
  final String status;
}

class PdpApi {
  PdpApi(this._dio);

  final Dio _dio;

  /// Keyed by **slug**, not id — `/pdp/:slug`.
  Future<ProductDetail> getProductDetail(String slug) async {
    final Response<Map<String, dynamic>> response =
        await _dio.get<Map<String, dynamic>>(ApiConstants.productDetail(slug));
    return ProductDetail.fromJson(response.data!);
  }

  /// For sizes outside the stocked 40–48 band. [requestedSize] is free text
  /// ("50", "custom 46 with longer sleeves") — that is the whole point.
  /// Works signed-out, so a contact phone is always required.
  Future<SizeEnquiryResult> createSizeEnquiry({
    required String slug,
    required String requestedSize,
    required String contactPhone,
    String? message,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _dio.post<Map<String, dynamic>>(
      ApiConstants.sizeEnquiry(slug),
      data: <String, String>{
        'requestedSize': requestedSize,
        'contactPhone': contactPhone,
        if (message != null && message.isNotEmpty) 'message': message,
      },
    );
    return SizeEnquiryResult.fromJson(response.data!);
  }

  Future<ReviewPage> listReviews(
    String slug, {
    FitTag? fitTag,
    String? cursor,
    int limit = 10,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _dio.get<Map<String, dynamic>>(
      ApiConstants.productReviews(slug),
      queryParameters: <String, dynamic>{
        if (fitTag != null) 'fitTag': fitTag.wire,
        if (cursor != null) 'cursor': cursor,
        'limit': limit,
      },
    );
    return ReviewPage.fromJson(response.data!);
  }

  /// [photos]: up to 5 JPEG / PNG / WebP images of at most 5 MB each — the
  /// server rejects anything else.
  Future<ReviewItem> createReview({
    required String slug,
    required int rating,
    String? body,
    FitTag? fitTag,
    int? purchasedNominalSize,
    List<ReviewPhoto> photos = const <ReviewPhoto>[],
  }) async {
    final FormData formData = FormData.fromMap(<String, dynamic>{
      'rating': rating.toString(),
      if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
      if (fitTag != null) 'fitTag': fitTag.wire,
      if (purchasedNominalSize != null)
        'purchasedNominalSize': purchasedNominalSize.toString(),
    });
    for (final ReviewPhoto photo in photos) {
      formData.files.add(
        MapEntry<String, MultipartFile>(
          'photos',
          MultipartFile.fromBytes(
            photo.bytes,
            filename: photo.filename,
            contentType: DioMediaType.parse(photo.mimeType),
          ),
        ),
      );
    }
    final Response<Map<String, dynamic>> response =
        await _dio.post<Map<String, dynamic>>(
      ApiConstants.productReviews(slug),
      data: formData,
    );
    return ReviewItem.fromJson(response.data!);
  }
}
