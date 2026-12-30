const String messMenuLastUpdatedApiBaseUrl =
    'http://10.195.160.175:5005/api/';

class MessMenuLastUpdated {
  final String hostel;
  final DateTime lastUpdated;
  final bool success;

  const MessMenuLastUpdated({
    required this.hostel,
    required this.lastUpdated,
    required this.success,
  });

  factory MessMenuLastUpdated.fromJson(Map<String, dynamic> json) {
    final hostel = json['hostel'];
    final lastUpdated = json['last_updated'];
    final success = json['success'];

    if (hostel is! String || hostel.isEmpty) {
      throw const FormatException('Missing hostel in last-updated response');
    }
    if (lastUpdated is! String) {
      throw const FormatException(
          'Missing last_updated in last-updated response');
    }
    if (success is! bool) {
      throw const FormatException('Missing success in last-updated response');
    }

    return MessMenuLastUpdated(
      hostel: hostel,
      lastUpdated: DateTime.parse(lastUpdated),
      success: success,
    );
  }
}

String messMenuLastUpdatedHostelCode(String hostel) {
  final value = hostel.trim();
  if (value.isEmpty) {
    throw ArgumentError.value(hostel, 'hostel', 'Must not be empty');
  }

  if (value.toLowerCase() == 'tansa' || value.toLowerCase() == 'qip') {
    return value;
  }

  final number = value.replaceFirst(RegExp(r'^H-?', caseSensitive: false), '');
  return 'H$number';
}
