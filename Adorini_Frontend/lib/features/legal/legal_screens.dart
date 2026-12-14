import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import 'legal_content.dart';

/// Profile → Legal & Policies: the list of policy documents.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceContainerLow,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceContainerLow,
        title: const Text('Legal & Policies'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.sm),
        children: <Widget>[
          if (legalContentIsDraft) ...<Widget>[
            const _DraftBanner(),
            const SizedBox(height: AppSpacing.sm),
          ],
          Card(
            color: AppColors.surfaceContainerLowest,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (final LegalDocument doc in legalDocuments) ...<Widget>[
                  if (doc != legalDocuments.first)
                    const Divider(
                      height: 0.5,
                      thickness: 0.5,
                      indent: AppSpacing.md,
                      endIndent: AppSpacing.md,
                      color: AppColors.divider,
                    ),
                  ListTile(
                    title: Text(doc.title, style: AppTypography.bodyMdBold),
                    subtitle: Text(
                      doc.summary,
                      style: AppTypography.bodyMd.copyWith(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: AppColors.onSurfaceVariant,
                    ),
                    onTap: () => context.push('/profile/legal/${doc.id}'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One policy document, rendered from [legalDocuments].
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({required this.documentId, super.key});

  final String documentId;

  @override
  Widget build(BuildContext context) {
    final LegalDocument? doc = legalDocuments
        .where((LegalDocument d) => d.id == documentId)
        .firstOrNull;

    if (doc == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This page could not be found.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.containerMargin),
          children: <Widget>[
            if (legalContentIsDraft) ...<Widget>[
              const _DraftBanner(),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              'Last updated: ${doc.lastUpdated}',
              style: AppTypography.bodyMd.copyWith(
                fontSize: 13,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            for (final LegalSection section in doc.sections) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(section.heading, style: AppTypography.bodyLgBold),
              const SizedBox(height: AppSpacing.xs),
              Text(section.body, style: AppTypography.bodyMd.copyWith(height: 1.5)),
            ],
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _DraftBanner extends StatelessWidget {
  const _DraftBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.errorContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text(
        'Draft — these policies are awaiting final review.',
        style: AppTypography.bodyMd.copyWith(color: AppColors.error, fontSize: 13),
      ),
    );
  }
}
