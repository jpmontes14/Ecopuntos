import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'models/reward.dart' as model;
import 'services/reward_repository.dart';

class RecompensasPage extends StatefulWidget {
  const RecompensasPage({super.key});

  @override
  State<RecompensasPage> createState() => _RecompensasPageState();
}

class _RecompensasPageState extends State<RecompensasPage> {
  final _repo = RewardRepository();
  final _auth = FirebaseAuth.instance;
  int _puntos = 0;
  bool _cargado = false;
  bool _isAdmin = false;
  bool _seeded = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;

  @override
  void initState() {
    super.initState();
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      _userSub = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots()
          .listen((snap) async {
        final isAdmin = (snap.data()?['isAdmin'] ?? false) as bool;
        if (mounted) setState(() => _isAdmin = isAdmin);
        if (isAdmin && !_seeded) {
          _seeded = true;
          try {
            await _repo.seedDefaultRewardsIfEmpty();
          } catch (_) {}
        }
      });
    }
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cargado) {
      final args = ModalRoute.of(context)?.settings.arguments;
      final seed = args is int ? args : 0;
      // Garantiza documento de usuario con puntos iniciales (si no existía)
      final uid = _auth.currentUser?.uid;
      if (uid == null) return; // el AuthGate debería evitar esto
      _repo.seedUserPointsIfAbsent(uid, seed).then((_) async {
        final pts = await _repo.getUserPoints(uid);
        if (mounted) setState(() => _puntos = pts);
      });
      _cargado = true;
    }
  }

  Future<void> _canjear(model.Reward r) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null) return;
      final newPoints =
          await _repo.redeemReward(userId: uid, rewardId: r.id, cost: r.cost);
      if (!mounted) return;
      setState(() => _puntos = newPoints);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Canjeado: ${r.title}')));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Puntos insuficientes')));
    }
  }

  IconData _iconFrom(String name) {
    switch (name) {
      case 'cafe':
      case 'local_cafe':
        return Icons.local_cafe;
      case 'bag':
      case 'shopping_bag':
        return Icons.shopping_bag;
      case 'park':
        return Icons.park;
      case 'grocery':
      case 'local_grocery_store':
        return Icons.local_grocery_store;
      case 'bottle':
      case 'water_drop':
        return Icons.water_drop;
      default:
        return Icons.card_giftcard;
    }
  }

  Future<String?> _pickAndCompressImage(StateSetter setStateDialog) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    // Redimensionar y comprimir usando package:image
    final decoded = img.decodeImage(bytes);
    List<int> finalBytes;
    if (decoded != null) {
      final resized = img.copyResize(decoded, width: 600);
      finalBytes = img.encodeJpg(resized, quality: 75);
    } else {
      finalBytes = bytes;
    }

    final b64 = base64Encode(finalBytes);
    if (b64.length > 1000000) {
      // ~1MB, límite de un campo en Firestore
      setStateDialog(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'La imagen es muy pesada. Elige una foto más pequeña o recórtala.'),
          ),
        );
      }
      return null;
    }
    return b64;
  }

  Future<void> _addReward() async {
    if (!_isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Solo administradores pueden añadir premios')),
      );
      return;
    }
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final iconCtrl = TextEditingController(text: 'card_giftcard');
    String? imageB64;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return AlertDialog(
              title: const Text('Nuevo premio'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Título'),
                    ),
                    TextField(
                      controller: descCtrl,
                      decoration: const InputDecoration(labelText: 'Descripción'),
                    ),
                    TextField(
                      controller: costCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Costo (pts)'),
                    ),
                    TextField(
                      controller: iconCtrl,
                      decoration: const InputDecoration(labelText: 'Icono (e.g. local_cafe)'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () async {
                            final b64 = await _pickAndCompressImage(setStateDialog);
                            if (b64 != null) {
                              setStateDialog(() {
                                imageB64 = b64;
                              });
                            }
                          },
                          icon: const Icon(Icons.image),
                          label: const Text('Seleccionar imagen'),
                        ),
                        const SizedBox(width: 12),
                        if (imageB64 != null) const Text('Imagen seleccionada'),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    final desc = descCtrl.text.trim();
                    final cost = int.tryParse(costCtrl.text.trim()) ?? 0;
                    final icon = iconCtrl.text.trim().isEmpty
                        ? 'card_giftcard'
                        : iconCtrl.text.trim();
                    if (title.isEmpty || cost <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Ingresa título y costo válido')),
                      );
                      return;
                    }
                    try {
                      await _repo.addReward(
                        title: title,
                        description: desc,
                        cost: cost,
                        icon: icon,
                        imageBase64: imageB64,
                      );
                      if (!mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Premio agregado')),
                      );
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: $e')),
                      );
                    }
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteReward(String rewardId) async {
    if (!_isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Solo administradores pueden eliminar premios')),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar premio'),
        content: const Text('¿Deseas eliminar este premio?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await _repo.deleteReward(rewardId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Premio eliminado')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recompensas'),
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'Añadir premio',
              icon: const Icon(Icons.add),
              onPressed: _addReward,
            ),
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, _puntos),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _repo.streamRewards(limit: 100),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          final docs = snap.data?.docs ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: color.primaryContainer,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.emoji_events, size: 40),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Canjea tus EcoPuntos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                            SizedBox(height: 4),
                            Text('Elige una recompensa sostenible y canjéala con tus puntos.'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (docs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No hay recompensas disponibles')),
                )
              else
                ...docs.map((d) {
                  final m = d.data();
                  final r = model.Reward.fromMap(d.id, m);
                  final icon = _iconFrom(r.icon);
                  final canRedeem = _puntos >= r.cost;
                  final hasImg = (r.imageBase64 != null && r.imageBase64!.isNotEmpty);
                  return Card(
                    elevation: 1,
                    child: ListTile(
                      isThreeLine: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: hasImg
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                base64Decode(r.imageBase64!),
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                              ),
                            )
                          : CircleAvatar(
                              backgroundColor: color.secondaryContainer,
                              child: Icon(icon, color: color.onSecondaryContainer),
                            ),
                      title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(r.description),
                      trailing: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${r.cost} pts', style: TextStyle(color: color.primary, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    minimumSize: const Size(0, 32),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: canRedeem ? () => _canjear(r) : null,
                                  child: const Text('Canjear'),
                                ),
                                if (_isAdmin) ...[
                                  const SizedBox(width: 8),
                                  IconButton(
                                    tooltip: 'Eliminar',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => _deleteReward(r.id),
                                  ),
                                ]
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
