import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_helper.dart';
import '../../../core/constants/indian_locations.dart';
import '../../../core/utils/helpers.dart';
import '../../../data/models/client_model.dart';
import '../../coordinator_clients/controllers/coordinator_clients_controller.dart';
import '../../coordinator_dashboard/controllers/coordinator_controller.dart';

class ClientFormController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final city = TextEditingController();
  final proposalCity = TextEditingController();
  final mobile = TextEditingController();
  final email = TextEditingController();
  final proposalType = TextEditingController();
  final proposalLocation = ''.obs;
  final gender = <String>{}.obs;
  final privacy = true.obs;
  final proposalLocations = <String>[...IndianLocations.proposalLocations].obs;
  final isLoading = false.obs;

  int? editIndex;
  ClientModel? editing;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is Map && args['client'] is ClientModel) {
      editing = args['client'] as ClientModel;
      editIndex = args['index'] as int?;
      _loadClient(editing!);
      if (!proposalLocations.contains(editing!.proposalLocation)) {
        proposalLocations.add(editing!.proposalLocation);
      }
    }
  }

  void _loadClient(ClientModel client) {
    name.text = client.name;
    city.text = client.city;
    proposalCity.text = client.proposalCity;
    mobile.text = client.mobile ?? '';
    email.text = client.email ?? '';
    proposalLocation.value = client.proposalLocation;
    proposalType.text = client.proposalType;
    if (client.gender.isNotEmpty) {
      gender.add(_displayGender(client.gender.first));
    }
    privacy.value = client.contactPrivacy;
  }

  void selectGender(String value) {
    if (gender.contains(value)) {
      gender.remove(value);
    } else {
      gender
        ..clear()
        ..add(value);
    }
  }

  Future<void> save() async {
    if (isLoading.value || !formKey.currentState!.validate()) return;
    if (!proposalLocations.contains(proposalLocation.value)) {
      AppFeedback.error('Select a proposal location');
      return;
    }

    final client = ClientModel(
      id: editing?.id,
      name: name.text.trim(),
      city: city.text.trim(),
      proposalCity: proposalCity.text.trim(),
      proposalLocation: proposalLocation.value,
      proposalType: proposalType.text.trim(),
      status: editing?.status ?? 'Under review',
      gender: gender.toList(),
      mobile: mobile.text.trim(),
      email: email.text.trim(),
      contactPrivacy: privacy.value,
    );

    isLoading.value = true;
    try {
      final Map<String, dynamic> data;
      if (editing == null) {
        data = await ApiHelper.post(
          'coordinator/clients',
          body: client.toApiJson(),
          retryOnUnauthorized: true,
        );
      } else {
        final clientId = editing!.id;
        if (clientId == null || clientId.isEmpty) {
          throw const ApiException(
            'This client is not linked to a server record. Refresh and retry.',
          );
        }
        final body = client.toApiJson();
        if (client.proposalCity == editing!.proposalCity) {
          body.remove('proposalCity');
        }
        if (client.proposalLocation == editing!.proposalLocation) {
          body.remove('proposalLocation');
        }
        if (client.proposalType == editing!.proposalType) {
          body.remove('proposalType');
        }
        data = await ApiHelper.patch(
          'coordinator/clients/$clientId',
          body: body,
        );
      }

      final rawClient = data['client'];
      if (rawClient is! Map) {
        throw const ApiException('The server did not return the saved client');
      }
      final savedClient = ClientModel.fromJson(
        Map<String, dynamic>.from(rawClient),
      );
      if (savedClient.id == null || savedClient.id!.isEmpty) {
        throw const ApiException('The server did not return the client ID');
      }
      Get.find<CoordinatorController>().upsertClient(
        savedClient,
        isNew: editing == null,
      );
      if (Get.isRegistered<CoordinatorClientsController>()) {
        unawaited(Get.find<CoordinatorClientsController>().refreshClients());
      }

      Get.back(result: savedClient);
      AppFeedback.success(
        editing == null ? 'Client added successfully' : 'Client updated',
      );
    } on ApiException catch (error) {
      AppFeedback.error(error.message);
    } on FormatException {
      AppFeedback.error('The server returned invalid client data');
    } finally {
      isLoading.value = false;
    }
  }

  static String _displayGender(String value) {
    return value.isEmpty
        ? value
        : '${value[0].toUpperCase()}${value.substring(1).toLowerCase()}';
  }

  @override
  void onClose() {
    name.dispose();
    city.dispose();
    proposalCity.dispose();
    mobile.dispose();
    email.dispose();
    proposalType.dispose();
    super.onClose();
  }
}
