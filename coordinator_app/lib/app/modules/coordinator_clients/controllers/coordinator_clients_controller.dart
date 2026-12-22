import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_helper.dart';
import '../../../data/models/client_model.dart';

typedef ClientPageFetcher = Future<Map<String, dynamic>> Function(String path);

class CoordinatorClientsController extends GetxController {
  static const _pageSize = 20;

  final ClientPageFetcher _fetchClients;

  CoordinatorClientsController({ClientPageFetcher? fetchClients})
    : _fetchClients = fetchClients ?? ApiHelper.get;

  final clients = <ClientModel>[].obs;
  final total = 0.obs;
  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final errorMessage = ''.obs;
  final loadMoreErrorMessage = ''.obs;
  final searchText = ''.obs;
  final statusFilter = 'All'.obs;
  final searchController = TextEditingController();
  final scrollController = ScrollController();

  Timer? _searchDebounce;
  int _requestGeneration = 0;
  int _page = 0;
  String _appliedSearch = '';

  bool get isSearchPending => searchText.value.trim() != _appliedSearch;

  bool get hasMore =>
      searchText.value.trim() == _appliedSearch && clients.length < total.value;

  List<ClientModel> get visibleClients {
    final selectedStatus = statusFilter.value.toLowerCase();
    if (selectedStatus == 'all') return clients.toList(growable: false);
    return clients
        .where((client) => client.status.toLowerCase() == selectedStatus)
        .toList(growable: false);
  }

  void setStatusFilter(String status) => statusFilter.value = status;

  @override
  void onInit() {
    super.onInit();
    scrollController.addListener(_handleScroll);
    unawaited(loadClients(reset: true));
  }

  void onSearchChanged(String value) {
    searchText.value = value;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () => loadClients(reset: true),
    );
  }

  Future<void> refreshClients() => loadClients(reset: true);

  Future<void> loadClients({bool reset = false}) async {
    if (!reset && (isLoading.value || isLoadingMore.value || !hasMore)) {
      return;
    }

    if (reset) {
      _requestGeneration++;
      errorMessage.value = '';
      loadMoreErrorMessage.value = '';
      isLoading.value = true;
      isLoadingMore.value = false;
    } else {
      isLoadingMore.value = true;
      loadMoreErrorMessage.value = '';
    }

    final generation = _requestGeneration;
    final requestedPage = reset ? 1 : _page + 1;
    final search = searchController.text.trim();
    final query = <String>[
      'page=$requestedPage',
      'limit=$_pageSize',
      if (search.isNotEmpty) 'search=${Uri.encodeQueryComponent(search)}',
    ].join('&');

    try {
      final response = await _fetchClients('coordinator/clients?$query');
      if (generation != _requestGeneration) return;

      final rawItems = response['items'];
      final rawTotal = response['total'];
      if (rawItems is! List || rawTotal is! num) {
        throw const ApiException('The server returned an invalid client list');
      }

      final items = rawItems.map((item) {
        if (item is! Map) {
          throw const ApiException('The server returned an invalid client');
        }
        return ClientModel.fromJson(Map<String, dynamic>.from(item));
      }).toList();

      if (reset) {
        clients.assignAll(items);
        _appliedSearch = search;
      } else {
        final existingIds = clients.map((client) => client.id).toSet();
        clients.addAll(
          items.where(
            (client) => client.id == null || !existingIds.contains(client.id),
          ),
        );
      }
      total.value = rawTotal.toInt();
      _page = requestedPage;
    } on ApiException catch (error) {
      if (generation == _requestGeneration) {
        if (reset) {
          errorMessage.value = error.message;
        } else {
          loadMoreErrorMessage.value = error.message;
        }
      }
    } on FormatException {
      if (generation == _requestGeneration) {
        final message = 'The server returned invalid client data';
        if (reset) {
          errorMessage.value = message;
        } else {
          loadMoreErrorMessage.value = message;
        }
      }
    } finally {
      if (generation == _requestGeneration) {
        isLoading.value = false;
        isLoadingMore.value = false;
      }
    }
  }

  void _handleScroll() {
    if (!scrollController.hasClients || !hasMore) return;
    if (scrollController.position.extentAfter < 240) {
      unawaited(loadClients());
    }
  }

  @override
  void onClose() {
    _searchDebounce?.cancel();
    searchController.dispose();
    scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.onClose();
  }
}
