import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/data/models/client_model.dart';
import 'package:paramount_app/app/modules/coordinator_clients/controllers/coordinator_clients_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'keeps current client rows visible until search results arrive',
    () async {
      final searchResponse = Completer<Map<String, dynamic>>();
      var requestCount = 0;
      final controller = CoordinatorClientsController(
        fetchClients: (path) {
          requestCount++;
          if (requestCount == 1) {
            return Future.value(_response('Existing Client'));
          }
          expect(path, contains('search=New+Client'));
          return searchResponse.future;
        },
      );

      await controller.loadClients(reset: true);
      controller.searchController.text = 'New Client';
      controller.onSearchChanged('New Client');
      final pendingSearch = controller.loadClients(reset: true);

      expect(controller.isLoading.value, isTrue);
      expect(controller.clients.single.name, 'Existing Client');

      searchResponse.complete(_response('New Client'));
      await pendingSearch;

      expect(controller.isLoading.value, isFalse);
      expect(controller.clients.single.name, 'New Client');
      controller.onClose();
    },
  );

  test('refresh reloads the list after a client is saved', () async {
    var requestCount = 0;
    final controller = CoordinatorClientsController(
      fetchClients: (_) async {
        requestCount++;
        return _response(requestCount == 1 ? 'Before save' : 'New client');
      },
    );

    await controller.loadClients(reset: true);
    await controller.refreshClients();

    expect(controller.clients.single.name, 'New client');
    expect(controller.total.value, 1);
    controller.onClose();
  });

  test('filters the loaded clients by the selected status', () {
    final controller = CoordinatorClientsController(
      fetchClients: (_) async => _response('Unused'),
    );
    controller.clients.addAll([
      _client('Active client', status: 'Active'),
      _client('Under review client', status: 'Under review'),
    ]);

    controller.setStatusFilter('Under review');

    expect(controller.visibleClients.map((client) => client.name), [
      'Under review client',
    ]);
    controller.onClose();
  });
}

Map<String, dynamic> _response(String name) => {
  'items': [
    {
      '_id': '67a123456789012345678901',
      'name': name,
      'city': 'Jaipur',
      'proposalCity': 'Ajmer',
      'proposalLocation': 'Rajasthan',
      'proposalType': 'Consultation',
      'proposalStatus': 'under_review',
    },
  ],
  'total': 1,
};

ClientModel _client(String name, {required String status}) => ClientModel(
  name: name,
  city: 'Jaipur',
  proposalCity: 'Ajmer',
  proposalLocation: 'Rajasthan',
  proposalType: 'Consultation',
  status: status,
);
