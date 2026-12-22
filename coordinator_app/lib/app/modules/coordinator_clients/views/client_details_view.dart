import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/client_model.dart';
import '../../../routes/app_routes.dart';
import 'package:url_launcher/url_launcher.dart';

class ClientDetailsView extends StatefulWidget {
  final ClientModel? client;
  final int? index;

  const ClientDetailsView({super.key, this.client, this.index});

  @override
  State<ClientDetailsView> createState() => _ClientDetailsViewState();
}

class _ClientDetailsViewState extends State<ClientDetailsView> {
  late ClientModel? _client;
  late int? _index;
  bool _isRefreshing = false;
  String? _refreshError;

  @override
  void initState() {
    super.initState();
    _client = widget.client;
    _index = widget.index;
    if (_client == null) {
      final arguments = Get.arguments;
      if (arguments is Map && arguments['client'] is ClientModel) {
        _client = arguments['client'] as ClientModel;
        _index = arguments['index'] is int ? arguments['index'] as int : null;
      }
    }
    final clientId = _client?.id;
    if (clientId != null && clientId.isNotEmpty) {
      unawaited(_loadLatestClient(clientId));
    }
  }

  Future<void> _loadLatestClient(String clientId) async {
    setState(() {
      _isRefreshing = true;
      _refreshError = null;
    });
    try {
      final response = await ApiHelper.get('coordinator/clients/$clientId');
      final rawClient = response['client'];
      if (rawClient is! Map) {
        throw const FormatException('The server did not return client details');
      }
      final latestClient = ClientModel.fromJson(
        Map<String, dynamic>.from(rawClient),
      );
      if (latestClient.id != clientId) {
        throw const FormatException('The server returned a different client');
      }
      if (mounted) setState(() => _client = latestClient);
    } on ApiException catch (error) {
      if (mounted) setState(() => _refreshError = error.message);
    } on FormatException {
      if (mounted) {
        setState(
          () => _refreshError = 'The server returned invalid client details',
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final client = _client;
    if (client == null) {
      return const Scaffold(
        body: SafeArea(
          child: Center(child: Text('Client details are unavailable')),
        ),
      );
    }

    final location = [
      client.city,
      client.proposalCity,
      client.proposalLocation,
    ].where((value) => value.trim().isNotEmpty).toSet().join(' · ');
    final gender = client.gender.isEmpty
        ? 'Not specified'
        : client.gender.map(_displayWord).join(', ');

    final mobile = client.mobile?.trim() ?? '';
    final email = client.email?.trim() ?? '';
    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: AppButton(
            label: 'Request company info',
            onPressed: () =>
                Get.toNamed(AppRoutes.coordinatorHome, arguments: 2),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Get.back(result: _client),
                    icon: const Icon(Icons.arrow_back_ios_new, size: 17),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Client',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _editClient(client),
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Edit',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_isRefreshing) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  _ClientIdentityCard(client: client, location: location),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _ContactAction(
                          label: 'Call',
                          icon: Icons.call_outlined,
                          onPressed: mobile.isEmpty
                              ? null
                              : () => _launchContact(
                                  Uri(scheme: 'tel', path: mobile),
                                  'Phone app',
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _ContactAction(
                          label: 'WhatsApp',
                          icon: Icons.chat_bubble_outline,
                          onPressed: mobile.isEmpty
                              ? null
                              : () => _launchContact(
                                  _whatsAppUri(mobile),
                                  'WhatsApp',
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _ContactAction(
                          label: 'Email',
                          icon: Icons.email_outlined,
                          onPressed: email.isEmpty
                              ? null
                              : () => _launchContact(
                                  Uri(scheme: 'mailto', path: email),
                                  'Email app',
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _SectionTitle('Client information'),
                  const SizedBox(height: 6),
                  _DetailGrid(
                    details: [
                      _Detail('Gender', gender),
                      _Detail('Proposal city', client.proposalCity),
                      _Detail('Proposal location', client.proposalLocation),
                      _Detail('Proposal type', client.proposalType),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _SectionTitle('Follow-up'),
                  const SizedBox(height: 6),
                  _DetailGrid(
                    details: [
                      _Detail(
                        'Agreement status',
                        client.agreementStatus ?? 'Pending',
                      ),
                      _Detail('Call status', client.callStatus ?? 'Pending'),
                      if (client.callDueAt != null)
                        _Detail(
                          'Call due',
                          MaterialLocalizations.of(
                            context,
                          ).formatShortDate(client.callDueAt!),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _SectionTitle('Contact information'),
                  const SizedBox(height: 6),
                  _ContactCard(
                    client: client,
                    isLoading: _isRefreshing,
                    errorMessage: _refreshError,
                    onRetry: client.id == null
                        ? null
                        : () => unawaited(_loadLatestClient(client.id!)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _launchContact(Uri uri, String appName) async {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      Get.snackbar('Unable to open', 'No $appName is available on this device');
    }
  }

  Uri _whatsAppUri(String mobile) {
    var digits = mobile.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) digits = '91$digits';
    return Uri.https('wa.me', '/$digits');
  }

  Future<void> _editClient(ClientModel client) async {
    final updatedClient = await Get.toNamed(
      AppRoutes.clientForm,
      arguments: {'client': client, 'index': _index},
    );
    if (updatedClient is ClientModel && mounted) {
      setState(() => _client = updatedClient);
    }
  }
}

class _ContactAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  const _ContactAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        foregroundColor: AppColors.navy,
        side: BorderSide(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(fontSize: 10)),
        ],
      ),
    );
  }
}

class _ClientIdentityCard extends StatelessWidget {
  final ClientModel client;
  final String location;

  const _ClientIdentityCard({required this.client, required this.location});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.profileIconBackground,
            foregroundColor: AppColors.navy,
            child: Text(
              client.name.trim().isEmpty
                  ? '?'
                  : client.name.trim()[0].toUpperCase(),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            client.name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (location.isNotEmpty)
            Text(
              location,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.muted,
                fontSize: 9,
              ),
            ),
          const SizedBox(height: 4),
          StatusChip(client.status),
        ],
      ),
    );
  }
}

class _DetailGrid extends StatelessWidget {
  final List<_Detail> details;

  const _DetailGrid({required this.details});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 6) / 2;
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: details
              .map(
                (detail) => SizedBox(width: width, child: _DetailTile(detail)),
              )
              .toList(),
        );
      },
    );
  }
}

class _Detail {
  final String label;
  final String value;

  const _Detail(this.label, this.value);
}

class _DetailTile extends StatelessWidget {
  final _Detail detail;

  const _DetailTile(this.detail);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            detail.label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail.value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  final ClientModel client;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;

  const _ContactCard({
    required this.client,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final hasMobile = client.mobile?.trim().isNotEmpty == true;
    final hasEmail = client.email?.trim().isNotEmpty == true;
    if (!hasMobile && !hasEmail) {
      if (isLoading) {
        return const _ContactMessage(
          icon: Icons.sync,
          message: 'Loading contact details...',
        );
      }
      if (errorMessage != null) {
        return _ContactMessage(
          icon: Icons.error_outline,
          message: errorMessage!,
          onRetry: onRetry,
        );
      }
      return const _ContactMessage(
        icon: Icons.info_outline,
        message: 'No contact details are available.',
      );
    }

    return Card(
      color: AppColors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasMobile)
              _ContactLine(
                icon: Icons.phone_outlined,
                value: client.mobile!.trim(),
              ),
            if (hasMobile && hasEmail) const SizedBox(height: 12),
            if (hasEmail)
              _ContactLine(
                icon: Icons.email_outlined,
                value: client.email!.trim(),
              ),
            if (errorMessage != null) ...[
              const SizedBox(height: 12),
              _ContactMessage(
                icon: Icons.error_outline,
                message: errorMessage!,
                onRetry: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContactMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  const _ContactMessage({
    required this.icon,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.muted),
        title: Text(message, style: TextStyle(color: AppColors.muted)),
        trailing: onRetry == null
            ? null
            : IconButton(
                tooltip: 'Retry',
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
              ),
      ),
    );
  }
}

class _ContactLine extends StatelessWidget {
  final IconData icon;
  final String value;

  const _ContactLine({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.muted),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText(
            value,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

String _displayWord(String value) => value.isEmpty
    ? value
    : '${value[0].toUpperCase()}${value.substring(1).toLowerCase()}';
