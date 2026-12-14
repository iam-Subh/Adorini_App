import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/domain_enums.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/money.dart';
import '../../../cart/data/cart_api.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../growth/domain/wallet_providers.dart';
import '../../../growth/data/wallet_api.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/checkout_api.dart';
import '../../domain/checkout_providers.dart';
import '../widgets/add_address_sheet.dart';
import 'cod_verification_screen.dart';
import 'payment_screen.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  String? _addressId;
  PaymentMethod _paymentMethod = PaymentMethod.cod;
  bool _useWallet = false;
  bool _placing = false;
  String? _error;

  Future<void> _openAddAddressModal() async {
    final Address? created = await AddAddressSheet.show(context);
    if (created != null && mounted) {
      setState(() => _addressId = created.id);
    }
  }

  Future<void> _place() async {
    if (_addressId == null) return;
    setState(() {
      _placing = true;
      _error = null;
    });

    try {
      final PlacedOrder order = await ref.read(checkoutApiProvider).place(
            addressId: _addressId!,
            paymentMethod: _paymentMethod,
            walletCreditPaise: ref.read(walletCreditProvider),
            couponCode: ref.read(couponCodeProvider),
          );

      // The cart was emptied server-side in the same transaction.
      ref.invalidate(cartControllerProvider);
      ref.read(couponCodeProvider.notifier).state = null;
      ref.read(walletCreditProvider.notifier).state = 0;

      if (!mounted) return;

      if (order.requiresCodVerification) {
        // COD sits in PENDING_VERIFICATION until the intent code is confirmed.
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => CodVerificationScreen(order: order),
          ),
        );
        if (mounted) context.go('/profile/orders/${order.orderId}');
      } else if (order.paymentMethod != PaymentMethod.cod) {
        // Prepaid: Cashfree takes the payment, then the backend confirms it
        // with Cashfree. A missing session (Cashfree unreachable at placement)
        // is fetched by the payment screen itself.
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => PaymentScreen(
              orderId: order.orderId,
              orderNumber: order.orderNumber,
              totalPaise: order.totalPaise,
              paymentSessionId: order.paymentSessionId,
            ),
          ),
        );
        if (mounted) context.go('/profile/orders/${order.orderId}');
      } else {
        context.go('/profile/orders/${order.orderId}');
      }
    } on DioException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Address>> addresses = ref.watch(addressListProvider);
    final AsyncValue<WalletBalance> wallet = ref.watch(walletBalanceProvider);
    final AsyncValue<CartView> cart = ref.watch(cartControllerProvider);

    // Default to the address already marked default.
    addresses.whenData((List<Address> items) {
      if (_addressId == null && items.isNotEmpty) {
        _addressId = items.firstWhere((Address a) => a.isDefault, orElse: () => items.first).id;
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.containerMargin),
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Delivery address', style: AppTypography.labelBold),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add New'),
                onPressed: _openAddAddressModal,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          addresses.when(
            data: (List<Address> items) {
              if (items.isEmpty) {
                return Card(
                  elevation: 0,
                  color: AppColors.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    side: BorderSide(color: AppColors.outline.withValues(alpha: 0.2)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      children: <Widget>[
                        const Icon(
                          Icons.location_on_outlined,
                          size: 38,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text('No saved addresses yet', style: AppTypography.bodyLgBold),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Add a delivery address to complete your order',
                          style: AppTypography.bodyMd.copyWith(fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.add),
                          label: const Text('ADD ADDRESS'),
                          onPressed: _openAddAddressModal,
                        ),
                      ],
                    ),
                  ),
                );
              }
              return RadioGroup<String>(
                groupValue: _addressId,
                onChanged: (String? value) => setState(() => _addressId = value),
                child: Column(
                  children: items
                      .map((Address address) => Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(
                                color: _addressId == address.id
                                    ? AppColors.primary
                                    : AppColors.outline.withValues(alpha: 0.15),
                                width: _addressId == address.id ? 1.5 : 1.0,
                              ),
                            ),
                            child: RadioListTile<String>(
                              value: address.id,
                              title: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      address.recipientName,
                                      style: AppTypography.bodyMdBold,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (address.isDefault) ...<Widget>[
                                    const SizedBox(width: AppSpacing.xs),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryContainer,
                                        borderRadius: BorderRadius.circular(AppRadius.sm),
                                      ),
                                      child: Text(
                                        'DEFAULT',
                                        style: AppTypography.bodyMd.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${address.formatted}\nPhone: +${address.recipientPhone}',
                                  style: AppTypography.bodyMd.copyWith(fontSize: 13),
                                ),
                              ),
                            ),
                          ))
                      .toList(),
                ),
              );
            },
            error: (Object e, StackTrace s) => Text('Failed to load addresses: $e'),
            loading: () => const Center(child: CircularProgressIndicator()),
          ),

          const SizedBox(height: AppSpacing.lg),
          Text('Payment', style: AppTypography.labelBold),
          const SizedBox(height: AppSpacing.xs),
          RadioGroup<PaymentMethod>(
            groupValue: _paymentMethod,
            onChanged: (PaymentMethod? value) =>
                setState(() => _paymentMethod = value ?? PaymentMethod.cod),
            // Cashfree's hosted page offers every online method (UPI, cards,
            // net banking, wallets), so one "pay online" choice covers them;
            // it is recorded as UPI, the method most buyers pick there.
            child: const Column(
              children: <Widget>[
                RadioListTile<PaymentMethod>(
                  value: PaymentMethod.upi,
                  title: Text('Pay online'),
                  subtitle: Text('UPI, cards, net banking and wallets'),
                ),
                RadioListTile<PaymentMethod>(
                  value: PaymentMethod.cod,
                  title: Text('Cash on delivery'),
                  subtitle: Text('Confirm with a code we send on WhatsApp'),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),
          wallet.when(
            data: (WalletBalance balance) => balance.balancePaise <= 0
                ? const SizedBox.shrink()
                : SwitchListTile(
                    value: _useWallet,
                    // The server clamps the request to the real balance and to
                    // what is still owed, so sending the full balance is safe.
                    onChanged: (bool value) {
                      setState(() => _useWallet = value);
                      ref.read(walletCreditProvider.notifier).state =
                          value ? balance.balancePaise : 0;
                    },
                    title: Text('Use wallet credit (${balance.balancePaise.asRupees})'),
                  ),
            error: (Object e, StackTrace s) => const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
          ),

          const SizedBox(height: AppSpacing.lg),
          cart.when(
            data: (CartView data) => Column(
              children: <Widget>[
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text('Amount payable', style: AppTypography.titleMd),
                    Text(data.totals.totalPaise.asRupees, style: AppTypography.priceDisplay),
                  ],
                ),
              ],
            ),
            error: (Object e, StackTrace s) => const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
          ),

          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],

          const SizedBox(height: AppSpacing.lg),
          ElevatedButton(
            onPressed: _addressId == null || _placing ? null : _place,
            child: Text(_placing ? 'PLACING ORDER…' : 'PLACE ORDER'),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
