import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/recycle_repository.dart';
import 'services/reward_repository.dart';
import 'dart:convert';
import 'dart:async';

class PerfilPage extends StatefulWidget {
  const PerfilPage({super.key});

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  final _auth = FirebaseAuth.instance;
  final _repo = RecycleRepository();
  final _rewardRepo = RewardRepository();
  bool _isAdmin = false;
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
          .listen((snap) {
        final isAdmin = (snap.data()?['isAdmin'] ?? false) as bool;
        if (mounted) setState(() => _isAdmin = isAdmin);
      });
    }
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  Future<void> _editName() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final controller = TextEditingController(text: user.displayName ?? '');
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar nombre'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Nombre', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    if (newName == null || newName.isEmpty) return;
    await user.updateDisplayName(newName);
    // opcional: guardar en users
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
      {'displayName': newName},
      SetOptions(merge: true),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openHistory() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final color = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Text('Historial de reciclaje'),
              const Divider(),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _repo.streamUserRecycles(userId: uid, limit: 100),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(child: Text('Error: ${snap.error}'));
                    }
                    final docs = snap.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return const Center(child: Text('Aún no tienes registros'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final m = docs[i].data();
                        final name = (m['materialName'] ?? '') as String;
                        final qty = ((m['quantity'] ?? 0) as num).toDouble();
                        final unit = (m['unit'] ?? '') as String;
                        final pts = ((m['pointsAwarded'] ?? 0) as num).toInt();
                        final ts = m['createdAt'];
                        final status = (m['status'] ?? 'pending') as String;
                        DateTime? createdAt;
                        if (ts is Timestamp) createdAt = ts.toDate();
                        Color chipColor;
                        String chipText;
                        switch (status) {
                          case 'approved':
                            chipColor = Colors.green;
                            chipText = 'Aprobado';
                            break;
                          case 'rejected':
                            chipColor = Colors.red;
                            chipText = 'Rechazado';
                            break;
                          default:
                            chipColor = Colors.orange;
                            chipText = 'Pendiente';
                        }
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: color.secondaryContainer,
                              child: const Icon(Icons.recycling),
                            ),
                            title: Text(name),
                            subtitle: Text('${qty.toStringAsFixed(2)} $unit • +$pts pts'),
                            trailing: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (createdAt != null)
                                    Text(
                                      '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  const SizedBox(height: 4),
                                  Chip(
                                    label: Text(chipText, style: const TextStyle(fontSize: 11)),
                                    backgroundColor: chipColor.withOpacity(0.15),
                                    labelPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openCoupons() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final color = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Text('Cupones'),
              const Divider(),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _rewardRepo.streamUserCoupons(userId: uid, limit: 100),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(child: Text('Error: ${snap.error}'));
                    }
                    final docs = snap.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return const Center(child: Text('Aún no tienes cupones'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final m = docs[i].data();
                        final title = (m['rewardTitle'] ?? 'Premio') as String;
                        final desc = (m['rewardDescription'] ?? '') as String;
                        final iconName = (m['rewardIcon'] ?? 'card_giftcard') as String;
                        final imgB64 = (m['rewardImageBase64'] ?? '') as String;
                        final code = (m['code'] ?? '') as String;
                        final status = (m['status'] ?? 'active') as String;

                        IconData icon;
                        switch (iconName) {
                          case 'local_cafe':
                            icon = Icons.local_cafe; break;
                          case 'shopping_bag':
                            icon = Icons.shopping_bag; break;
                          case 'water_drop':
                            icon = Icons.water_drop; break;
                          case 'local_grocery_store':
                            icon = Icons.local_grocery_store; break;
                          case 'park':
                            icon = Icons.park; break;
                          default:
                            icon = Icons.card_giftcard;
                        }
                        final hasImg = imgB64.isNotEmpty;
                        Color chipColor = status == 'used' ? Colors.grey : Colors.green;
                        String chipText = status == 'used' ? 'Usado' : 'Activo';

                        return Card(
                          child: ListTile(
                            leading: hasImg
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      base64Decode(imgB64),
                                      width: 56,
                                      height: 56,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : CircleAvatar(
                                    backgroundColor: color.secondaryContainer,
                                    child: Icon(icon, color: color.onSecondaryContainer),
                                  ),
                            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(desc.isEmpty ? 'Cupón' : desc),
                            trailing: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Chip(
                                    label: Text(chipText, style: const TextStyle(fontSize: 11)),
                                    backgroundColor: chipColor.withOpacity(0.15),
                                    labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('Código: $code', style: const TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openAdminApprovals() async {
    final adminId = _auth.currentUser?.uid;
    if (adminId == null) return;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final color = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Text('Aprobaciones pendientes'),
              const Divider(),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _repo.streamPendingRecycles(limit: 100),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(child: Text('Error: ${snap.error}'));
                    }
                    final docs = snap.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return const Center(child: Text('No hay pendientes'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final d = docs[i];
                        final m = d.data();
                        final userId = (m['userId'] ?? '') as String;
                        final name = (m['materialName'] ?? '') as String;
                        final qty = ((m['quantity'] ?? 0) as num).toDouble();
                        final unit = (m['unit'] ?? '') as String;
                        final pts = ((m['pointsAwarded'] ?? 0) as num).toInt();
                        final pointName = (m['pointName'] ?? '') as String;
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: color.secondaryContainer,
                              child: const Icon(Icons.person_outline),
                            ),
                            title: Text('$name • +$pts pts'),
                            subtitle: Text('Cantidad: ${qty.toStringAsFixed(2)} $unit\nPunto: $pointName\nUsuario: ${userId.substring(0, userId.length > 6 ? 6 : userId.length)}...'),
                            isThreeLine: true,
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed: () async {
                                        await _repo.approveRecycle(recycleId: d.id, adminId: adminId);
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Aprobado')),
                                          );
                                        }
                                      },
                                      child: const Text('Aprobar'),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton(
                                      onPressed: () async {
                                        final reasonCtrl = TextEditingController();
                                        final reason = await showDialog<String>(
                                          context: context,
                                          builder: (ctx2) => AlertDialog(
                                            title: const Text('Rechazar registro'),
                                            content: TextField(
                                              controller: reasonCtrl,
                                              decoration: const InputDecoration(hintText: 'Motivo (opcional)'),
                                            ),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.pop(ctx2), child: const Text('Cancelar')),
                                              FilledButton(onPressed: () => Navigator.pop(ctx2, reasonCtrl.text.trim()), child: const Text('Rechazar')),
                                            ],
                                          ),
                                        );
                                        await _repo.rejectRecycle(recycleId: d.id, adminId: adminId, reason: reason?.isEmpty == true ? null : reason);
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Rechazado')),
                                          );
                                        }
                                      },
                                      child: const Text('Rechazar'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _logout() async {
    await _auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/auth', (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final uid = user.uid;
    final color = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: _logout,
          )
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
            builder: (context, snap) {
              final points = ((snap.data?.data()?['points'] ?? 0) as num?)?.toInt() ?? 0;
              return _buildHeader(color, user, points);
            },
          ),
          const SizedBox(height: 12),
          Text('Acciones', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Ver historial de reciclaje'),
              subtitle: const Text('Mira tus registros y su estado'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _openHistory,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.card_giftcard),
              title: const Text('Cupones'),
              subtitle: const Text('Premios canjeados disponibles'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _openCoupons,
            ),
          ),
          if (_isAdmin) ...[
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified_user),
                title: const Text('Aprobar reciclajes (admin)'),
                subtitle: const Text('Revisa pendientes y aprueba/rechaza'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openAdminApprovals,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(ColorScheme color, User user, int points) {
    final displayName = user.displayName ?? (user.email?.split('@').first ?? 'Usuario');
    final email = user.email ?? '';
    final photoUrl = user.photoURL;
    return Card(
      color: color.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: Colors.green.shade100,
              backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
              child: photoUrl == null
                  ? const Icon(Icons.eco, color: Colors.green)
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(displayName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(email),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        label: Text('$points pts'),
                        avatar: const Icon(Icons.monetization_on, size: 18),
                        backgroundColor: color.secondaryContainer,
                        side: BorderSide.none,
                      ),
                      TextButton.icon(
                        onPressed: _editName,
                        icon: const Icon(Icons.edit),
                        label: const Text('Editar nombre'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
