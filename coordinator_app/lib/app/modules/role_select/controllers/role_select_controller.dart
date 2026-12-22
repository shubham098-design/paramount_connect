import 'package:get/get.dart';
import '../../../routes/app_routes.dart';

class RoleSelectController extends GetxController {
  final selectedRole = ''.obs;

  void selectRole(String role) {
    selectedRole.value = role;
    Future<void>.delayed(const Duration(milliseconds: 180)).then((_) {
      Get.toNamed(
        role == 'Coordinator' ? AppRoutes.login : AppRoutes.clientLogin,
      );
    });
  }
}
