import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import 'admin_orders_api.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  AdminOrderDetail? _order;
  bool _loading = true;
  bool _acting = false;
  bool _didMutate = false;
  String? _error;

  AdminOrdersApi get _api => AdminOrdersApi(ref.read(dioProvider));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final AdminOrderDetail detail = await _api.getOrder(widget.orderId);
      if (mounted) {
        setState(() => _order = detail);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = friendlyDioError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _confirm() async {
    setState(() => _acting = true);
    try {
      final AdminOrderDetail updated = await _api.confirmOrder(widget.orderId);
      _didMutate = true;
      if (mounted) {
        setState(() => _order = updated);
        _showSnack('Order confirmed.');
      }
    } catch (e) {
      _showSnack(friendlyDioError(e));
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _ship() async {
    final bool auto = _order?.autoShipping ?? false;
    final TextEditingController waybillCtrl = TextEditingController();
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            final bool hasWaybill = waybillCtrl.text.trim().isNotEmpty;
            return AlertDialog(
              title: const Text('Ship this order'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    auto
                        ? 'Leave the waybill empty to book the pickup with Delhivery '
                            'automatically, or enter one if you already booked it.'
                        : 'Book the parcel in your Delhivery dashboard first, then '
                            'enter its waybill (AWB) number. Tracking and delivery '
                            'updates depend on it.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: waybillCtrl,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: auto
                          ? 'Delhivery waybill (optional)'
                          : 'Delhivery waybill (required)',
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: auto || hasWaybill
                      ? () => Navigator.of(dialogContext).pop(true)
                      : null,
                  child: Text(auto && !hasWaybill ? 'Book & ship' : 'Mark shipped'),
                ),
              ],
            );
          },
        );
      },
    );

    final String waybill = waybillCtrl.text.trim();
    waybillCtrl.dispose();
    if (proceed != true) return;

    setState(() => _acting = true);
    try {
      final AdminOrderDetail updated = await _api.shipOrder(
        widget.orderId,
        waybill: waybill.isEmpty ? null : waybill,
      );
      _didMutate = true;
      if (mounted) {
        setState(() => _order = updated);
        _showSnack(updated.delhiveryWaybill != null
            ? 'Shipped · waybill ${updated.delhiveryWaybill}'
            : 'Order marked as shipped.');
      }
    } catch (e) {
      _showSnack(friendlyDioError(e));
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _markDelivered() async {
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Mark as delivered?'),
        content: const Text(
          'Use this only when the customer has received the parcel but the '
          'Delhivery update has not come through. Cash-on-delivery orders are '
          'recorded as paid, and the return window starts now.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Mark delivered'),
          ),
        ],
      ),
    );
    if (proceed != true) return;

    setState(() => _acting = true);
    try {
      final AdminOrderDetail updated = await _api.markDelivered(widget.orderId);
      _didMutate = true;
      if (mounted) {
        setState(() => _order = updated);
        _showSnack('Order marked as delivered.');
      }
    } catch (e) {
      _showSnack(friendlyDioError(e));
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _cancel() async {
    final TextEditingController reasonCtrl = TextEditingController();
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Cancel order?'),
          content: TextField(
            controller: reasonCtrl,
            decoration: const InputDecoration(
              labelText: 'Cancellation reason (optional)',
              hintText: 'e.g. Customer requested cancellation',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Back'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirm cancel'),
            ),
          ],
        );
      },
    );

    final String reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (proceed != true) return;

    setState(() => _acting = true);
    try {
      final AdminOrderDetail updated = await _api.cancelOrder(
        widget.orderId,
        reason: reason.isEmpty ? null : reason,
      );
      _didMutate = true;
      if (mounted) {
        setState(() => _order = updated);
        _showSnack('Order cancelled.');
      }
    } catch (e) {
      _showSnack(friendlyDioError(e));
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final AdminOrderDetail? order = _order;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) Navigator.of(context).pop(_didMutate);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(order?.orderNumber ?? 'Order detail')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(_error!),
                        const SizedBox(height: AppSpacing.sm),
                        ElevatedButton(onPressed: _load, child: const Text('Retry')),
                      ],
                    ),
                  )
                : order == null
                    ? const SizedBox.shrink()
                    : ListView(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        children: <Widget>[
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Status: ${order.status.replaceAll('_', ' ')}',
                                    style: AppTypography.titleMd,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Payment: ${order.paymentMethod} (${order.paymentStatus})',
                                  ),
                                  if (order.delhiveryWaybill != null) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Text('Waybill: ${order.delhiveryWaybill!}'),
                                  ],
                                  if (order.cancellationReason != null) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Cancelled reason: ${order.cancellationReason!}',
                                      style: TextStyle(color: AppColors.error),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text('Delivery address', style: AppTypography.labelBold),
                                  const SizedBox(height: 6),
                                  Text(order.shippingAddress.recipientName,
                                      style: AppTypography.bodyMdBold),
                                  Text(order.shippingAddress.recipientPhone),
                                  Text(order.shippingAddress.formatted),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text('Items (${order.itemCount})',
                                      style: AppTypography.labelBold),
                                  const SizedBox(height: AppSpacing.base),
                                  ...order.items.map(
                                    (AdminOrderLine line) => Padding(
                                      padding: const EdgeInsets.only(bottom: AppSpacing.base),
                                      child: Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Text(line.productName,
                                                    style: AppTypography.bodyMdBold),
                                                Text(
                                                  '${line.sku} • Size ${line.nominalSize} • ${line.colour} × ${line.quantity}',
                                                  style: AppTypography.bodyMd.copyWith(
                                                    fontSize: 12,
                                                    color: AppColors.onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(formatRupees(line.lineTotalPaise),
                                              style: AppTypography.bodyMdBold),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Divider(),
                                  _AmountRow('Subtotal', formatRupees(order.subtotalPaise)),
                                  if (order.discountPaise > 0)
                                    _AmountRow('Discount', '-${formatRupees(order.discountPaise)}'),
                                  _AmountRow('Delivery', formatRupees(order.deliveryFeePaise)),
                                  if (order.walletCreditPaise > 0)
                                    _AmountRow(
                                      'Wallet credit',
                                      '-${formatRupees(order.walletCreditPaise)}',
                                    ),
                                  const SizedBox(height: 4),
                                  _AmountRow(
                                    'Total',
                                    formatRupees(order.totalPaise),
                                    bold: true,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (order.canConfirm) ...<Widget>[
                            ElevatedButton.icon(
                              onPressed: _acting ? null : _confirm,
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Confirm order'),
                            ),
                            const SizedBox(height: AppSpacing.base),
                          ],
                          if (order.canShip) ...<Widget>[
                            ElevatedButton.icon(
                              onPressed: _acting ? null : _ship,
                              icon: const Icon(Icons.local_shipping_outlined),
                              label: const Text('Mark shipped'),
                            ),
                            const SizedBox(height: AppSpacing.base),
                          ],
                          if (order.canMarkDelivered) ...<Widget>[
                            ElevatedButton.icon(
                              onPressed: _acting ? null : _markDelivered,
                              icon: const Icon(Icons.inventory_2_outlined),
                              label: const Text('Mark delivered'),
                            ),
                            const SizedBox(height: AppSpacing.base),
                          ],
                          if (order.canCancel)
                            OutlinedButton.icon(
                              onPressed: _acting ? null : _cancel,
                              icon: const Icon(Icons.cancel_outlined, color: AppColors.error),
                              label: const Text(
                                'Cancel order',
                                style: TextStyle(color: AppColors.error),
                              ),
                            ),
                        ],
                      ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = bold ? AppTypography.bodyMdBold : AppTypography.bodyMd;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
