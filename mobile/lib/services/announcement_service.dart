import '../models/announcement.dart';
import 'api_client.dart';

/// Kullanıcıya gösterilecek duyurular.
class AnnouncementService {
  final ApiClient _api;

  const AnnouncementService(this._api);

  /// Süresi dolmamış duyurular; en yeni önce.
  Future<List<Announcement>> active() async {
    final data = await _api.get('/announcements');

    return [
      for (final item in data as List<dynamic>)
        Announcement.fromJson(Map<String, dynamic>.from(item)),
    ];
  }
}
