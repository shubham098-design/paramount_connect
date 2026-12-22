import 'package:get/get.dart';
import '../controllers/client_referral_controller.dart';

class ClientReferralBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => ClientReferralController());
  }
}
