import 'package:get/get.dart';
import '../controllers/client_registration_controller.dart';

class ClientRegistrationBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ClientRegistrationController>(
      () => ClientRegistrationController(),
    );
  }
}
