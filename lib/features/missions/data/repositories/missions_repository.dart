import 'package:happer_app/core/network/api_client.dart';
import 'package:happer_app/core/network/api_endpoints.dart';
import 'package:happer_app/features/missions/data/models/mission_model.dart';

class ActiveMissionsResult {
  final List<MissionModel> missions;
  final int totalRecords;

  ActiveMissionsResult({required this.missions, required this.totalRecords});
}

class MissionsRepository {
  final ApiClient _client;

  MissionsRepository(this._client);

  Future<ActiveMissionsResult> getActiveMissions({
    int page = 1,
    int perPage = 10,
  }) async {
    final response = await _client.get(
      ApiEndpoints.getActiveMissions,
      requiresAuth: true,
      queryParams: {'page': '$page', 'perPage': '$perPage'},
    );
    final outer = response['data'] as Map<String, dynamic>? ?? {};
    final list = (outer['data'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(MissionModel.fromJson)
        .toList();
    final total = (outer['totalRecords'] as num?)?.toInt() ?? list.length;
    return ActiveMissionsResult(missions: list, totalRecords: total);
  }
}
