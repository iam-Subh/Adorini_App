import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/domain_enums.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/pdp_api.dart';
import '../../domain/pdp_providers.dart';

class WriteReviewSheet extends ConsumerStatefulWidget {
  const WriteReviewSheet({
    required this.slug,
    required this.availableSizes,
    required this.isFreeSize,
    super.key,
  });

  final String slug;
  final List<int> availableSizes;
  final bool isFreeSize;

  @override
  ConsumerState<WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends ConsumerState<WriteReviewSheet> {
  int _rating = 5;
  FitTag? _fitTag = FitTag.trueToSize;
  int? _purchasedSize;
  final TextEditingController _bodyController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<ReviewPhoto> _photos = <ReviewPhoto>[];
  bool _submitting = false;
  String? _error;

  /// Server limits: 5 photos, 5 MB each, JPEG / PNG / WebP.
  static const int _maxPhotos = 5;
  static const int _maxPhotoBytes = 5 * 1024 * 1024;

  Future<void> _addPhotos() async {
    final int remaining = _maxPhotos - _photos.length;
    if (remaining <= 0) return;

    // Resizing and a quality setting also make the picker re-encode HEIC
    // (the iPhone default, which the server refuses) as JPEG.
    const double maxWidth = 1600;
    const int quality = 85;
    final List<XFile> picked;
    try {
      if (remaining == 1) {
        final XFile? one = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: maxWidth,
          imageQuality: quality,
        );
        picked = one == null ? <XFile>[] : <XFile>[one];
      } else {
        picked = await _picker.pickMultiImage(
          maxWidth: maxWidth,
          imageQuality: quality,
          limit: remaining,
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open your photos.');
      return;
    }

    final List<ReviewPhoto> accepted = <ReviewPhoto>[];
    int skipped = 0;
    for (final XFile file in picked.take(remaining)) {
      final String? mimeType = _mimeTypeFor(file.name);
      final Uint8List bytes = await file.readAsBytes();
      if (mimeType == null || bytes.length > _maxPhotoBytes) {
        skipped++;
        continue;
      }
      accepted.add(ReviewPhoto(bytes: bytes, filename: file.name, mimeType: mimeType));
    }

    if (!mounted) return;
    setState(() {
      _photos.addAll(accepted);
      _error = skipped == 0
          ? null
          : '$skipped photo${skipped == 1 ? ' was' : 's were'} skipped — use '
              'JPEG, PNG or WebP under 5 MB.';
    });
  }

  static String? _mimeTypeFor(String filename) {
    final String name = filename.toLowerCase();
    if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    return null;
  }

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref.read(pdpApiProvider).createReview(
            slug: widget.slug,
            rating: _rating,
            body: _bodyController.text.trim(),
            fitTag: _fitTag,
            purchasedNominalSize: widget.isFreeSize ? null : _purchasedSize,
            photos: _photos,
          );
      ref.invalidate(productDetailProvider(widget.slug));
      ref.invalidate(productReviewsProvider(widget.slug));
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _error = apiErrorMessage(e));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.containerMargin,
          right: AppSpacing.containerMargin,
          top: AppSpacing.containerMargin,
          bottom: MediaQuery.of(context).viewInsets.bottom +
              AppSpacing.containerMargin,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text('Write a review', style: AppTypography.titleMd),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('Rating', style: AppTypography.labelBold),
              Row(
                children: List<Widget>.generate(5, (int index) {
                  final int starValue = index + 1;
                  return IconButton(
                    onPressed: () => setState(() => _rating = starValue),
                    icon: Icon(
                      starValue <= _rating ? Icons.star : Icons.star_border,
                      color: AppColors.primary,
                      size: 28,
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('How did it fit?', style: AppTypography.labelBold),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                children: FitTag.values.map((FitTag tag) {
                  return ChoiceChip(
                    label: Text(tag.label),
                    selected: _fitTag == tag,
                    onSelected: (bool selected) =>
                        setState(() => _fitTag = selected ? tag : null),
                  );
                }).toList(),
              ),
              if (!widget.isFreeSize &&
                  widget.availableSizes.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text('Size purchased (optional)',
                    style: AppTypography.labelBold),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: widget.availableSizes.map((int size) {
                    return ChoiceChip(
                      label: Text('$size'),
                      selected: _purchasedSize == size,
                      onSelected: (bool selected) => setState(
                          () => _purchasedSize = selected ? size : null),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _bodyController,
                maxLines: 3,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Your review (optional)',
                  hintText: 'Share how the fabric, craft, and fit felt…',
                ),
              ),
              Text('Photos (optional)', style: AppTypography.labelBold),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 72,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    for (int i = 0; i < _photos.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.xs),
                        child: Stack(
                          children: <Widget>[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              child: Image.memory(
                                _photos[i].bytes,
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
                              child: GestureDetector(
                                onTap: _submitting
                                    ? null
                                    : () => setState(() => _photos.removeAt(i)),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  padding: const EdgeInsets.all(2),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_photos.length < _maxPhotos)
                      InkWell(
                        onTap: _submitting ? null : _addPhotos,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: AppColors.outline.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              const Icon(Icons.add_a_photo_outlined,
                                  size: 22, color: AppColors.primary),
                              const SizedBox(height: 2),
                              Text(
                                '${_photos.length}/$_maxPhotos',
                                style: AppTypography.bodyMd.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'SUBMITTING…' : 'SUBMIT REVIEW'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

