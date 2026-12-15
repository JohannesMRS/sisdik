import '../core/api_client.dart';

/// Beranda ringkas (Fase 4A): {today, todaySchedule[], announcements[≤5], events[≤4]}.
class HomeService {
  Future<Map<String, dynamic>> getHome() async =>
    Map<String, dynamic>.from((await ApiClient.dio.get('/home')).data['data'] as Map);
}
