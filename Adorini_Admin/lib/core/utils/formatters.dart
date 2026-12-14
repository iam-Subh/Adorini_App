import 'package:dio/dio.dart';

String formatRupees(int paise) {
  final int rupees = paise ~/ 100;
  final String digits = rupees.abs().toString();
  final String prefix = paise < 0 ? '-₹' : '₹';
  if (digits.length <= 3) return '$prefix$digits';

  final String lastThree = digits.substring(digits.length - 3);
  final String rest = digits.substring(0, digits.length - 3);
  final StringBuffer buf = StringBuffer();
  for (int i = 0; i < rest.length; i++) {
    final int posFromEnd = rest.length - i;
    buf.write(rest[i]);
    if (posFromEnd > 1 && posFromEnd.isOdd) {
      buf.write(',');
    }
  }
  return '$prefix$buf,$lastThree';
}

String friendlyDioError(Object error) {
  if (error is DioException) {
    final dynamic data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final dynamic msg = data['message'];
      if (msg is String && msg.isNotEmpty) return msg;
      if (msg is List && msg.isNotEmpty) {
        return msg.map((dynamic e) => e.toString()).join('; ');
      }
    }
    return error.message ?? 'Request failed.';
  }
  return error.toString();
}
