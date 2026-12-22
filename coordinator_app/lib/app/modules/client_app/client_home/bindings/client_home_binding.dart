import 'package:get/get.dart';
import '../controllers/client_home_controller.dart';
import '../../client_profile/controllers/client_profile_controller.dart';

class ClientHomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => ClientHomeController());
    Get.lazyPut(() => ClientProfileController());
  }
}
