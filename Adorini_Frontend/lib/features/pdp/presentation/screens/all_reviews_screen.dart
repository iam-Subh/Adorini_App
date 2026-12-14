import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/domain_enums.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/pdp_api.dart';
import '../../domain/pdp_providers.dart';
import '../widgets/review_card.dart';

/// Every review of a product, newest first, loaded a page at a time, with a
/// fit filter ("what did people who found it tight say?").
class AllReviewsScreen extends ConsumerStatefulWidget {
  const AllReviewsScreen({required this.slug, required this.productName, super.key});

  final String slug;
  final String productName;

  @override
  ConsumerState<AllReviewsScreen> createState() => _AllReviewsScreenState();
}

class _AllReviewsScreenState extends ConsumerState<AllReviewsScreen> {
  static const int _pageSize = 20;

  final ScrollController _scroll = ScrollController();
  final List<ReviewItem> _items = <ReviewItem>[];
  FitTag? _fitTag;
  String? _cursor;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  /// Bumped on every filter change so a page still in flight for the old
  /// filter is dropped instead of appended.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        _loadMore();
      }
    });
    _loadMore();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final int generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final ReviewPage page = await ref.read(pdpApiProvider).listReviews(
            widget.slug,
            fitTag: _fitTag,
            cursor: _cursor,
            limit: _pageSize,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _loading = false;
      });
    }
  }

  void _setFilter(FitTag? tag) {
    if (tag == _fitTag) return;
    setState(() {
      _generation++;
      _fitTag = tag;
      _items.clear();
      _cursor = null;
      _hasMore = true;
      _loading = false;
    });
    _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Reviews · ${widget.productName}')),
      body: Column(
        children: <Widget>[
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.containerMargin,
                vertical: AppSpacing.xs,
              ),
              children: <Widget>[
                ChoiceChip(
                  label: const Text('All'),
                  selected: _fitTag == null,
                  onSelected: (_) => _setFilter(null),
                ),
                for (final FitTag tag in FitTag.values) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  ChoiceChip(
                    label: Text(tag.label),
                    selected: _fitTag == tag,
                    onSelected: (bool selected) => _setFilter(selected ? tag : null),
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty && _error != null) {
      return _Message(text: _error!, onRetry: _loadMore);
    }
    if (_items.isEmpty) {
      return _Message(
        text: _fitTag == null
            ? 'No reviews yet.'
            : 'No reviews say "${_fitTag!.label.toLowerCase()}".',
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(AppSpacing.containerMargin),
      itemCount: _items.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index < _items.length) return ReviewCard(item: _items[index]);
        if (_loading) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (_error != null) {
          return TextButton(onPressed: _loadMore, child: const Text('RETRY'));
        }
        return const SizedBox(height: AppSpacing.xl);
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              text,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('RETRY')),
          ],
        ),
      ),
    );
  }
}
