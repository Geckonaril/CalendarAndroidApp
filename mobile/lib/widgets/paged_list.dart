import 'package:flutter/material.dart';

import '../state/paged_search.dart';
import 'common.dart';

/// [PagedSearch] sonuçlarını gösterir: kaydırdıkça sonraki sayfayı
/// yükler; hata ve boş sonuç durumlarını yönetir.
class PagedList<T> extends StatefulWidget {
  final PagedSearch<T, Object> search;
  final Widget Function(BuildContext context, List<T> items, int index)
  itemBuilder;

  /// Sonuç yokken gösterilir.
  final WidgetBuilder emptyBuilder;

  const PagedList({
    super.key,
    required this.search,
    required this.itemBuilder,
    required this.emptyBuilder,
  });

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  /// Listenin sonuna bu kadar kalınca sonraki sayfa istenir.
  static const _loadThreshold = 600.0;

  final _scroll = ScrollController();
  late int _seenSearch = widget.search.searchCount;

  @override
  void initState() {
    super.initState();
    widget.search.addListener(_onSearchChanged);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < _loadThreshold) {
        widget.search.loadMore();
      }
    });
  }

  @override
  void dispose() {
    widget.search.removeListener(_onSearchChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (widget.search.searchCount == _seenSearch) return;
    _seenSearch = widget.search.searchCount;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final search = widget.search;

    return ListenableBuilder(
      listenable: search,
      builder: (context, _) => Column(
        children: [
          SizedBox(
            height: 2,
            child: search.isLoading ? const LinearProgressIndicator() : null,
          ),
          Expanded(child: _buildContent(context)),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final search = widget.search;
    final items = search.items;

    if (items.isEmpty) {
      final Widget? message;

      if (search.error case final error?) {
        message = LoadError(message: error, onRetry: search.search);
      } else {
        message = search.isReady && !search.isLoading
            ? widget.emptyBuilder(context)
            : null;
      }

      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          child: message,
        ),
      );
    }

    return ListView.builder(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      itemCount: items.length + (search.hasMore ? 1 : 0),
      itemBuilder: (context, index) => index == items.length
          ? _buildMoreRow()
          : widget.itemBuilder(context, items, index),
    );
  }

  /// Sonraki sayfa yüklenirken gösterge, yüklenemezse yeniden deneme.
  Widget _buildMoreRow() => Padding(
    padding: const EdgeInsets.all(12),
    child: Center(
      child: widget.search.error == null
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            )
          : TextButton(
              onPressed: widget.search.loadMore,
              child: const Text('Devamını yükle'),
            ),
    ),
  );
}
