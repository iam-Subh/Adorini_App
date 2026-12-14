import 'dart:async';

import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cftheme/cftheme.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';

/// What the Cashfree checkout reported when it closed.
///
/// This is only the SDK's view, and it is not trusted on its own: the order
/// is confirmed by the backend asking Cashfree directly (or by the webhook).
/// A reported success just means "go and check now".
class CashfreeResult {
  const CashfreeResult.success() : completed = true, message = null;
  const CashfreeResult.failure(this.message) : completed = false;

  final bool completed;
  final String? message;
}

/// Thin wrapper over the callback-style Cashfree SDK, turning one payment
/// into one awaitable call.
class CashfreePayment {
  const CashfreePayment._();

  /// SANDBOX unless the build says otherwise. Release builds must pass
  /// `--dart-define=CASHFREE_ENV=PRODUCTION`, matching the backend's
  /// `CASHFREE_ENV` — a sandbox session cannot be opened in production mode
  /// and vice versa.
  static CFEnvironment get environment {
    const String env = String.fromEnvironment('CASHFREE_ENV', defaultValue: 'SANDBOX');
    return env.toUpperCase() == 'PRODUCTION'
        ? CFEnvironment.PRODUCTION
        : CFEnvironment.SANDBOX;
  }

  /// Opens Cashfree's hosted checkout (UPI, cards, net banking, wallets) for
  /// [paymentSessionId] and completes when the buyer finishes or backs out.
  ///
  /// [cashfreeOrderId] is the id the backend registered with Cashfree — the
  /// order *number*, not the order's UUID.
  static Future<CashfreeResult> pay({
    required String cashfreeOrderId,
    required String paymentSessionId,
  }) {
    final Completer<CashfreeResult> completer = Completer<CashfreeResult>();
    final CFPaymentGatewayService service = CFPaymentGatewayService();

    service.setCallback(
      (String _) {
        if (!completer.isCompleted) {
          completer.complete(const CashfreeResult.success());
        }
      },
      (CFErrorResponse error, String _) {
        if (!completer.isCompleted) {
          completer.complete(CashfreeResult.failure(error.getMessage()));
        }
      },
    );

    try {
      final CFSession session = CFSessionBuilder()
          .setEnvironment(environment)
          .setOrderId(cashfreeOrderId)
          .setPaymentSessionId(paymentSessionId)
          .build();

      final CFTheme theme = CFThemeBuilder()
          .setNavigationBarBackgroundColorColor('#74593F')
          .setNavigationBarTextColor('#FFFFFF')
          .setPrimaryTextColor('#1E1B19')
          .setBackgroundColor('#FFF8F5')
          .build();

      service.doPayment(
        CFWebCheckoutPaymentBuilder().setSession(session).setTheme(theme).build(),
      );
    } on CFException catch (e) {
      if (!completer.isCompleted) {
        completer.complete(CashfreeResult.failure(e.message));
      }
    }

    return completer.future;
  }
}
