import 'package:get/get.dart';

import '../controllers/password_reset_controller.dart';

class PasswordResetBinding extends Bindings {
  @override
  void dependencies() {
    final role = Get.arguments;
    if (role != 'coordinator' && role != 'client') {
      throw ArgumentError.value(role, 'role', 'Unsupported account role');
    }
    Get.lazyPut(() => PasswordResetController(role: role as String));
  }
}
