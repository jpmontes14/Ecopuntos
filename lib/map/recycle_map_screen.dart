// lib/map/recycle_map_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/recycle_point.dart';
import '../services/recycle_point_repository.dart';

class RecycleMapScreen extends StatefulWidget {
  const RecycleMapScreen({super.key});

  @override
  State<RecycleMapScreen> createState() => _RecycleMapScreenState();
}

class _RecycleMapScreenState extends State<RecycleMapScreen> {
  final _repo = RecyclePointRepository();
  final _auth = FirebaseAuth.instance;
  final _mapCtrl = MapController();

  // Centro por defecto (Medellín)
  final LatLng _fallbackCenter = const LatLng(6.25184, -75.56359);

  bool _mapReady = false;
  bool _isAdmin = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  
  void _zoomIn() {
    final c = _mapCtrl.camera.center;
    final z = _mapCtrl.camera.zoom;
    _mapCtrl.move(c, z + 1);
  }

  void _zoomOut() {
    final c = _mapCtrl.camera.center;
    final z = _mapCtrl.camera.zoom;
    _mapCtrl.move(c, z - 1);
  }

  @override
  void initState() {
    super.initState();
    _ensureLocationPermission();
    _listenUserRole();
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  Future<void> _ensureLocationPermission() async {
    geo.LocationPermission perm = await geo.Geolocator.checkPermission();
    if (perm == geo.LocationPermission.denied ||
        perm == geo.LocationPermission.deniedForever) {
      await geo.Geolocator.requestPermission();
    }
  }

  void _listenUserRole() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    _userSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snap) {
      final isAdmin = (snap.data()?['isAdmin'] ?? false) as bool;
      if (mounted) setState(() => _isAdmin = isAdmin);
    });
  }

  void _onMapReady() {
    _mapReady = true;
    _centerOnUser();
  }

  Future<void> _centerOnUser() async {
    try {
      final pos = await geo.Geolocator.getCurrentPosition();
      _mapCtrl.move(LatLng(pos.latitude, pos.longitude), 15);
    } catch (_) {
      _mapCtrl.move(_fallbackCenter, 12);
    }
  }

  Future<void> _onLongPress(TapPosition tapPos, LatLng latlng) async {
    if (!_isAdmin) return;
    await _showAddPointDialog(latlng);
  }

  Future<void> _showAddPointDialog(LatLng at) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    bool approveNow = true; // el admin puede aprobar al crear

    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setInner) {
          return AlertDialog(
            title: const Text('Nuevo punto de reciclaje'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del punto',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Descripción',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.notes_outlined),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Aprobar de inmediato'),
                    subtitle: const Text('Visible para todos los usuarios'),
                    value: approveNow,
                    onChanged: (v) => setInner(() => approveNow = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar'),
              ),
            ],
          );
        });
      },
    );

    if (res != true) return;

    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final name = nameCtrl.text.trim();
    final desc = descCtrl.text.trim();
    await _repo.addPoint(
      name: name.isEmpty ? 'Punto de reciclaje' : name,
      description: desc,
      type: 'punto',
      lat: at.latitude,
      lng: at.longitude,
      approved: approveNow,
      createdBy: uid,
    );
    if (mounted) {
      // Centra y hace zoom para que el usuario lo vea claramente
      _mapCtrl.move(at, 17);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Punto guardado y visible en el mapa')));
    }
  }

  void _onPointTap(RecyclePoint p) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    p.approved ? Icons.check_circle : Icons.hourglass_top,
                    color: p.approved ? Colors.green : Colors.orange,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p.name,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(p.description.isEmpty ? 'Sin descripción' : p.description),
              const SizedBox(height: 6),
              Text('Tipo: ${p.type}'),
              const SizedBox(height: 12),
              if (_isAdmin)
                Row(
                  children: [
                    if (!p.approved)
                      FilledButton.icon(
                        onPressed: () async {
                          await _repo.approvePoint(p.id);
                          if (mounted) Navigator.pop(ctx);
                        },
                        icon: const Icon(Icons.check),
                        label: const Text('Aprobar'),
                      ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await _repo.deletePoint(p.id);
                        if (mounted) Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Eliminar'),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openPointsList() async {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return StreamBuilder<List<RecyclePoint>>(
          stream: _isAdmin ? _repo.streamAllPoints() : _repo.streamApprovedPoints(),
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
                child: Center(child: Text('No hay puntos de reciclaje')), 
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(8),
              itemCount: points.length,
              separatorBuilder: (_, __) => const Divider(height: 0),
              itemBuilder: (context, i) {
                final p = points[i];
                return ListTile(
                  leading: Icon(p.approved ? Icons.recycling : Icons.pending,
                      color: p.approved ? Colors.green : Colors.orange),
                  title: Text(p.name),
                  subtitle: Text(p.description.isEmpty ? 'Sin descripción' : p.description),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(context);
                    _mapCtrl.move(LatLng(p.lat, p.lng), 17);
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
        title: const Text('Puntos de reciclaje'),
        actions: [
          IconButton(
            tooltip: 'Ver lista de puntos',
            icon: const Icon(Icons.list_alt),
            onPressed: _openPointsList,
          ),
          IconButton(
            tooltip: 'Centrar en mí',
            icon: const Icon(Icons.my_location),
            onPressed: _centerOnUser,
          ),
          if (_isAdmin)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(child: Text('Admin')),
            ),
        ],
      ),
      body: StreamBuilder<List<RecyclePoint>>(
        stream: _isAdmin
            ? _repo.streamAllPoints()
            : _repo.streamApprovedPoints(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          final points = snap.data ?? const <RecyclePoint>[];
          final markers = points
              .map((p) => Marker(
                    point: LatLng(p.lat, p.lng),
                    width: 40,
                    height: 40,
                    child: GestureDetector(
                      onTap: () => _onPointTap(p),
                      child: _MarkerBubble(
                        color: p.approved ? Colors.green : Colors.orange,
                        icon: p.approved ? Icons.recycling : Icons.pending,
                        label: null,
                      ),
                    ),
                  ))
              .toList();

          return FlutterMap(
            mapController: _mapCtrl,
            options: MapOptions(
              initialCenter: _fallbackCenter,
              initialZoom: 12,
              minZoom: 2,
              maxZoom: 19,
              onMapReady: _onMapReady,
              onLongPress: _onLongPress,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.ecopuntos2',
              ),
              MarkerLayer(markers: markers.map((m) => Marker(
                point: m.point,
                width: 52,
                height: 52,
                child: m.child,
              )).toList()),
            ],
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'zoom_in_btn',
            onPressed: _zoomIn,
            child: const Icon(Icons.add),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.small(
            heroTag: 'zoom_out_btn',
            onPressed: _zoomOut,
            child: const Icon(Icons.remove),
          ),
          if (_isAdmin) ...[
            const SizedBox(height: 8),
            FloatingActionButton.extended(
              heroTag: 'add_point_btn',
              icon: const Icon(Icons.add_location_alt),
              label: const Text('Añadir'),
              onPressed: () async {
                final center = _mapCtrl.camera.center;
                await _showAddPointDialog(center);
              },
            ),
          ]
        ],
      ),
    );
  }
}

class _MarkerBubble extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String? label;
  const _MarkerBubble({
    required this.color,
    required this.icon,
    this.label,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        if (label != null)
          Positioned(
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(label!, style: const TextStyle(color: Colors.white, fontSize: 10)),
            ),
          ),
      ],
    );
  }
}
