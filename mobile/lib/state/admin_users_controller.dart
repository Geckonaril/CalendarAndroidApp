import '../models/admin_models.dart';
import '../services/admin_service.dart';
import 'paged_search.dart';

/// Kullanıcı listesinin araması ve filtresi.
class AdminUsersController extends PagedSearch<AdminUser, UserPage> {
  final AdminService _admin;

  String _text = '';
  UserFilter _filter = UserFilter.all;

  AdminUsersController(this._admin) {
    search();
  }

  String get text => _text;

  UserFilter get filter => _filter;

  int? get total => lastPage?.total;

  void setText(String text) {
    if (text == _text) return;
    _text = text;
    searchAfterTyping();
  }

  void setFilter(UserFilter filter) {
    _filter = filter;
    search();
  }

  @override
  Future<UserPage> fetch(int page) => _admin.users(
    text: _text,
    filter: _filter,
    page: page,
    pageSize: PagedSearch.pageSize,
  );

  @override
  List<AdminUser> itemsOf(UserPage page) => page.items;

  @override
  int totalOf(UserPage page) => page.total;

  @override
  Object keyOf(AdminUser item) => item.user.id;
}
