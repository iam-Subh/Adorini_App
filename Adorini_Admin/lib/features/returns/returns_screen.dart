import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../orders/order_detail_screen.dart';
import 'admin_returns_api.dart';

/// Return requests: approve or reject, then mark received (restocks).
class ReturnsScreen extends ConsumerStatefulWidget {
  const ReturnsScreen({super.key});

  @override
  ConsumerState<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends ConsumerState<ReturnsScreen> {
  List<AdminReturn> _returns = <AdminReturn>[];

  /// Starts on the queue that needs action.
  String? _statusFilter = ReturnStatuses.requested;
  bool _loading = true;
  String? _error;

  AdminReturnsApi get _api => AdminReturnsApi(ref.read(dioProvider));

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
      final List<AdminReturn> rows = await _api.listReturns(status: _statusFilter);
      if (mounted) setState(() => _returns = rows);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyDioError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(AdminReturn item) async {
    final AdminReturn? updated = await showModalBottomSheet<AdminReturn>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _ReturnSheet(item: item, api: _api),
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Return ${ReturnStatuses.label(updated.status).toLowerCase()}.')),
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
            children: <Widget>[
              for (final String? status in <String?>[
                ReturnStatuses.requested,
                ReturnStatuses.approved,
                ReturnStatuses.completed,
                ReturnStatuses.rejected,
                null,
              ]) ...<Widget>[
                ChoiceChip(
                  label: Text(status == null ? 'All' : ReturnStatuses.label(status)),
                  selected: _statusFilter == status,
                  onSelected: (_) {
                    setState(() => _statusFilter = status);
                    _load();
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (_returns.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: <Widget>[
            const SizedBox(height: 120),
            Center(
              child: Text(
                _statusFilter == ReturnStatuses.requested
                    ? 'No returns waiting for a decision.'
                    : 'No returns here.',
                style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: _returns.length,
        separatorBuilder: (BuildContext context, int index) => const SizedBox(height: 8),
        itemBuilder: (BuildContext context, int index) {
          final AdminReturn r = _returns[index];
          return Card(
            elevation: 0,
            color: AppColors.surfaceContainerLowest,
            child: ListTile(
              onTap: () => _open(r),
              title: Text('${r.productName} · size ${r.nominalSize}', style: AppTypography.bodyMdBold),
              subtitle: Text(
                '${r.orderNumber} · ${returnReasonLabel(r.reason)}\n'
                '${r.customerName ?? 'Customer'} · ${_shortDate(r.createdAt)}',
              ),
              isThreeLine: true,
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(formatRupees(r.refundAmountPaise), style: AppTypography.bodyMdBold),
                  const SizedBox(height: 4),
                  _StatusChip(status: r.status),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

String _shortDate(DateTime d) {
  const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${d.day} ${months[d.month - 1]}';
}

class _ReturnSheet extends StatefulWidget {
  const _ReturnSheet({required this.item, required this.api});

  final AdminReturn item;
  final AdminReturnsApi api;

  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  late final TextEditingController _note =
      TextEditingController(text: widget.item.adminNote ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _move(String status) async {
    if (status == ReturnStatuses.completed) {
      final bool? ok = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: const Text('Item received back?'),
          content: Text(
            'Confirm the item has arrived and passed inspection. '
            '${widget.item.quantity} unit(s) go back into stock.\n\n'
            'Then refund ${formatRupees(widget.item.refundAmountPaise)} by hand — '
            '${widget.item.isCod ? 'by bank transfer or UPI to the customer' : 'from the Cashfree dashboard'}. '
            'The app does not send refunds.',
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Confirm')),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final AdminReturn updated = await widget.api.review(
        returnId: widget.item.id,
        status: status,
        adminNote: _note.text,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyDioError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AdminReturn r = widget.item;
    final List<String> moves = ReturnStatuses.nextFrom(r.status);
    final TextStyle muted = AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          top: AppSpacing.md,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(child: Text(r.productName, style: AppTypography.titleMd)),
                  _StatusChip(status: r.status),
                ],
              ),
              const SizedBox(height: 4),
              Text('Size ${r.nominalSize} · ${r.colour} · qty ${r.quantity}', style: muted),
              const SizedBox(height: AppSpacing.sm),
              _Line('Reason', returnReasonLabel(r.reason)),
              if (r.comment != null && r.comment!.isNotEmpty) _Line('Customer note', r.comment!),
              _Line('Customer', '${r.customerName ?? '—'} · ${r.customerPhone ?? '—'}'),
              _Line(
                'Paid by',
                r.paymentMethod == null
                    ? '—'
                    : r.isCod
                        ? 'Cash on delivery'
                        : 'Online (${r.paymentMethod})',
              ),
              _Line('Refund due', formatRupees(r.refundAmountPaise)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          OrderDetailScreen(orderId: r.orderId),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: Text('Open order ${r.orderNumber}'),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _note,
                enabled: !_saving && moves.isNotEmpty,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Staff note (optional)',
                  hintText: 'e.g. Pickup booked; refund sent on 12 Dec via UPI',
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(_error!, style: AppTypography.bodyMd.copyWith(color: AppColors.error)),
              ],
              const SizedBox(height: AppSpacing.md),
              if (moves.isEmpty)
                Text(
                  'This return is closed.',
                  style: muted,
                  textAlign: TextAlign.center,
                )
              else
                Row(
                  children: <Widget>[
                    for (final String status in moves) ...<Widget>[
                      Expanded(
                        child: status == ReturnStatuses.rejected
                            ? OutlinedButton(
                                onPressed: _saving ? null : () => _move(status),
                                style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                                child: Text(ReturnStatuses.actionLabel(status)),
                              )
                            : ElevatedButton(
                                onPressed: _saving ? null : () => _move(status),
                                child: Text(ReturnStatuses.actionLabel(status)),
                              ),
                      ),
                      if (status != moves.last) const SizedBox(width: AppSpacing.sm),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
            ),
          ),
          Expanded(child: Text(value, style: AppTypography.bodyMd)),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      ReturnStatuses.requested => Colors.orange.shade700,
      ReturnStatuses.approved => AppColors.primary,
      ReturnStatuses.completed => Colors.green.shade700,
      _ => AppColors.error,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        ReturnStatuses.label(status),
        style: AppTypography.bodyMd.copyWith(fontSize: 11, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
