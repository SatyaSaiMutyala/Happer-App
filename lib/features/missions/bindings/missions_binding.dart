import 'package:get/get.dart';
import 'package:happer_app/core/network/api_client.dart';
import 'package:happer_app/features/missions/data/repositories/missions_repository.dart';

class MissionsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ApiClient>(() => ApiClient(), fenix: true);
    Get.lazyPut<MissionsRepository>(() => MissionsRepository(Get.find()),
        fenix: true);
  }
}
