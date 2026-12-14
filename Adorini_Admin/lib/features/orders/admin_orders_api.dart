import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';

class AdminOrderSummary {
  const AdminOrderSummary({
    required this.id,
    required this.orderNumber,
    required this.userId,
    this.customerName,
    this.customerPhone,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.totalPaise,
    required this.itemCount,
    this.delhiveryWaybill,
    required this.createdAt,
  });

  factory AdminOrderSummary.fromJson(Map<String, dynamic> json) {
    return AdminOrderSummary(
      id: json['id'] as String,
      orderNumber: json['orderNumber'] as String,
      userId: json['userId'] as String,
      customerName: json['customerName'] as String?,
      customerPhone: json['customerPhone'] as String?,
      status: json['status'] as String,
      paymentMethod: json['paymentMethod'] as String,
      paymentStatus: json['paymentStatus'] as String,
      totalPaise: json['totalPaise'] as int,
      itemCount: json['itemCount'] as int,
      delhiveryWaybill: json['delhiveryWaybill'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final String orderNumber;
  final String userId;
  final String? customerName;
  final String? customerPhone;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final int totalPaise;
  final int itemCount;
  final String? delhiveryWaybill;
  final DateTime createdAt;
}

class AdminOrderLine {
  const AdminOrderLine({
    required this.id,
    required this.productName,
    required this.sku,
    required this.nominalSize,
    required this.colour,
    required this.unitPricePaise,
    required this.quantity,
    required this.lineTotalPaise,
  });

  factory AdminOrderLine.fromJson(Map<String, dynamic> json) {
    return AdminOrderLine(
      id: json['id'] as String,
      productName: json['productName'] as String,
      sku: json['sku'] as String,
      nominalSize: json['nominalSize'] as int,
      colour: json['colour'] as String,
      unitPricePaise: json['unitPricePaise'] as int,
      quantity: json['quantity'] as int,
      lineTotalPaise: json['lineTotalPaise'] as int,
    );
  }

  final String id;
  final String productName;
  final String sku;
  final int nominalSize;
  final String colour;
  final int unitPricePaise;
  final int quantity;
  final int lineTotalPaise;
}

class AdminShippingAddress {
  const AdminShippingAddress({
    required this.recipientName,
    required this.recipientPhone,
    required this.line1,
    this.line2,
    required this.city,
    required this.state,
    required this.pincode,
  });

  factory AdminShippingAddress.fromJson(Map<String, dynamic> json) {
    return AdminShippingAddress(
      recipientName: json['recipientName'] as String,
      recipientPhone: json['recipientPhone'] as String,
      line1: json['line1'] as String,
      line2: json['line2'] as String?,
      city: json['city'] as String,
      state: json['state'] as String,
      pincode: json['pincode'] as String,
    );
  }

  final String recipientName;
  final String recipientPhone;
  final String line1;
  final String? line2;
  final String city;
  final String state;
  final String pincode;

  String get formatted => <String>[
        line1,
        if (line2 != null && line2!.isNotEmpty) line2!,
        '$city, $state $pincode',
      ].join(', ');
}

class AdminOrderDetail extends AdminOrderSummary {
  const AdminOrderDetail({
    required super.id,
    required super.orderNumber,
    required super.userId,
    super.customerName,
    super.customerPhone,
    required super.status,
    required super.paymentMethod,
    required super.paymentStatus,
    required super.totalPaise,
    required super.itemCount,
    super.delhiveryWaybill,
    required super.createdAt,
    required this.subtotalPaise,
    required this.discountPaise,
    required this.deliveryFeePaise,
    required this.walletCreditPaise,
    required this.shippingAddress,
    this.codVerifiedAt,
    this.shippedAt,
    this.deliveredAt,
    this.cancelledAt,
    this.cancellationReason,
    this.restockedAt,
    required this.canConfirm,
    required this.canShip,
    required this.canCancel,
    required this.canMarkDelivered,
    required this.autoShipping,
    required this.items,
  });

  factory AdminOrderDetail.fromJson(Map<String, dynamic> json) {
    final AdminOrderSummary summary = AdminOrderSummary.fromJson(json);
    DateTime? parseOpt(String key) =>
        json[key] == null ? null : DateTime.parse(json[key] as String);

    return AdminOrderDetail(
      id: summary.id,
      orderNumber: summary.orderNumber,
      userId: summary.userId,
      customerName: summary.customerName,
      customerPhone: summary.customerPhone,
      status: summary.status,
      paymentMethod: summary.paymentMethod,
      paymentStatus: summary.paymentStatus,
      totalPaise: summary.totalPaise,
      itemCount: summary.itemCount,
      delhiveryWaybill: summary.delhiveryWaybill,
      createdAt: summary.createdAt,
      subtotalPaise: json['subtotalPaise'] as int,
      discountPaise: json['discountPaise'] as int,
      deliveryFeePaise: json['deliveryFeePaise'] as int,
      walletCreditPaise: json['walletCreditPaise'] as int,
      shippingAddress: AdminShippingAddress.fromJson(
        json['shippingAddress'] as Map<String, dynamic>,
      ),
      codVerifiedAt: parseOpt('codVerifiedAt'),
      shippedAt: parseOpt('shippedAt'),
      deliveredAt: parseOpt('deliveredAt'),
      cancelledAt: parseOpt('cancelledAt'),
      cancellationReason: json['cancellationReason'] as String?,
      restockedAt: parseOpt('restockedAt'),
      canConfirm: json['canConfirm'] as bool? ?? false,
      canShip: json['canShip'] as bool? ?? false,
      canCancel: json['canCancel'] as bool? ?? false,
      canMarkDelivered: json['canMarkDelivered'] as bool? ?? false,
      autoShipping: json['autoShipping'] as bool? ?? false,
      items: (json['items'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => AdminOrderLine.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final int subtotalPaise;
  final int discountPaise;
  final int deliveryFeePaise;
  final int walletCreditPaise;
  final AdminShippingAddress shippingAddress;
  final DateTime? codVerifiedAt;
  final DateTime? shippedAt;
  final DateTime? deliveredAt;
  final DateTime? cancelledAt;
  final String? cancellationReason;
  final DateTime? restockedAt;
  final bool canConfirm;
  final bool canShip;
  final bool canCancel;
  final bool canMarkDelivered;

  /// True when "ship" books the parcel with Delhivery itself; otherwise the
  /// waybill from a manual Delhivery booking is required.
  final bool autoShipping;
  final List<AdminOrderLine> items;
}

class AdminOrdersApi {
  AdminOrdersApi(this._dio);

  final Dio _dio;

  Future<List<AdminOrderSummary>> listOrders({
    String? status,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final Response<List<dynamic>> response = await _dio.get<List<dynamic>>(
      ApiConstants.adminOrders,
      queryParameters: <String, dynamic>{
        'status': ?status,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'limit': limit,
        'offset': offset,
      },
    );
    return response.data!
        .map((dynamic e) => AdminOrderSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AdminOrderDetail> getOrder(String orderId) async {
    final Response<Map<String, dynamic>> response =
        await _dio.get<Map<String, dynamic>>(ApiConstants.adminOrder(orderId));
    return AdminOrderDetail.fromJson(response.data!);
  }

  Future<AdminOrderDetail> confirmOrder(String orderId) async {
    final Response<Map<String, dynamic>> response =
        await _dio.post<Map<String, dynamic>>(ApiConstants.adminOrderConfirm(orderId));
    return AdminOrderDetail.fromJson(response.data!);
  }

  Future<AdminOrderDetail> shipOrder(String orderId, {String? waybill}) async {
    final Response<Map<String, dynamic>> response =
        await _dio.post<Map<String, dynamic>>(
      ApiConstants.adminOrderShip(orderId),
      data: <String, dynamic>{
        if (waybill != null && waybill.trim().isNotEmpty) 'waybill': waybill.trim(),
      },
    );
    return AdminOrderDetail.fromJson(response.data!);
  }

  /// Fallback when Delhivery's "delivered" update never arrives.
  Future<AdminOrderDetail> markDelivered(String orderId) async {
    final Response<Map<String, dynamic>> response =
        await _dio.post<Map<String, dynamic>>(ApiConstants.adminOrderDeliver(orderId));
    return AdminOrderDetail.fromJson(response.data!);
  }

  Future<AdminOrderDetail> cancelOrder(String orderId, {String? reason}) async {
    final Response<Map<String, dynamic>> response =
        await _dio.post<Map<String, dynamic>>(
      ApiConstants.adminOrderCancel(orderId),
      data: <String, dynamic>{
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return AdminOrderDetail.fromJson(response.data!);
  }
}
