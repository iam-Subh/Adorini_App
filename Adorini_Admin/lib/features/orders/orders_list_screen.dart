import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import 'admin_orders_api.dart';
import 'order_detail_screen.dart';

const List<String> _orderStatuses = <String>[
  'ORDERED',
  'PENDING_VERIFICATION',
  'CONFIRMED',
  'SHIPPED',
  'DELIVERY_FAILED',
  'DELIVERED',
  'CANCELLED',
];

class OrdersListScreen extends ConsumerStatefulWidget {
  const OrdersListScreen({super.key});

  @override
  ConsumerState<OrdersListScreen> createState() => _OrdersListScreenState();
}

class _OrdersListScreenState extends ConsumerState<OrdersListScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<AdminOrderSummary> _orders = <AdminOrderSummary>[];
  String? _statusFilter;
  bool _loading = true;
  String? _error;

  AdminOrdersApi get _api => AdminOrdersApi(ref.read(dioProvider));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final List<AdminOrderSummary> rows = await _api.listOrders(
        status: _statusFilter,
        search: _searchController.text,
      );
      if (mounted) {
        setState(() => _orders = rows);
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search order #, name, or phone',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _load();
                      },
                    ),
            ),
            onSubmitted: (_) => _load(),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: <Widget>[
              FilterChip(
                label: const Text('All'),
                selected: _statusFilter == null,
                onSelected: (_) {
                  setState(() => _statusFilter = null);
                  _load();
                },
              ),
              for (final String status in _orderStatuses) ...<Widget>[
                const SizedBox(width: AppSpacing.base),
                FilterChip(
                  label: Text(status.replaceAll('_', ' ')),
                  selected: _statusFilter == status,
                  onSelected: (_) {
                    setState(() => _statusFilter = status);
                    _load();
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: AppSpacing.sm),
                          ElevatedButton(onPressed: _load, child: const Text('Retry')),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _orders.isEmpty
                          ? ListView(
                              children: const <Widget>[
                                SizedBox(height: 80),
                                Center(child: Text('No orders match the current filter.')),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              itemCount: _orders.length,
                              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.base),
                              itemBuilder: (BuildContext context, int index) {
                                final AdminOrderSummary order = _orders[index];
                                return Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.all(AppSpacing.sm),
                                    title: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            order.orderNumber,
                                            style: AppTypography.bodyMdBold,
                                          ),
                                        ),
                                        _OrderStatusBadge(status: order.status),
                                      ],
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        <String>[
                                          order.customerName ?? 'Customer',
                                          if (order.customerPhone != null) order.customerPhone!,
                                          '${order.itemCount} item${order.itemCount == 1 ? '' : 's'}',
                                          formatRupees(order.totalPaise),
                                          '${order.paymentMethod} (${order.paymentStatus})',
                                        ].join(' • '),
                                        style: AppTypography.bodyMd.copyWith(
                                          fontSize: 13,
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () async {
                                      final bool? changed = await Navigator.of(context).push<bool>(
                                        MaterialPageRoute<bool>(
                                          builder: (_) => OrderDetailScreen(orderId: order.id),
                                        ),
                                      );
                                      if (changed == true) {
                                        await _load();
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
        ),
      ],
    );
  }
}

class _OrderStatusBadge extends StatelessWidget {
  const _OrderStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      'DELIVERED' || 'CONFIRMED' => AppColors.primary,
      'CANCELLED' || 'DELIVERY_FAILED' => AppColors.error,
      _ => AppColors.onSurfaceVariant,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: AppTypography.labelBold.copyWith(fontSize: 10, color: color),
      ),
    );
  }
}
