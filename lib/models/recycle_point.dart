class RecyclePoint {
  final String id;
  final String name;
  final String description;
  final String type; // ej: plastico, vidrio, papel, electronicos
  final double lat;
  final double lng;
  final bool approved;
  final String createdBy;

  RecyclePoint({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.lat,
    required this.lng,
    required this.approved,
    required this.createdBy,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'description': description,
        'type': type,
        'lat': lat,
        'lng': lng,
        'approved': approved,
        'createdBy': createdBy,
      };

  factory RecyclePoint.fromMap(String id, Map<String, dynamic> m) {
    return RecyclePoint(
      id: id,
      name: m['name'] ?? '',
      description: m['description'] ?? '',
      type: m['type'] ?? 'otros',
      lat: ((m['lat'] ?? 0) as num).toDouble(),
      lng: ((m['lng'] ?? 0) as num).toDouble(),
      approved: (m['approved'] ?? false) as bool,
      createdBy: m['createdBy'] ?? '',
    );
  }
}
