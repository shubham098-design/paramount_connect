class ClientDashboardData {
  final String? clientId;
  final String clientName;
  final String clientCity;
  final String proposalStatus;
  final String proposalCity;
  final String proposalLocation;
  final String proposalType;
  final String coordinatorName;
  final String coordinatorCode;
  final String coordinatorCity;
  final String coordinatorMobile;
  final bool hasCoordinator;
  final List<ClientTimelineItem> timeline;

  const ClientDashboardData({
    this.clientId,
    required this.clientName,
    required this.clientCity,
    required this.proposalStatus,
    required this.proposalCity,
    required this.proposalLocation,
    required this.proposalType,
    required this.coordinatorName,
    required this.coordinatorCode,
    required this.coordinatorCity,
    required this.coordinatorMobile,
    required this.hasCoordinator,
    required this.timeline,
  });

  factory ClientDashboardData.fromJson(Map<String, dynamic> json) {
    final client = _readMap(json['client'], 'client');
    final hasCoordinator = json['coordinator'] is Map;
    final coordinator = hasCoordinator
        ? _readMap(json['coordinator'], 'coordinator')
        : <String, dynamic>{};
    final proposal = _readMap(json['proposal'], 'proposal');
    final clientName = _readText(client['name']);
    if (clientName == null) {
      throw const FormatException(
        'Client dashboard is missing the client name',
      );
    }

    final timeline = json['timeline'];
    if (timeline is! List) {
      throw const FormatException('Client dashboard is missing the timeline');
    }

    return ClientDashboardData(
      clientId: _readText(client['id']),
      clientName: clientName,
      clientCity: _readText(client['city']) ?? '—',
      proposalStatus: _readText(proposal['proposalStatus']) ?? 'unknown',
      proposalCity: _readText(proposal['proposalCity']) ?? '—',
      proposalLocation: _readText(proposal['proposalLocation']) ?? '—',
      proposalType: _readText(proposal['proposalType']) ?? '—',
      coordinatorName: _readText(coordinator['name']) ?? 'Independent account',
      coordinatorCode: _readText(coordinator['coordinatorCode']) ?? '—',
      coordinatorCity: _readText(coordinator['city']) ?? '—',
      coordinatorMobile: _readText(coordinator['mobile']) ?? '',
      hasCoordinator: hasCoordinator,
      timeline: timeline
          .map((item) => ClientTimelineItem.fromJson(item))
          .toList(growable: false),
    );
  }

  static Map<String, dynamic> _readMap(Object? value, String field) {
    if (value is Map) return Map<String, dynamic>.from(value);
    throw FormatException('Client dashboard has invalid $field data');
  }

  static String? _readText(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }
}

class ClientTimelineItem {
  final String key;
  final String state;
  final int? dueInDays;

  const ClientTimelineItem({
    required this.key,
    required this.state,
    this.dueInDays,
  });

  factory ClientTimelineItem.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Client dashboard has invalid timeline data');
    }
    final item = Map<String, dynamic>.from(json);
    final key = ClientDashboardData._readText(item['key']);
    final state = ClientDashboardData._readText(item['state']);
    if (key == null || state == null) {
      throw const FormatException('Client dashboard has invalid timeline data');
    }
    final dueInDays = item['dueInDays'];
    return ClientTimelineItem(
      key: key,
      state: state,
      dueInDays: dueInDays is num ? dueInDays.toInt() : null,
    );
  }
}
