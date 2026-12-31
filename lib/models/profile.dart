class HazyProfile {
  const HazyProfile({
    required this.id,
    required this.name,
    this.createdAt,
    this.updatedAt,
  });

  factory HazyProfile.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) =>
        value is String ? DateTime.tryParse(value) : null;

    return HazyProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }

  final String id;
  final String name;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}
