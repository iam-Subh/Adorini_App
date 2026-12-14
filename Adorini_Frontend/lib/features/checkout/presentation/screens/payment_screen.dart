import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/money.dart';
import '../../data/cashfree_payment.dart';
import '../../data/checkout_api.dart';
import '../../domain/checkout_providers.dart';

enum _Phase { working, paid, confirming, unpaid, closed }

/// Takes a prepaid order through Cashfree and confirms the result with the
/// backend.
///
/// Opened straight after placing the order (with the session the placement
/// returned) and from order details to finish an unpaid order (with no
/// session — one is fetched). Pops when the buyer is done; the caller then
/// shows the order.
class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({
    required this.orderId,
    required this.orderNumber,
    required this.totalPaise,
    this.paymentSessionId,
    super.key,
  });

  final String orderId;

  /// The id Cashfree knows the order by.
  final String orderNumber;
  final int totalPaise;
  final String? paymentSessionId;

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  /// After the SDK reports success, how long to keep asking before telling
  /// the buyer it is still being confirmed. Cashfree usually settles UPI in a
  /// few seconds.
  static const int _confirmAttempts = 5;
  static const Duration _confirmInterval = Duration(seconds: 2);

  _Phase _phase = _Phase.working;
  String _workingLabel = 'Opening secure payment…';
  String? _message;
  String? _retrySessionId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final String? session = widget.paymentSessionId;
    if (session != null) {
      await _launch(session);
      return;
    }
    // Coming back to an unpaid order: ask where it stands first, which also
    // hands back a live session if one can still be paid.
    final PaymentCheck? check = await _check();
    if (check == null || !mounted) return;
    if (check.isPaid) {
      setState(() => _phase = _Phase.paid);
    } else if (check.canRetry) {
      await _launch(check.paymentSessionId!);
    } else {
      setState(() => _phase = _Phase.closed);
    }
  }

  Future<void> _launch(String sessionId) async {
    setState(() {
      _phase = _Phase.working;
      _workingLabel = 'Opening secure payment…';
      _message = null;
    });

    final CashfreeResult result = await CashfreePayment.pay(
      cashfreeOrderId: widget.orderNumber,
      paymentSessionId: sessionId,
    );
    if (!mounted) return;

    setState(() => _workingLabel = 'Confirming your payment…');

    // Even a reported failure is checked: the SDK can lose track of a payment
    // that actually went through (app backgrounded mid-UPI, for example).
    final int attempts = result.completed ? _confirmAttempts : 1;
    for (int attempt = 0; attempt < attempts; attempt++) {
      if (attempt > 0) await Future<void>.delayed(_confirmInterval);
      if (!mounted) return;

      final PaymentCheck? check = await _check();
      if (check == null || !mounted) return;

      if (check.isPaid) {
        setState(() => _phase = _Phase.paid);
        return;
      }
      _retrySessionId = check.paymentSessionId;
    }

    setState(() {
      if (result.completed) {
        _phase = _Phase.confirming;
      } else {
        _phase = _retrySessionId != null ? _Phase.unpaid : _Phase.closed;
        _message = result.message;
      }
    });
  }

  /// Null when the check itself failed; the error is already on screen.
  Future<PaymentCheck?> _check() async {
    try {
      return await ref.read(checkoutApiProvider).confirmPayment(widget.orderId);
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.unpaid;
          _message = apiErrorMessage(e);
        });
      }
      return null;
    }
  }

  void _done() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Leaving mid-check would skip the confirmation; everything else may
      // go back freely — the order stays in their history either way.
      canPop: _phase != _Phase.working,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Payment'),
          automaticallyImplyLeading: _phase != _Phase.working,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.containerMargin),
            child: _buildPhase(),
          ),
        ),
      ),
    );
  }

  Widget _buildPhase() {
    switch (_phase) {
      case _Phase.working:
        return _Status(
          icon: null,
          title: _workingLabel,
          body: 'Order ${widget.orderNumber} · ${widget.totalPaise.asRupees}',
        );
      case _Phase.paid:
        return _Status(
          icon: Icons.check_circle_outline,
          iconColor: AppColors.primary,
          title: 'Payment received',
          body: 'Thank you! Order ${widget.orderNumber} is confirmed.',
          primaryLabel: 'VIEW ORDER',
          onPrimary: _done,
        );
      case _Phase.confirming:
        return _Status(
          icon: Icons.hourglass_top_outlined,
          title: 'Confirming your payment',
          body: 'This can take a minute. If money has left your account, your '
              'order will update to Confirmed on its own — there is no need to '
              'pay again.',
          primaryLabel: 'VIEW ORDER',
          onPrimary: _done,
        );
      case _Phase.unpaid:
        return _Status(
          icon: Icons.error_outline,
          iconColor: AppColors.error,
          title: 'Payment not completed',
          body: <String>[
            if (_message != null && _message!.isNotEmpty) _message!,
            'Your order is saved. You can try again now, or finish payment '
                'later from My Orders.',
          ].join('\n\n'),
          primaryLabel: _retrySessionId != null ? 'TRY AGAIN' : 'CHECK AGAIN',
          onPrimary: _retrySessionId != null ? () => _launch(_retrySessionId!) : _start,
          secondaryLabel: 'VIEW ORDER',
          onSecondary: _done,
        );
      case _Phase.closed:
        return _Status(
          icon: Icons.timer_off_outlined,
          title: 'Payment window closed',
          body: <String>[
            if (_message != null && _message!.isNotEmpty) _message!,
            'This order can no longer be paid online. Cancel it from order '
                'details to release the items, then place it again.',
          ].join('\n\n'),
          primaryLabel: 'VIEW ORDER',
          onPrimary: _done,
        );
    }
  }
}

class _Status extends StatelessWidget {
  const _Status({
    required this.icon,
    required this.title,
    required this.body,
    this.iconColor,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  /// Null shows a progress indicator instead.
  final IconData? icon;
  final Color? iconColor;
  final String title;
  final String body;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Spacer(),
        Center(
          child: icon == null
              ? const SizedBox(
                  width: 48,
                  height: 48,
                  child: CircularProgressIndicator(),
                )
              : Icon(icon, size: 64, color: iconColor ?? AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(title, style: AppTypography.titleMd, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.sm),
        Text(
          body,
          style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const Spacer(),
        if (primaryLabel != null)
          ElevatedButton(onPressed: onPrimary, child: Text(primaryLabel!)),
        if (secondaryLabel != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
        ],
      ],
    );
  }
}
