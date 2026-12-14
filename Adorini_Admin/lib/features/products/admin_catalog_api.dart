import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';

import '../../core/constants/api_constants.dart';

class AdminCategory {
  const AdminCategory({
    required this.id,
    required this.slug,
    required this.name,
    required this.isActive,
  });

  factory AdminCategory.fromJson(Map<String, dynamic> json) {
    return AdminCategory(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      isActive: json['isActive'] as bool,
    );
  }

  final String id;
  final String slug;
  final String name;
  final bool isActive;
}

class AdminBrand {
  const AdminBrand({
    required this.id,
    required this.slug,
    required this.name,
    required this.isActive,
  });

  factory AdminBrand.fromJson(Map<String, dynamic> json) {
    return AdminBrand(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      isActive: json['isActive'] as bool,
    );
  }

  final String id;
  final String slug;
  final String name;
  final bool isActive;
}

class AdminProduct {
  const AdminProduct({
    required this.id,
    required this.slug,
    required this.name,
    this.description,
    required this.categoryId,
    this.brandId,
    required this.pricePaise,
    this.compareAtPricePaise,
    required this.fabricType,
    this.printTechnique,
    required this.isFreeSize,
    this.pieces,
    required this.isActive,
    required this.hasSizeChart,
    required this.variantCount,
  });

  factory AdminProduct.fromJson(Map<String, dynamic> json) {
    return AdminProduct(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      categoryId: json['categoryId'] as String,
      brandId: json['brandId'] as String?,
      pricePaise: json['pricePaise'] as int,
      compareAtPricePaise: json['compareAtPricePaise'] as int?,
      fabricType: json['fabricType'] as String,
      printTechnique: json['printTechnique'] as String?,
      isFreeSize: json['isFreeSize'] as bool? ?? false,
      pieces: json['pieces'] as int?,
      isActive: json['isActive'] as bool? ?? true,
      hasSizeChart: json['hasSizeChart'] as bool? ?? false,
      variantCount: json['variantCount'] as int? ?? 0,
    );
  }

  final String id;
  final String slug;
  final String name;
  final String? description;
  final String categoryId;
  final String? brandId;
  final int pricePaise;
  final int? compareAtPricePaise;
  final String fabricType;
  final String? printTechnique;
  final bool isFreeSize;
  final int? pieces;
  final bool isActive;
  final bool hasSizeChart;
  final int variantCount;
}

class AdminVariant {
  const AdminVariant({
    required this.id,
    required this.productId,
    required this.sku,
    required this.nominalSize,
    required this.colour,
    this.pricePaise,
    required this.stockQuantity,
    required this.isActive,
  });

  factory AdminVariant.fromJson(Map<String, dynamic> json) {
    return AdminVariant(
      id: json['id'] as String,
      productId: json['productId'] as String,
      sku: json['sku'] as String,
      nominalSize: json['nominalSize'] as int,
      colour: json['colour'] as String,
      pricePaise: json['pricePaise'] as int?,
      stockQuantity: json['stockQuantity'] as int,
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  final String id;
  final String productId;
  final String sku;
  final int nominalSize;
  final String colour;
  final int? pricePaise;
  final int stockQuantity;
  final bool isActive;
}

class AdminEnquiry {
  const AdminEnquiry({
    required this.id,
    required this.productId,
    required this.productName,
    required this.requestedSize,
    required this.contactPhone,
    this.message,
    required this.status,
    this.adminResponse,
    required this.createdAt,
  });

  factory AdminEnquiry.fromJson(Map<String, dynamic> json) {
    return AdminEnquiry(
      id: json['id'] as String,
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      requestedSize: json['requestedSize'] as String,
      contactPhone: json['contactPhone'] as String,
      message: json['message'] as String?,
      status: json['status'] as String,
      adminResponse: json['adminResponse'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final String productId;
  final String productName;
  final String requestedSize;
  final String contactPhone;
  final String? message;
  final String status;
  final String? adminResponse;
  final DateTime createdAt;
}

/// One image the caller selected to upload, already read into memory —
/// `file_picker` hands back bytes directly, no separate File I/O step.
class PickedImage {
  const PickedImage({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
}

/// A size/colour line the caller is adding alongside the product.
class VariantInput {
  const VariantInput({
    required this.sku,
    required this.nominalSize,
    required this.colour,
    required this.stockQuantity,
    this.pricePaise,
  });

  final String sku;
  final int nominalSize;
  final String colour;
  final int stockQuantity;
  final int? pricePaise;
}

/// Talks to `AdminCatalogController` (`src/modules/admin/`). Every call here
/// requires the signed-in account to have `isAdmin: true` — enforced
/// server-side by `AdminGuard`, not checked client-side.
class AdminCatalogApi {
  AdminCatalogApi(this._dio);

  final Dio _dio;

  /// Used as the "is this account actually staff?" probe right after login —
  /// any admin route works for this, this one is just the cheapest.
  Future<void> assertAdmin() async {
    await _dio.get<dynamic>(
      ApiConstants.adminProducts,
      queryParameters: <String, int>{'limit': 1},
    );
  }

  Future<List<AdminCategory>> listCategories() async {
    final Response<List<dynamic>> response = await _dio.get<List<dynamic>>(
      ApiConstants.adminCategories,
    );
    return response.data!
        .map(
          (dynamic json) =>
              AdminCategory.fromJson(json as Map<String, dynamic>),
        )
        .toList();
  }

  Future<List<AdminBrand>> listBrands() async {
    final Response<List<dynamic>> response = await _dio.get<List<dynamic>>(
      ApiConstants.adminBrands,
    );
    return response.data!
        .map(
          (dynamic json) => AdminBrand.fromJson(json as Map<String, dynamic>),
        )
        .toList();
  }

  Future<List<AdminProduct>> listProducts({
    bool includeInactive = true,
    int limit = 100,
    int offset = 0,
  }) async {
    final Response<List<dynamic>> response = await _dio.get<List<dynamic>>(
      ApiConstants.adminProducts,
      queryParameters: <String, dynamic>{
        'includeInactive': includeInactive,
        'limit': limit,
        'offset': offset,
      },
    );
    return response.data!
        .map((dynamic json) => AdminProduct.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<AdminProduct> createProduct({
    required String slug,
    required String name,
    String? description,
    required String categoryId,
    String? brandId,
    required int pricePaise,
    int? compareAtPricePaise,
    required String fabricType,
    String? printTechnique,
    bool isFreeSize = false,
    int? pieces,
  }) async {
    final Response<Map<String, dynamic>> response = await _dio
        .post<Map<String, dynamic>>(
          ApiConstants.adminProducts,
          data: <String, dynamic>{
            'slug': slug,
            'name': name,
            if (description != null && description.isNotEmpty)
              'description': description,
            'categoryId': categoryId,
            'brandId': ?brandId,
            'pricePaise': pricePaise,
            'compareAtPricePaise': ?compareAtPricePaise,
            'fabricType': fabricType,
            'printTechnique': ?printTechnique,
            'isFreeSize': isFreeSize,
            'pieces': ?pieces,
          },
        );
    return AdminProduct.fromJson(response.data!);
  }

  Future<AdminProduct> updateProduct(
    String productId,
    Map<String, dynamic> patch,
  ) async {
    final Response<Map<String, dynamic>> response =
        await _dio.patch<Map<String, dynamic>>(
      ApiConstants.adminProduct(productId),
      data: patch,
    );
    return AdminProduct.fromJson(response.data!);
  }

  Future<List<AdminVariant>> listVariants(String productId) async {
    final Response<List<dynamic>> response = await _dio.get<List<dynamic>>(
      ApiConstants.adminProductVariants(productId),
    );
    return response.data!
        .map((dynamic json) => AdminVariant.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<AdminVariant> createVariant(String productId, VariantInput variant) async {
    final Response<Map<String, dynamic>> response =
        await _dio.post<Map<String, dynamic>>(
      ApiConstants.adminVariants,
      data: <String, dynamic>{
        'productId': productId,
        'sku': variant.sku,
        'nominalSize': variant.nominalSize,
        'colour': variant.colour,
        'stockQuantity': variant.stockQuantity,
        if (variant.pricePaise != null) 'pricePaise': variant.pricePaise,
      },
    );
    return AdminVariant.fromJson(response.data!);
  }

  Future<AdminVariant> updateVariant(
    String variantId,
    Map<String, dynamic> patch,
  ) async {
    final Response<Map<String, dynamic>> response =
        await _dio.patch<Map<String, dynamic>>(
      ApiConstants.adminVariant(variantId),
      data: patch,
    );
    return AdminVariant.fromJson(response.data!);
  }

  /// Uploads gallery images for a product, in list order — the first image
  /// ever uploaded for a product becomes its catalog thumbnail
  /// (`AdminCatalogService.attachProductMedia`, `displayOrder: 0`).
  Future<void> uploadProductMedia(
    String productId,
    List<PickedImage> images,
  ) async {
    if (images.isEmpty) return;

    final FormData form = FormData();
    for (final PickedImage image in images) {
      form.files.add(
        MapEntry<String, MultipartFile>(
          'images',
          MultipartFile.fromBytes(
            image.bytes,
            filename: image.filename,
            contentType: MediaType.parse(image.mimeType),
          ),
        ),
      );
    }

    await _dio.post<List<dynamic>>(
      ApiConstants.adminProductMedia(productId),
      data: form,
    );
  }

  Future<List<AdminEnquiry>> listEnquiries({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final Response<List<dynamic>> response = await _dio.get<List<dynamic>>(
      ApiConstants.adminSizeEnquiries,
      queryParameters: <String, dynamic>{
        'status': ?status,
        'limit': limit,
        'offset': offset,
      },
    );
    return response.data!
        .map((dynamic json) => AdminEnquiry.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<AdminEnquiry> respondToEnquiry({
    required String enquiryId,
    required String status,
    String? adminResponse,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _dio.patch<Map<String, dynamic>>(
      ApiConstants.adminSizeEnquiry(enquiryId),
      data: <String, dynamic>{
        'status': status,
        'adminResponse': ?adminResponse,
      },
    );
    return AdminEnquiry.fromJson(response.data!);
  }
}
