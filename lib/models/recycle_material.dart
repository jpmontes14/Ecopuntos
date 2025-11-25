class RecycleMaterial {
  final String id;
  final String name;
  final String unit; // ej: kg, unidades
  final double rate; // puntos por unidad
  final String icon; // nombre del ícono

  RecycleMaterial({
    required this.id,
    required this.name,
    required this.unit,
    required this.rate,
    required this.icon,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'unit': unit,
        'rate': rate,
        'icon': icon,
      };

  factory RecycleMaterial.fromMap(String id, Map<String, dynamic> m) {
    final rateNum = (m['rate'] ?? 0) as num;
    return RecycleMaterial(
      id: id,
      name: m['name'] ?? '',
      unit: m['unit'] ?? 'kg',
      rate: rateNum.toDouble(),
      icon: m['icon'] ?? 'recycling',
    );
  }
}
