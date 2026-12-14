import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';

/// Return statuses, in the order a return moves through them.
class ReturnStatuses {
  const ReturnStatuses._();

  static const String requested = 'REQUESTED';
  static const String approved = 'APPROVED';
  static const String rejected = 'REJECTED';
  static const String completed = 'COMPLETED';

  /// The moves the backend allows from each status.
  static List<String> nextFrom(String status) {
    switch (status) {
      case requested:
        return const <String>[approved, rejected];
      case approved:
        return const <String>[completed, rejected];
      default:
        return const <String>[];
    }
  }

  static String label(String status) {
    switch (status) {
      case requested:
        return 'Requested';
      case approved:
        return 'Approved';
      case rejected:
        return 'Rejected';
      case completed:
        return 'Completed';
      default:
        return status;
    }
  }

  /// What pressing the button for [status] means, in words.
  static String actionLabel(String status) {
    switch (status) {
      case approved:
        return 'Approve';
      case rejected:
        return 'Reject';
      case completed:
        return 'Item received';
      default:
        return status;
    }
  }
}

/// Return reasons as the buyer app shows them.
String returnReasonLabel(String reason) {
  const Map<String, String> labels = <String, String>{
    'SIZE_TOO_SMALL': 'Size too small',
    'SIZE_TOO_LARGE': 'Size too large',
    'QUALITY_NOT_AS_EXPECTED': 'Quality not as expected',
    'WRONG_ITEM_RECEIVED': 'Wrong item received',
    'DAMAGED_ON_ARRIVAL': 'Damaged on arrival',
    'COLOUR_DIFFERENT': 'Colour different',
    'CHANGED_MY_MIND': 'Changed my mind',
    'OTHER': 'Other',
  };
  return labels[reason] ?? reason;
}

class AdminReturn {
  const AdminReturn({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.productName,
    required this.nominalSize,
    required this.colour,
    required this.quantity,
    required this.reason,
    required this.status,
    required this.createdAt,
    required this.refundAmountPaise,
    this.comment,
    this.fitTag,
    this.adminNote,
    this.resolvedAt,
    this.customerName,
    this.customerPhone,
    this.paymentMethod,
    this.paymentStatus,
  });

  factory AdminReturn.fromJson(Map<String, dynamic> json) {
    DateTime? parseOpt(String key) {
      final Object? raw = json[key];
      return raw is String ? DateTime.parse(raw).toLocal() : null;
    }

    return AdminReturn(
      id: json['id'] as String,
      orderId: json['orderId'] as String,
      orderNumber: json['orderNumber'] as String,
      productName: json['productName'] as String,
      nominalSize: json['nominalSize'] as int,
      colour: json['colour'] as String,
      quantity: json['quantity'] as int,
      reason: json['reason'] as String,
      comment: json['comment'] as String?,
      fitTag: json['fitTag'] as String?,
      status: json['status'] as String,
      adminNote: json['adminNote'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      resolvedAt: parseOpt('resolvedAt'),
      customerName: json['customerName'] as String?,
      customerPhone: json['customerPhone'] as String?,
      paymentMethod: json['paymentMethod'] as String?,
      paymentStatus: json['paymentStatus'] as String?,
      refundAmountPaise: json['refundAmountPaise'] as int? ?? 0,
    );
  }

  final String id;
  final String orderId;
  final String orderNumber;
  final String productName;
  final int nominalSize;
  final String colour;
  final int quantity;
  final String reason;
  final String? comment;
  final String? fitTag;
  final String status;
  final String? adminNote;
  final DateTime createdAt;
  final DateTime? resolvedAt;
  final String? customerName;
  final String? customerPhone;
  final String? paymentMethod;
  final String? paymentStatus;
  final int refundAmountPaise;

  bool get isCod => paymentMethod == 'COD';
}

class AdminReturnsApi {
  AdminReturnsApi(this._dio);

  final Dio _dio;

  Future<List<AdminReturn>> listReturns({String? status}) async {
    final Response<List<dynamic>> response = await _dio.get<List<dynamic>>(
      ApiConstants.adminReturns,
      queryParameters: <String, dynamic>{
        'status': ?status,
        'limit': 100,
      },
    );
    return (response.data ?? <dynamic>[])
        .map((dynamic e) => AdminReturn.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Moves a return on. Completing it puts the items back in stock; it does
  /// not refund — that is done by hand (see the screen).
  Future<AdminReturn> review({
    required String returnId,
    required String status,
    String? adminNote,
  }) async {
    final Response<Map<String, dynamic>> response =
        await _dio.patch<Map<String, dynamic>>(
      ApiConstants.adminReturn(returnId),
      data: <String, dynamic>{
        'status': status,
        if (adminNote != null && adminNote.trim().isNotEmpty) 'adminNote': adminNote.trim(),
      },
    );
    return AdminReturn.fromJson(response.data!);
  }
}
