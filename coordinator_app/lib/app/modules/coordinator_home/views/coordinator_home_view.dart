import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/coordinator_home_controller.dart';
import '../id_card/views/id_card_view.dart';
import '../documents/views/documents_view.dart';
import '../credentials/views/credentials_view.dart';

class CoordinatorHomeView extends GetView<CoordinatorHomeController> {
  const CoordinatorHomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Obx(() => _selectedPage(controller.currentIndex.value)),
    );
  }

  Widget _selectedPage(int index) {
    switch (index) {
      case 1:
        return const DocumentsView();
      case 2:
        return const CredentialsView();
      default:
        return const IdCardView();
    }
  }
}
