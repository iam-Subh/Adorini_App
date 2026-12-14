import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../products/admin_catalog_api.dart';

const List<String> _enquiryStatuses = <String>['OPEN', 'RESPONDED', 'CLOSED'];

class SizeEnquiriesScreen extends ConsumerStatefulWidget {
  const SizeEnquiriesScreen({super.key});

  @override
  ConsumerState<SizeEnquiriesScreen> createState() => _SizeEnquiriesScreenState();
}

class _SizeEnquiriesScreenState extends ConsumerState<SizeEnquiriesScreen> {
  List<AdminEnquiry> _enquiries = <AdminEnquiry>[];
  String? _statusFilter;
  bool _loading = true;
  String? _error;

  AdminCatalogApi get _api => AdminCatalogApi(ref.read(dioProvider));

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
      final List<AdminEnquiry> rows = await _api.listEnquiries(status: _statusFilter);
      if (mounted) {
        setState(() => _enquiries = rows);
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

  Future<void> _openRespondSheet(AdminEnquiry enquiry) async {
    String selectedStatus = enquiry.status == 'OPEN' ? 'RESPONDED' : enquiry.status;
    final TextEditingController responseCtrl =
        TextEditingController(text: enquiry.adminResponse ?? '');
    bool saving = false;

    final AdminEnquiry? updated = await showModalBottomSheet<AdminEnquiry>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setLocal) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  top: AppSpacing.md,
                  bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(enquiry.productName, style: AppTypography.titleMd),
                    const SizedBox(height: 4),
                    Text(
                      'Requested size: ${enquiry.requestedSize} • Phone: ${enquiry.contactPhone}',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                    if (enquiry.message != null && enquiry.message!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.base),
                      Text('Customer note: ${enquiry.message!}', style: AppTypography.bodyMd),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: _enquiryStatuses
                          .map((String s) => DropdownMenuItem<String>(value: s, child: Text(s)))
                          .toList(),
                      onChanged: (String? v) {
                        if (v != null) setLocal(() => selectedStatus = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: responseCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Staff note / response',
                        hintText: 'e.g. Called buyer; confirmed custom size 48 stitching.',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              setLocal(() => saving = true);
                              try {
                                final AdminEnquiry res = await _api.respondToEnquiry(
                                  enquiryId: enquiry.id,
                                  status: selectedStatus,
                                  adminResponse: responseCtrl.text.trim(),
                                );
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop(res);
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    SnackBar(content: Text(friendlyDioError(e))),
                                  );
                                }
                                setLocal(() => saving = false);
                              }
                            },
                      child: Text(saving ? 'Saving...' : 'Save response'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    responseCtrl.dispose();
    if (updated != null && mounted) {
      await _load();
    }
  }

  Color _statusColor(String status) {
    return switch (status) {
      'OPEN' => AppColors.error,
      'RESPONDED' => AppColors.primary,
      _ => AppColors.onSurfaceVariant,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 4),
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
              for (final String status in _enquiryStatuses) ...<Widget>[
                const SizedBox(width: AppSpacing.base),
                FilterChip(
                  label: Text(status),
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
        Expanded(
          child: _loading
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
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _enquiries.isEmpty
                          ? ListView(
                              children: const <Widget>[
                                SizedBox(height: 80),
                                Center(child: Text('No size enquiries.')),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              itemCount: _enquiries.length,
                              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.base),
                              itemBuilder: (BuildContext context, int index) {
                                final AdminEnquiry item = _enquiries[index];
                                return Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.all(AppSpacing.sm),
                                    title: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            item.productName,
                                            style: AppTypography.bodyMdBold,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _statusColor(item.status).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(AppRadius.full),
                                          ),
                                          child: Text(
                                            item.status,
                                            style: AppTypography.labelBold.copyWith(
                                              fontSize: 11,
                                              color: _statusColor(item.status),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Size ${item.requestedSize} • ${item.contactPhone}',
                                          ),
                                          if (item.message != null &&
                                              item.message!.isNotEmpty) ...<Widget>[
                                            const SizedBox(height: 4),
                                            Text(item.message!),
                                          ],
                                          if (item.adminResponse != null &&
                                              item.adminResponse!.isNotEmpty) ...<Widget>[
                                            const SizedBox(height: 4),
                                            Text(
                                              'Reply: ${item.adminResponse!}',
                                              style: TextStyle(color: AppColors.primary),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    onTap: () => _openRespondSheet(item),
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
