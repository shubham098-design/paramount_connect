class ClientProposalData {
  final String clientName;
  final String city;
  final String proposalCity;
  final String proposalLocation;
  final String proposalType;
  final String proposalStatus;
  final String coordinatorName;
  final String coordinatorCode;
  final String callStatus;
  final int? dueInDays;
  final DateTime? dueAt;
  final DateTime? scheduledAt;
  final DateTime? callSlotRequestedAt;

  const ClientProposalData({
    required this.clientName,
    required this.city,
    required this.proposalCity,
    required this.proposalLocation,
    required this.proposalType,
    required this.proposalStatus,
    required this.coordinatorName,
    required this.coordinatorCode,
    required this.callStatus,
    required this.dueInDays,
    required this.dueAt,
    required this.scheduledAt,
    required this.callSlotRequestedAt,
  });

  factory ClientProposalData.fromJson(Map<String, dynamic> json) {
    final addedBy = json['addedBy'] is Map
        ? _readMap(json['addedBy'], 'addedBy')
        : <String, dynamic>{};
    final call = _readMap(json['call'], 'call');
    final clientName = _readText(json['client']);
    if (clientName == null) {
      throw const FormatException(
        'Proposal response is missing the client name',
      );
    }

    final dueInDays = call['dueInDays'];
    return ClientProposalData(
      clientName: clientName,
      city: _readText(json['city']) ?? '—',
      proposalCity: _readText(json['proposalCity']) ?? '—',
      proposalLocation: _readText(json['proposalLocation']) ?? '—',
      proposalType: _readText(json['proposalType']) ?? '—',
      proposalStatus: _readText(json['proposalStatus']) ?? 'unknown',
      coordinatorName: _readText(addedBy['name']) ?? 'Independent registration',
      coordinatorCode: _readText(addedBy['coordinatorCode']) ?? '—',
      callStatus: _readText(call['status']) ?? 'pending',
      dueInDays: dueInDays is num ? dueInDays.toInt() : null,
      dueAt: _readDate(call['dueAt']),
      scheduledAt: _readDate(call['scheduledAt']),
      callSlotRequestedAt: _readDate(call['callSlotRequestedAt']),
    );
  }

  ClientProposalData withCallSlotRequestedAt(DateTime requestedAt) {
    return ClientProposalData(
      clientName: clientName,
      city: city,
      proposalCity: proposalCity,
      proposalLocation: proposalLocation,
      proposalType: proposalType,
      proposalStatus: proposalStatus,
      coordinatorName: coordinatorName,
      coordinatorCode: coordinatorCode,
      callStatus: callStatus,
      dueInDays: dueInDays,
      dueAt: dueAt,
      scheduledAt: scheduledAt,
      callSlotRequestedAt: requestedAt,
    );
  }

  static Map<String, dynamic> _readMap(Object? value, String field) {
    if (value is Map) return Map<String, dynamic>.from(value);
    throw FormatException('Proposal response has invalid $field data');
  }

  static String? _readText(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static DateTime? _readDate(Object? value) {
    if (value == null) return null;
    if (value is String) {
      final date = DateTime.tryParse(value);
      if (date != null) return date;
    }
    throw const FormatException('Proposal response has an invalid date');
  }
}
