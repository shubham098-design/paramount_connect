import 'package:get/get.dart';

class CoordinatorHomeController extends GetxController {
  final currentIndex = 0.obs;

  @override
  void onInit() {
    super.onInit();
    final arg = Get.arguments;
    if (arg is int) currentIndex.value = arg;
  }
}
