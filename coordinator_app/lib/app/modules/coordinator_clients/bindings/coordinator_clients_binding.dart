import 'package:get/get.dart';
import '../controllers/coordinator_clients_controller.dart';

class CoordinatorClientsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<CoordinatorClientsController>()) {
      Get.lazyPut(() => CoordinatorClientsController());
    }
  }
}
