import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import 'add_product_screen.dart';
import 'admin_catalog_api.dart';
import 'edit_product_screen.dart';

enum _ActiveFilter { all, active, inactive }

class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen({super.key});

  @override
  ConsumerState<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends ConsumerState<ProductListScreen> {
  List<AdminProduct> _products = <AdminProduct>[];
  bool _loading = true;
  String? _error;
  _ActiveFilter _filter = _ActiveFilter.all;
  String _search = '';
  final Set<String> _togglingIds = <String>{};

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
      final List<AdminProduct> items = await _api.listProducts(
        includeInactive: true,
        limit: 100,
      );
      if (mounted) {
        setState(() => _products = items);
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

  Future<void> _toggleActive(AdminProduct product, bool nextValue) async {
    setState(() => _togglingIds.add(product.id));
    try {
      final AdminProduct updated = await _api.updateProduct(
        product.id,
        <String, dynamic>{'isActive': nextValue},
      );
      if (!mounted) return;
      setState(() {
        final int idx = _products.indexWhere((AdminProduct p) => p.id == product.id);
        if (idx != -1) {
          _products[idx] = updated;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyDioError(e))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _togglingIds.remove(product.id));
      }
    }
  }

  List<AdminProduct> get _filteredProducts {
    final String q = _search.trim().toLowerCase();
    return _products.where((AdminProduct p) {
      if (_filter == _ActiveFilter.active && !p.isActive) return false;
      if (_filter == _ActiveFilter.inactive && p.isActive) return false;
      if (q.isNotEmpty &&
          !p.name.toLowerCase().contains(q) &&
          !p.slug.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<AdminProduct> visible = _filteredProducts;

    return Scaffold(
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search products by name or slug',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (String v) => setState(() => _search = v),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: <Widget>[
                FilterChip(
                  label: Text('All (${_products.length})'),
                  selected: _filter == _ActiveFilter.all,
                  onSelected: (_) => setState(() => _filter = _ActiveFilter.all),
                ),
                const SizedBox(width: AppSpacing.base),
                FilterChip(
                  label: Text(
                    'Active (${_products.where((AdminProduct p) => p.isActive).length})',
                  ),
                  selected: _filter == _ActiveFilter.active,
                  onSelected: (_) => setState(() => _filter = _ActiveFilter.active),
                ),
                const SizedBox(width: AppSpacing.base),
                FilterChip(
                  label: Text(
                    'Inactive (${_products.where((AdminProduct p) => !p.isActive).length})',
                  ),
                  selected: _filter == _ActiveFilter.inactive,
                  onSelected: (_) => setState(() => _filter = _ActiveFilter.inactive),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: AppSpacing.sm),
                              ElevatedButton(
                                onPressed: _load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: visible.isEmpty
                            ? ListView(
                                children: const <Widget>[
                                  SizedBox(height: 80),
                                  Center(child: Text('No products match the current filter.')),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  AppSpacing.xs,
                                  AppSpacing.md,
                                  88,
                                ),
                                itemCount: visible.length,
                                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.base),
                                itemBuilder: (BuildContext context, int index) {
                                  final AdminProduct product = visible[index];
                                  final bool busy = _togglingIds.contains(product.id);
                                  return Card(
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.md,
                                        vertical: AppSpacing.base,
                                      ),
                                      title: Text(
                                        product.name,
                                        style: AppTypography.bodyMdBold,
                                      ),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          <String>[
                                            formatRupees(product.pricePaise),
                                            '${product.variantCount} variant${product.variantCount == 1 ? '' : 's'}',
                                            product.fabricType,
                                            if (product.isFreeSize) 'Free size',
                                            if (!product.isActive) 'HIDDEN',
                                          ].join(' • '),
                                          style: AppTypography.bodyMd.copyWith(
                                            fontSize: 13,
                                            color: product.isActive
                                                ? AppColors.onSurfaceVariant
                                                : AppColors.error,
                                          ),
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Switch(
                                            value: product.isActive,
                                            onChanged: busy
                                                ? null
                                                : (bool value) => _toggleActive(product, value),
                                          ),
                                          const Icon(Icons.chevron_right),
                                        ],
                                      ),
                                      onTap: () async {
                                        final bool? changed = await Navigator.of(context).push<bool>(
                                          MaterialPageRoute<bool>(
                                            builder: (_) => EditProductScreen(product: product),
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
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const AddProductScreen()),
          );
          await _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
      ),
    );
  }
}
