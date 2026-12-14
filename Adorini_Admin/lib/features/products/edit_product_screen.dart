import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import 'admin_catalog_api.dart';

const List<String> _fabricTypes = <String>['STRETCH', 'RIGID'];
const List<String> _printTechniques = <String>[
  'KALANKARI',
  'AJRAK',
  'BATIK',
  'APLIK',
  'BANDHANI',
  'IKAT',
  'PATCHWORK',
  'FANCY',
];
const List<int> _stockedSizes = <int>[32, 34, 36, 40, 42, 44, 46];

class EditProductScreen extends ConsumerStatefulWidget {
  const EditProductScreen({required this.product, super.key});

  final AdminProduct product;

  @override
  ConsumerState<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends ConsumerState<EditProductScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _slugController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _compareAtController;

  late String _categoryId;
  String? _brandId;
  late String _fabricType;
  String? _printTechnique;
  late bool _isFreeSize;
  int? _pieces;
  late bool _isActive;

  List<AdminCategory> _categories = <AdminCategory>[];
  List<AdminBrand> _brands = <AdminBrand>[];
  List<AdminVariant> _variants = <AdminVariant>[];
  bool _loading = true;
  bool _savingProduct = false;
  bool _uploadingImages = false;
  String? _loadError;
  bool _didMutate = false;

  AdminCatalogApi get _api => AdminCatalogApi(ref.read(dioProvider));

  @override
  void initState() {
    super.initState();
    final AdminProduct p = widget.product;
    _nameController = TextEditingController(text: p.name);
    _slugController = TextEditingController(text: p.slug);
    _descriptionController = TextEditingController(text: p.description ?? '');
    _priceController = TextEditingController(
      text: (p.pricePaise / 100).toStringAsFixed(p.pricePaise % 100 == 0 ? 0 : 2),
    );
    _compareAtController = TextEditingController(
      text: p.compareAtPricePaise == null
          ? ''
          : (p.compareAtPricePaise! / 100)
              .toStringAsFixed(p.compareAtPricePaise! % 100 == 0 ? 0 : 2),
    );
    _categoryId = p.categoryId;
    _brandId = p.brandId;
    _fabricType = p.fabricType;
    _printTechnique = p.printTechnique;
    _isFreeSize = p.isFreeSize;
    _pieces = p.pieces;
    _isActive = p.isActive;
    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _slugController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _compareAtController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final (List<AdminCategory> cats, List<AdminBrand> brands, List<AdminVariant> variants) =
          await (
        _api.listCategories(),
        _api.listBrands(),
        _api.listVariants(widget.product.id),
      ).wait;
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _brands = brands;
        _variants = variants;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = friendlyDioError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _saveProduct() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final double? parsedPrice = double.tryParse(_priceController.text.trim());
    if (parsedPrice == null || parsedPrice <= 0) {
      _showSnack('Price must be a valid positive number.');
      return;
    }

    int? compareAtPaise;
    final String compareRaw = _compareAtController.text.trim();
    if (compareRaw.isNotEmpty) {
      final double? parsedCompare = double.tryParse(compareRaw);
      if (parsedCompare == null || parsedCompare <= 0) {
        _showSnack('Compare-at price must be a valid positive number.');
        return;
      }
      compareAtPaise = (parsedCompare * 100).round();
    }

    setState(() => _savingProduct = true);
    try {
      await _api.updateProduct(
        widget.product.id,
        <String, dynamic>{
          'name': _nameController.text.trim(),
          'slug': _slugController.text.trim(),
          'description': _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          'categoryId': _categoryId,
          'brandId': _brandId,
          'pricePaise': (parsedPrice * 100).round(),
          'compareAtPricePaise': compareAtPaise,
          'fabricType': _fabricType,
          'printTechnique': _printTechnique,
          'isFreeSize': _isFreeSize,
          'pieces': _pieces,
          'isActive': _isActive,
        },
      );
      _didMutate = true;
      _showSnack('Product changes saved.');
    } catch (e) {
      _showSnack(friendlyDioError(e));
    } finally {
      if (mounted) {
        setState(() => _savingProduct = false);
      }
    }
  }

  Future<void> _updateVariantStock(AdminVariant variant, int newStock) async {
    if (newStock < 0) return;
    try {
      final AdminVariant updated = await _api.updateVariant(
        variant.id,
        <String, dynamic>{'stockQuantity': newStock},
      );
      _didMutate = true;
      if (!mounted) return;
      setState(() {
        final int idx = _variants.indexWhere((AdminVariant v) => v.id == variant.id);
        if (idx != -1) _variants[idx] = updated;
      });
    } catch (e) {
      _showSnack(friendlyDioError(e));
    }
  }

  Future<void> _toggleVariantActive(AdminVariant variant, bool isActive) async {
    try {
      final AdminVariant updated = await _api.updateVariant(
        variant.id,
        <String, dynamic>{'isActive': isActive},
      );
      _didMutate = true;
      if (!mounted) return;
      setState(() {
        final int idx = _variants.indexWhere((AdminVariant v) => v.id == variant.id);
        if (idx != -1) _variants[idx] = updated;
      });
    } catch (e) {
      _showSnack(friendlyDioError(e));
    }
  }

  Future<void> _editVariantDialog(AdminVariant variant) async {
    final TextEditingController skuCtrl = TextEditingController(text: variant.sku);
    final TextEditingController colourCtrl = TextEditingController(text: variant.colour);
    final TextEditingController stockCtrl =
        TextEditingController(text: variant.stockQuantity.toString());
    final TextEditingController priceCtrl = TextEditingController(
      text: variant.pricePaise == null
          ? ''
          : (variant.pricePaise! / 100).toStringAsFixed(variant.pricePaise! % 100 == 0 ? 0 : 2),
    );
    int nominalSize = variant.nominalSize;

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setLocal) {
            return AlertDialog(
              title: Text('Edit ${variant.sku}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: skuCtrl,
                      decoration: const InputDecoration(labelText: 'SKU'),
                    ),
                    const SizedBox(height: AppSpacing.base),
                    TextField(
                      controller: colourCtrl,
                      decoration: const InputDecoration(labelText: 'Colour'),
                    ),
                    const SizedBox(height: AppSpacing.base),
                    if (!_isFreeSize) ...<Widget>[
                      DropdownButtonFormField<int>(
                        initialValue: _stockedSizes.contains(nominalSize) ? nominalSize : 42,
                        decoration: const InputDecoration(labelText: 'Size'),
                        items: _stockedSizes
                            .map((int s) => DropdownMenuItem<int>(value: s, child: Text('$s')))
                            .toList(),
                        onChanged: (int? v) {
                          if (v != null) setLocal(() => nominalSize = v);
                        },
                      ),
                      const SizedBox(height: AppSpacing.base),
                    ],
                    TextField(
                      controller: stockCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Stock quantity'),
                    ),
                    const SizedBox(height: AppSpacing.base),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Price override (₹, optional)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final int? stock = int.tryParse(stockCtrl.text.trim());
                    if (stock == null || stock < 0) return;
                    final String priceRaw = priceCtrl.text.trim();
                    int? pricePaise;
                    if (priceRaw.isNotEmpty) {
                      final double? p = double.tryParse(priceRaw);
                      if (p == null || p <= 0) return;
                      pricePaise = (p * 100).round();
                    }
                    try {
                      final AdminVariant updated = await _api.updateVariant(
                        variant.id,
                        <String, dynamic>{
                          'sku': skuCtrl.text.trim(),
                          'colour': colourCtrl.text.trim(),
                          if (!_isFreeSize) 'nominalSize': nominalSize,
                          'stockQuantity': stock,
                          'pricePaise': pricePaise,
                        },
                      );
                      _didMutate = true;
                      if (mounted) {
                        setState(() {
                          final int idx =
                              _variants.indexWhere((AdminVariant v) => v.id == variant.id);
                          if (idx != -1) _variants[idx] = updated;
                        });
                      }
                      if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
                    } catch (e) {
                      _showSnack(friendlyDioError(e));
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    skuCtrl.dispose();
    colourCtrl.dispose();
    stockCtrl.dispose();
    priceCtrl.dispose();
    if (saved == true) {
      _showSnack('Variant updated.');
    }
  }

  Future<void> _addVariantDialog() async {
    final TextEditingController skuCtrl = TextEditingController();
    final TextEditingController colourCtrl = TextEditingController();
    final TextEditingController stockCtrl = TextEditingController(text: '10');
    int nominalSize = 42;

    final bool? created = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setLocal) {
            return AlertDialog(
              title: const Text('Add variant'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: skuCtrl,
                      decoration: const InputDecoration(labelText: 'SKU'),
                    ),
                    const SizedBox(height: AppSpacing.base),
                    TextField(
                      controller: colourCtrl,
                      decoration: const InputDecoration(labelText: 'Colour'),
                    ),
                    const SizedBox(height: AppSpacing.base),
                    if (!_isFreeSize) ...<Widget>[
                      DropdownButtonFormField<int>(
                        initialValue: nominalSize,
                        decoration: const InputDecoration(labelText: 'Size'),
                        items: _stockedSizes
                            .map((int s) => DropdownMenuItem<int>(value: s, child: Text('$s')))
                            .toList(),
                        onChanged: (int? v) {
                          if (v != null) setLocal(() => nominalSize = v);
                        },
                      ),
                      const SizedBox(height: AppSpacing.base),
                    ],
                    TextField(
                      controller: stockCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Stock quantity'),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final int? stock = int.tryParse(stockCtrl.text.trim());
                    if (skuCtrl.text.trim().isEmpty ||
                        colourCtrl.text.trim().isEmpty ||
                        stock == null ||
                        stock < 0) {
                      return;
                    }
                    try {
                      final AdminVariant added = await _api.createVariant(
                        widget.product.id,
                        VariantInput(
                          sku: skuCtrl.text.trim(),
                          nominalSize: _isFreeSize ? 40 : nominalSize,
                          colour: colourCtrl.text.trim(),
                          stockQuantity: stock,
                        ),
                      );
                      _didMutate = true;
                      if (mounted) {
                        setState(() => _variants = <AdminVariant>[..._variants, added]);
                      }
                      if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
                    } catch (e) {
                      _showSnack(friendlyDioError(e));
                    }
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    skuCtrl.dispose();
    colourCtrl.dispose();
    stockCtrl.dispose();
    if (created == true) {
      _showSnack('Variant added.');
    }
  }

  Future<void> _uploadMoreImages() async {
    final List<PlatformFile> result = await FilePicker.pickFiles(type: FileType.image);
    if (result.isEmpty) return;

    final List<PickedImage> picked = <PickedImage>[];
    for (final PlatformFile file in result.take(5)) {
      final Uint8List bytes = await file.readAsBytes();
      final String lower = file.name.toLowerCase();
      final String mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      picked.add(PickedImage(bytes: bytes, filename: file.name, mimeType: mime));
    }

    setState(() => _uploadingImages = true);
    try {
      await _api.uploadProductMedia(widget.product.id, picked);
      _didMutate = true;
      _showSnack('Uploaded ${picked.length} image(s).');
    } catch (e) {
      _showSnack(friendlyDioError(e));
    } finally {
      if (mounted) setState(() => _uploadingImages = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          Navigator.of(context).pop(_didMutate);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit product'),
          actions: <Widget>[
            TextButton.icon(
              onPressed: _uploadingImages ? null : _uploadMoreImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(_uploadingImages ? 'Uploading...' : 'Add photos'),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(_loadError!),
                        const SizedBox(height: AppSpacing.sm),
                        ElevatedButton(onPressed: _loadData, child: const Text('Retry')),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Active in storefront'),
                            subtitle: Text(
                              _isActive
                                  ? 'Visible to shoppers in catalog and search'
                                  : 'Hidden from shoppers',
                            ),
                            value: _isActive,
                            onChanged: (bool v) => setState(() => _isActive = v),
                          ),
                          const SizedBox(height: AppSpacing.base),
                          TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(labelText: 'Product name'),
                            validator: (String? v) =>
                                v == null || v.trim().isEmpty ? 'Required' : null,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _slugController,
                            decoration: const InputDecoration(labelText: 'Slug'),
                            validator: (String? v) =>
                                v == null || v.trim().isEmpty ? 'Required' : null,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _descriptionController,
                            maxLines: 3,
                            decoration: const InputDecoration(labelText: 'Description'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: TextFormField(
                                  controller: _priceController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'Price (₹)'),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: TextFormField(
                                  controller: _compareAtController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Compare at (₹)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            initialValue: _categoryId,
                            decoration: const InputDecoration(labelText: 'Category'),
                            items: _categories
                                .map(
                                  (AdminCategory c) => DropdownMenuItem<String>(
                                    value: c.id,
                                    child: Text(c.isActive ? c.name : '${c.name} (inactive)'),
                                  ),
                                )
                                .toList(),
                            onChanged: (String? v) {
                              if (v != null) setState(() => _categoryId = v);
                            },
                          ),
                          if (_brands.isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.sm),
                            DropdownButtonFormField<String?>(
                              initialValue: _brandId,
                              decoration: const InputDecoration(labelText: 'Brand (optional)'),
                              items: <DropdownMenuItem<String?>>[
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('No brand'),
                                ),
                                ..._brands.map(
                                  (AdminBrand b) => DropdownMenuItem<String?>(
                                    value: b.id,
                                    child: Text(b.name),
                                  ),
                                ),
                              ],
                              onChanged: (String? v) => setState(() => _brandId = v),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String>(
                            initialValue: _fabricType,
                            decoration: const InputDecoration(labelText: 'Fabric type'),
                            items: _fabricTypes
                                .map(
                                  (String f) => DropdownMenuItem<String>(value: f, child: Text(f)),
                                )
                                .toList(),
                            onChanged: (String? v) {
                              if (v != null) setState(() => _fabricType = v);
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<String?>(
                            initialValue: _printTechnique,
                            decoration: const InputDecoration(labelText: 'Print technique'),
                            items: <DropdownMenuItem<String?>>[
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('None'),
                              ),
                              ..._printTechniques.map(
                                (String p) => DropdownMenuItem<String?>(value: p, child: Text(p)),
                              ),
                            ],
                            onChanged: (String? v) => setState(() => _printTechnique = v),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DropdownButtonFormField<int?>(
                            initialValue: _pieces,
                            decoration: const InputDecoration(labelText: 'Pieces in set'),
                            items: const <DropdownMenuItem<int?>>[
                              DropdownMenuItem<int?>(value: null, child: Text('Not applicable')),
                              DropdownMenuItem<int?>(value: 1, child: Text('1 piece')),
                              DropdownMenuItem<int?>(value: 2, child: Text('2 pieces')),
                              DropdownMenuItem<int?>(value: 3, child: Text('3 pieces')),
                            ],
                            onChanged: (int? v) => setState(() => _pieces = v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Free size product'),
                            value: _isFreeSize,
                            onChanged: (bool v) => setState(() => _isFreeSize = v),
                          ),
                          const SizedBox(height: AppSpacing.base),
                          ElevatedButton(
                            onPressed: _savingProduct ? null : _saveProduct,
                            child: Text(_savingProduct ? 'Saving...' : 'Save product details'),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                'Variants (${_variants.length})',
                                style: AppTypography.titleMd,
                              ),
                              TextButton.icon(
                                onPressed: _addVariantDialog,
                                icon: const Icon(Icons.add),
                                label: const Text('Add variant'),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.base),
                          if (_variants.isEmpty)
                            const Text('No variants yet.')
                          else
                            ..._variants.map(
                              (AdminVariant v) => Card(
                                margin: const EdgeInsets.only(bottom: AppSpacing.base),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              '${v.sku} • ${v.colour}${_isFreeSize ? ' (Free size)' : ' • Size ${v.nominalSize}'}',
                                              style: AppTypography.bodyMdBold,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Edit variant',
                                            icon: const Icon(Icons.edit_outlined, size: 20),
                                            onPressed: () => _editVariantDialog(v),
                                          ),
                                          Switch(
                                            value: v.isActive,
                                            onChanged: (bool next) =>
                                                _toggleVariantActive(v, next),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: <Widget>[
                                          Text(
                                            v.pricePaise == null
                                                ? 'Uses product price'
                                                : 'Override: ${formatRupees(v.pricePaise!)}',
                                            style: AppTypography.bodyMd.copyWith(
                                              fontSize: 13,
                                              color: AppColors.onSurfaceVariant,
                                            ),
                                          ),
                                          Row(
                                            children: <Widget>[
                                              IconButton(
                                                onPressed: v.stockQuantity <= 0
                                                    ? null
                                                    : () =>
                                                        _updateVariantStock(v, v.stockQuantity - 1),
                                                icon: const Icon(Icons.remove_circle_outline),
                                              ),
                                              Text(
                                                'Stock: ${v.stockQuantity}',
                                                style: AppTypography.bodyMdBold,
                                              ),
                                              IconButton(
                                                onPressed: () =>
                                                    _updateVariantStock(v, v.stockQuantity + 1),
                                                icon: const Icon(Icons.add_circle_outline),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}
