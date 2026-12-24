class OfficerActivityLog {
  const OfficerActivityLog({
    required this.id,
    required this.officerName,
    required this.action,
    required this.details,
    required this.createdAt,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String officerName;
  final String action;
  final String details;
  final DateTime createdAt;
  final double? latitude;
  final double? longitude;

  factory OfficerActivityLog.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.tryParse(json['created_at']?.toString() ?? '');
    if (createdAt == null) {
      throw const FormatException('Officer log is missing created_at.');
    }

    final details = json['details'];
    final detailsText = switch (details) {
      Map() =>
        details.entries
            .where((entry) => entry.value != null)
            .map(
              (entry) =>
                  '${entry.key.toString().replaceAll('_', ' ')}: ${entry.value}',
            )
            .join(' · '),
      Iterable() => details.join(' · '),
      null => '',
      _ => details.toString(),
    };

    return OfficerActivityLog(
      id: json['id']?.toString() ?? '',
      officerName: json['officer_name']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      details: detailsText,
      createdAt: createdAt,
      latitude: double.tryParse(json['latitude']?.toString() ?? ''),
      longitude: double.tryParse(json['longitude']?.toString() ?? ''),
    );
  }
}
