class Reward {
  final String id;
  final String title;
  final String description;
  final int cost;
  final String icon;
  final String? imageBase64;

  Reward({
    required this.id,
    required this.title,
    required this.description,
    required this.cost,
    required this.icon,
    this.imageBase64,
  });

  Map<String, dynamic> toMap() => {
        'title': title,
        'description': description,
        'cost': cost,
        'icon': icon,
        'imageBase64': imageBase64,
      };

  factory Reward.fromMap(String id, Map<String, dynamic> m) {
    final numCost = (m['cost'] ?? 0) as num;
    return Reward(
      id: id,
      title: m['title'] ?? '',
      description: m['description'] ?? '',
      cost: numCost.toInt(),
      icon: m['icon'] ?? 'gift',
      imageBase64: m['imageBase64'] as String?,
    );
  }
}
