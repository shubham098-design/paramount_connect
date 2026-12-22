import 'package:get/get.dart';
import '../controllers/coordinator_controller.dart';
import '../controllers/coordinator_dashboard_controller.dart';

class CoordinatorDashboardBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<CoordinatorController>()) {
      Get.put<CoordinatorController>(CoordinatorController(), permanent: true);
    }
    Get.lazyPut(() => CoordinatorDashboardController());
  }
}
