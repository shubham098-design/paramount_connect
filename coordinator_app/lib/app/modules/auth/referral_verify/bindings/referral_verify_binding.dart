import 'package:get/get.dart';
import '../controllers/referral_verify_controller.dart';

class ReferralVerifyBinding extends Bindings {
  @override
  void dependencies() => Get.lazyPut(() => ReferralVerifyController());
}
