import 'package:get/get.dart';
import '../controllers/coordinator_home_controller.dart';
import '../id_card/controllers/id_card_controller.dart';
import '../documents/controllers/documents_controller.dart';
import '../credentials/controllers/credentials_controller.dart';

class CoordinatorHomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => CoordinatorHomeController());

    final selectedPage = Get.arguments is int ? Get.arguments as int : 0;
    switch (selectedPage) {
      case 1:
        if (!Get.isRegistered<DocumentsController>()) {
          Get.put(DocumentsController(), permanent: true);
        }
        break;
      case 2:
        if (!Get.isRegistered<CredentialsController>()) {
          Get.put(CredentialsController(), permanent: true);
        }
        break;
      default:
        if (!Get.isRegistered<IdCardController>()) {
          Get.put(IdCardController(), permanent: true);
        }
        break;
    }
  }
}
