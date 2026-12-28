import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/api_client.dart';

/// Sayfa sayfa yüklenen, yazdıkça aranabilen listelerin ortak davranışı.
///
/// [T] listedeki kayıt, [P] API'nin döndürdüğü sayfadır.
abstract class PagedSearch<T, P extends Object> extends ChangeNotifier {
  @protected
  static const pageSize = 30;

  static const _typingDelay = Duration(milliseconds: 300);

  final List<T> _items = [];
  P? _lastPage;
  int _page = 0;

  bool _isLoading = false;
  String? _error;

  Timer? _typing;
  bool _isDisposed = false;

  /// Her yüklemede artar; geç gelen eski yanıtlar yok sayılır.
  int _loadId = 0;

  int _searchCount = 0;

  // ---------------------------------------------------------------
  // Alt sınıfların tanımladıkları

  @protected
  Future<P> fetch(int page);

  @protected
  List<T> itemsOf(P page);

  /// Tüm sayfalardaki toplam kayıt sayısı.
  @protected
  int totalOf(P page);

  /// Kaydı diğerlerinden ayıran değer.
  @protected
  Object keyOf(T item);

  // ---------------------------------------------------------------

  List<T> get items => List.unmodifiable(_items);

  @protected
  P? get lastPage => _lastPage;

  bool get isLoading => _isLoading;

  String? get error => _error;

  /// En az bir yanıt geldi mi? (Boş sonuç ile ilk yüklemeyi ayırır.)
  bool get isReady => _lastPage != null;

  /// Her yeni aramada artar; liste bu değer değişince başa döner.
  int get searchCount => _searchCount;

  bool get hasMore => switch (_lastPage) {
    final page? => _page * pageSize < totalOf(page),
    null => false,
  };

  /// Ölçütlere göre baştan arar. Eski sonuçlar yanıt gelene kadar kalır.
  Future<void> search() {
    _typing?.cancel();
    _searchCount++;
    return _load(1, 1);
  }

  /// Yazarken her harfte istek gönderilmez.
  @protected
  void searchAfterTyping() {
    notifyListeners();
    _typing?.cancel();
    _typing = Timer(_typingDelay, search);
  }

  Future<void> loadMore() async {
    if (_isLoading || !hasMore) return;
    await _load(_page + 1, _page + 1);
  }

  /// Yüklenmiş tüm sayfaları yeniden okur; listedeki konum kaybolmaz.
  Future<void> reload() {
    _typing?.cancel();
    return _load(1, _page < 1 ? 1 : _page);
  }

  /// [first]–[last] sayfalarını yükler; ilk sayfa listeyi baştan kurar.
  Future<void> _load(int first, int last) async {
    final id = ++_loadId;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final pages = await Future.wait([
        for (var page = first; page <= last; page++) fetch(page),
      ]);
      if (id != _loadId || _isDisposed) return;

      if (first == 1) _items.clear();

      // Sayfalar arasında kayıtların sırası kayabilir;
      // aynı kayıt iki kez gösterilmez.
      final seen = {for (final item in _items) keyOf(item)};
      for (final page in pages) {
        _items.addAll(itemsOf(page).where((item) => seen.add(keyOf(item))));
      }

      _lastPage = pages.last;
      _page = last;
    } on ApiException catch (error) {
      if (id != _loadId || _isDisposed) return;
      _error = error.message;
    }

    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _typing?.cancel();
    super.dispose();
  }
}
