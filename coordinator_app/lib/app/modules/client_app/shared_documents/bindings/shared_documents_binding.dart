import 'package:get/get.dart';
import '../controllers/shared_documents_controller.dart';

class SharedDocumentsBinding extends Bindings {
  @override
  void dependencies() =>
      Get.lazyPut(() => SharedDocumentsController());
}
