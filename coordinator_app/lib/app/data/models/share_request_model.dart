class ShareRequestModel {
  final String document;
  final String client;
  final String? clientId;
  final List<String> items;
  final String status;
  final String rawStatus;

  ShareRequestModel({
    required this.document,
    required this.client,
    required this.clientId,
    required this.items,
    required this.status,
    required this.rawStatus,
  });

  factory ShareRequestModel.fromJson(Map<String, dynamic> json) {
    final rawClient = json['client'];
    final client = rawClient is Map && rawClient['name'] is String
        ? rawClient['name'] as String
        : 'Your coordinator account';
    final clientId = rawClient is Map
        ? (rawClient['_id'] ?? rawClient['id'])?.toString()
        : null;
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems.whereType<String>().toList()
        : <String>[];
    final rawStatus = json['status'];
    return ShareRequestModel(
      document: items.isEmpty
          ? 'Company information'
          : items.map(_itemLabel).join(', '),
      client: client,
      clientId: clientId,
      items: items,
      status: rawStatus is String ? _displayStatus(rawStatus) : 'Pending',
      rawStatus: rawStatus is String ? rawStatus.toLowerCase() : 'pending',
    );
  }

  static String _itemLabel(String key) {
    switch (key) {
      case 'gst':
        return 'GST';
      case 'pan':
        return 'PAN';
      case 'profile':
        return 'Company Profile';
      case 'agreement':
        return 'Agreement';
      default:
        return key;
    }
  }

  static String _displayStatus(String status) {
    if (status.isEmpty) return 'Pending';
    return '${status[0].toUpperCase()}${status.substring(1)}';
  }
}
