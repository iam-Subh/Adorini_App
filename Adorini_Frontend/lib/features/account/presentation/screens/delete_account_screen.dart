import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../auth/domain/auth_controller.dart';
import '../../domain/account_providers.dart';

/// Profile → Settings → Delete account.
///
/// Required by the App Store (guideline 5.1.1(v)) and Google Play: an
/// account created in the app must be deletable from inside it.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  static const String _confirmWord = 'DELETE';

  final TextEditingController _confirmController = TextEditingController();
  bool _deleting = false;
  String? _error;

  bool get _confirmed => _confirmController.text.trim().toUpperCase() == _confirmWord;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _error = null;
    });

    // Captured now: once signed out, the router replaces this screen.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    try {
      await ref.read(accountApiProvider).deleteAccount();
      await ref.read(authControllerProvider.notifier).completeAccountDeletion();
      messenger.showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.containerMargin),
        children: <Widget>[
          const Icon(Icons.warning_amber_rounded, size: 48, color: AppColors.error),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'This permanently deletes your Adorini account',
            style: AppTypography.titleMd,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          const _Point(
            icon: Icons.person_off_outlined,
            text: 'Your name, phone number, email, profile photo and Google '
                'sign-in link are erased.',
          ),
          const _Point(
            icon: Icons.location_off_outlined,
            text: 'Saved addresses, your cart, wishlist and reviews are removed.',
          ),
          const _Point(
            icon: Icons.account_balance_wallet_outlined,
            text: 'Any wallet balance and referral credit is lost.',
          ),
          const _Point(
            icon: Icons.receipt_long_outlined,
            text: 'Order records are kept only as required for tax purposes, '
                'without your personal details.',
          ),
          const _Point(
            icon: Icons.logout,
            text: 'You are signed out on every device. You can sign up again '
                'later with the same number, as a new account.',
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Orders or returns still in progress must be completed or '
            'cancelled first.',
            style: AppTypography.bodyMd.copyWith(
              fontSize: 13,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _confirmController,
            enabled: !_deleting,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Type $_confirmWord to confirm',
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.errorContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                _error!,
                style: AppTypography.bodyMd.copyWith(color: AppColors.error, fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: _confirmed && !_deleting ? _delete : null,
            child: Text(_deleting ? 'DELETING…' : 'DELETE MY ACCOUNT'),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: _deleting ? null : () => Navigator.of(context).maybePop(),
            child: const Text('KEEP MY ACCOUNT'),
          ),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: AppColors.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: AppTypography.bodyMd)),
        ],
      ),
    );
  }
}
