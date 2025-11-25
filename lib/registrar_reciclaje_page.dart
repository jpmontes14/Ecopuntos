import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'models/recycle_material.dart';
import 'services/recycle_repository.dart';
import 'models/recycle_point.dart';
import 'services/recycle_point_repository.dart';

class RegistrarReciclajePage extends StatefulWidget {
  const RegistrarReciclajePage({super.key});

  @override
  State<RegistrarReciclajePage> createState() => _RegistrarReciclajePageState();
}

class _RegistrarReciclajePageState extends State<RegistrarReciclajePage> {
  final _repo = RecycleRepository();
  final _auth = FirebaseAuth.instance;
  final _pointsRepo = RecyclePointRepository();
  bool _loaded = false;
  int _puntos = 0;
  RecyclePoint? _selectedPoint;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    final seed = args is int ? args : 0;
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    _repo.seedUserPointsIfAbsent(uid, seed).then((_) async {
      final pts = await _repo.getUserPoints(uid);
      if (mounted) setState(() => _puntos = pts);
    });
    _loaded = true;
  }

  IconData _iconFrom(String name) {
    switch (name) {
      case 'recycling':
        return Icons.recycling;
      case 'wine_bar':
        return Icons.wine_bar;
      case 'description':
        return Icons.description;
      case 'auto_awesome':
        return Icons.auto_awesome;
      case 'inventory_2':
        return Icons.inventory_2;
      case 'devices_other':
        return Icons.devices_other;
      default:
        return Icons.recycling;
    }
  }

  Future<void> _registrar(RecycleMaterial m) async {
    if (_selectedPoint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona un punto de reciclaje')),
      );
      return;
    }
    final quantity = await _askQuantity(context, m);
    if (quantity == null || quantity <= 0) return;
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) return;
      final newPoints = await _repo.registerRecycle(
        userId: uid,
        materialId: m.id,
        quantity: quantity,
        pointId: _selectedPoint!.id,
        pointName: _selectedPoint!.name,
        pointLat: _selectedPoint!.lat,
        pointLng: _selectedPoint!.lng,
      );
      if (!mounted) return;
      setState(() => _puntos = newPoints);
      final awarded = (m.rate * quantity).round();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Registro enviado para aprobación en ${_selectedPoint!.name}: ${quantity.toStringAsFixed(2)} ${m.unit} de ${m.name}. Si se aprueba: +$awarded pts',
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No se pudo registrar')));
    }
  }

  Future<void> _choosePoint() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return StreamBuilder<List<RecyclePoint>>(
          stream: _pointsRepo.streamApprovedPoints(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final points = snap.data ?? [];
            if (points.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No hay puntos de reciclaje aprobados')),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(8),
              itemCount: points.length,
              separatorBuilder: (_, __) => const Divider(height: 0),
              itemBuilder: (context, i) {
                final p = points[i];
                return ListTile(
                  leading: const Icon(Icons.recycling, color: Colors.green),
                  title: Text(p.name),
                  subtitle: Text(p.description.isEmpty ? 'Sin descripción' : p.description),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    setState(() => _selectedPoint = p);
                    Navigator.pop(context);
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registrar reciclaje'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, _puntos),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text('$_puntos'),
              avatar: const Icon(Icons.monetization_on, size: 18),
              backgroundColor: color.secondaryContainer,
              side: BorderSide.none,
            ),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _repo.streamMaterials(limit: 100),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock, color: Colors.orange),
                    const SizedBox(height: 8),
                    Text('Error: ${snap.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    const Text('Verifica las reglas de Firestore: la colección "materials" debe permitir lectura pública.', textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text('Sin materiales disponibles'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.place, color: Colors.green),
                  title: Text(_selectedPoint?.name ?? 'Selecciona punto de reciclaje'),
                  subtitle: Text(_selectedPoint?.description.isNotEmpty == true
                      ? _selectedPoint!.description
                      : 'Elige el punto donde realizarás el reciclaje'),
                  trailing: FilledButton(
                    onPressed: _choosePoint,
                    child: const Text('Elegir'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Materiales', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ...docs.map((d) {
                final m = RecycleMaterial.fromMap(d.id, d.data());
                final icon = _iconFrom(m.icon);
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.secondaryContainer,
                      child: Icon(icon, color: color.onSecondaryContainer),
                    ),
                    title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${m.rate.toStringAsFixed(0)} pts / ${m.unit}'),
                    trailing: ElevatedButton(
                      onPressed: () => _registrar(m),
                      child: const Text('Agregar'),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

Future<double?> _askQuantity(BuildContext context, RecycleMaterial m) async {
  final controller = TextEditingController();
  return showDialog<double>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        title: Text('Cantidad de ${m.name}'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(hintText: 'Ingresa cantidad en ${m.unit}'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(controller.text.replaceAll(',', '.'));
              if (v == null || v <= 0) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Cantidad inválida')));
                return;
              }
              Navigator.pop(ctx, v);
            },
            child: const Text('Registrar'),
          ),
        ],
      );
    },
  );
}
