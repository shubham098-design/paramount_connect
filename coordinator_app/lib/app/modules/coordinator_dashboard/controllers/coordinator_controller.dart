import 'dart:async';

import 'package:get/get.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_helper.dart';
import '../../../data/models/client_model.dart';

class CoordinatorController extends GetxController {
  final clients = <ClientModel>[].obs;
  final clientCount = 0.obs;
  final isLoadingClients = true.obs;
  final clientErrorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(loadClients());
  }

  Future<void> loadClients() async {
    isLoadingClients.value = true;
    clientErrorMessage.value = '';
    try {
      final data = await ApiHelper.get('coordinator/clients');
      final rawItems = data['items'];
      if (rawItems is! List) {
        throw const ApiException('The server returned an invalid client list');
      }
      final rawTotal = data['total'];
      if (rawTotal is! num) {
        throw const ApiException('The server returned an invalid client count');
      }
      final items = rawItems.map((item) {
        if (item is! Map) {
          throw const ApiException('The server returned an invalid client');
        }
        return ClientModel.fromJson(Map<String, dynamic>.from(item));
      }).toList();
      clients.assignAll(items);
      clientCount.value = rawTotal.toInt();
    } on ApiException catch (error) {
      clientErrorMessage.value = error.message;
    } finally {
      isLoadingClients.value = false;
    }
  }

  void upsertClient(ClientModel client, {required bool isNew}) {
    final index = clients.indexWhere(
      (item) => item.id != null && item.id == client.id,
    );
    if (index == -1) {
      if (isNew) {
        clients.insert(0, client);
        clientCount.value++;
        if (clients.length > 20) clients.removeLast();
      }
    } else {
      clients[index] = client;
    }
  }
}
