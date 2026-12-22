import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_back_header.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/client_model.dart';
import '../../../routes/app_routes.dart';
import '../controllers/coordinator_clients_controller.dart';
import 'client_directory_card.dart';

class CoordinatorClientsView extends GetView<CoordinatorClientsController> {
  final bool embedded;

  const CoordinatorClientsView({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: embedded
                    ? const Text(
                        'Clients',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : const AppBackHeader('All Clients'),
              ),
              IconButton.filledTonal(
                tooltip: 'Add client',
                onPressed: () async {
                  final result = await Get.toNamed(AppRoutes.clientForm);
                  if (result is ClientModel) {
                    controller.refreshClients();
                  }
                },
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: TextField(
            controller: controller.searchController,
            onChanged: controller.onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search clients by name',
              prefixIcon: const Icon(Icons.search),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              suffixIcon: Obx(
                () => controller.searchText.value.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          controller.searchController.clear();
                          controller.onSearchChanged('');
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
              filled: true,
              fillColor: AppColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 34,
          child: Obx(() {
            final selectedStatus = controller.statusFilter.value;
            return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              itemCount: _statusFilters.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final status = _statusFilters[index];
                final selected = selectedStatus == status;
                return ChoiceChip(
                  label: Text(status),
                  selected: selected,
                  onSelected: (_) => controller.setStatusFilter(status),
                  selectedColor: AppColors.navy,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  side: BorderSide(color: AppColors.border),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                );
              },
            );
          }),
        ),
        const SizedBox(height: 12),
        Obx(
          () => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                controller.errorMessage.value.isNotEmpty
                    ? 'Could not update results'
                    : controller.isLoading.value || controller.isSearchPending
                    ? 'Searching clients...'
                    : '${controller.visibleClients.length} of '
                          '${controller.total.value} clients',
                style: AppTextStyles.subtitle,
              ),
            ),
          ),
        ),
        Obx(
          () =>
              controller.errorMessage.value.isEmpty &&
                  (controller.isLoading.value || controller.isSearchPending) &&
                  controller.clients.isNotEmpty
              ? const LinearProgressIndicator(minHeight: 2)
              : const SizedBox(height: 2),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Obx(() {
            if (controller.isLoading.value && controller.clients.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (controller.clients.isEmpty) {
              return _buildEmptyState();
            }
            final clients = controller.visibleClients;
            if (clients.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'No ${controller.statusFilter.value.toLowerCase()} clients found',
                      style: TextStyle(color: AppColors.muted),
                    ),
                    if (controller.hasMore) ...[
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: controller.loadClients,
                        child: const Text('Load more clients'),
                      ),
                    ],
                  ],
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: controller.refreshClients,
              child: Column(
                children: [
                  if (controller.errorMessage.value.isNotEmpty)
                    _buildSearchError(controller.errorMessage.value),
                  Expanded(
                    child: ListView.builder(
                      controller: controller.scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                      itemCount: clients.length + 1,
                      itemBuilder: (context, index) {
                        if (index == clients.length) {
                          return Obx(_buildListFooter);
                        }
                        final client = clients[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ClientDirectoryCard(
                            client: client,
                            onTap: () => _openClientDetails(client, index),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
    if (embedded) return content;
    return Scaffold(body: SafeArea(child: content));
  }

  static const _statusFilters = ['All', 'Under review', 'Active'];

  Future<void> _openClientDetails(ClientModel client, int index) async {
    final updatedClient = await Get.toNamed(
      AppRoutes.clientDetails,
      arguments: {'client': client, 'index': index},
    );
    if (updatedClient is! ClientModel) return;

    final clientIndex = controller.clients.indexWhere(
      (item) => item.id != null && item.id == updatedClient.id,
    );
    if (clientIndex >= 0) {
      controller.clients[clientIndex] = updatedClient;
    }
  }

  Widget _buildSearchError(String message) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Could not update search results: $message',
              style: const TextStyle(color: AppColors.red, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: controller.refreshClients,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    if (controller.errorMessage.value.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(controller.errorMessage.value, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              AppButton(label: 'Retry', onPressed: controller.refreshClients),
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 100),
        Center(
          child: Text(
            controller.searchController.text.trim().isEmpty
                ? 'No clients found'
                : 'No clients match your search',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _buildListFooter() {
    if (controller.isLoadingMore.value) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (controller.loadMoreErrorMessage.value.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: AppButton(
          label: 'Could not load more clients · Retry',
          outlined: true,
          onPressed: controller.loadClients,
        ),
      );
    }
    if (controller.isLoading.value) return const SizedBox(height: 8);
    if (controller.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: AppButton(
          label: 'Load more clients',
          outlined: true,
          onPressed: controller.loadClients,
        ),
      );
    }
    return const SizedBox(height: 8);
  }
}
