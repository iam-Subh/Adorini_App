import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../widgets/saved_addresses_sheet.dart';

/// Profile → Settings.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceContainerLow,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceContainerLow,
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.sm),
        children: <Widget>[
          const _SectionLabel('Account'),
          _Card(
            children: <Widget>[
              _Row(
                icon: Icons.manage_accounts_outlined,
                label: 'Edit profile',
                onTap: () => context.push('/profile/edit'),
              ),
              _Row(
                icon: Icons.location_on_outlined,
                label: 'Saved addresses',
                onTap: () => SavedAddressesSheet.show(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const _SectionLabel('About'),
          _Card(
            children: <Widget>[
              _Row(
                icon: Icons.policy_outlined,
                label: 'Legal & Policies',
                onTap: () => context.push('/profile/legal'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _Card(
            children: <Widget>[
              _Row(
                icon: Icons.delete_forever_outlined,
                label: 'Delete account',
                color: AppColors.error,
                onTap: () => context.push('/profile/settings/delete-account'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Text(
        text.toUpperCase(),
        style: AppTypography.labelBold.copyWith(
          fontSize: 12,
          color: AppColors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List<Widget>.generate(children.length * 2 - 1, (int index) {
          if (index.isEven) return children[index ~/ 2];
          return const Divider(
            height: 0.5,
            thickness: 0.5,
            indent: AppSpacing.md,
            endIndent: AppSpacing.md,
            color: AppColors.divider,
          );
        }),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: 48,
      dense: true,
      visualDensity: VisualDensity.compact,
      minLeadingWidth: 22,
      horizontalTitleGap: AppSpacing.sm,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      leading: Icon(icon, size: 20, color: color ?? AppColors.onSurfaceVariant),
      title: Text(
        label,
        style: AppTypography.bodyMd.copyWith(color: color),
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: 20,
        color: color ?? AppColors.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
