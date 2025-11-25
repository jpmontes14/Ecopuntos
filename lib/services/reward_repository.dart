import 'package:cloud_firestore/cloud_firestore.dart';

class RewardRepository {
  final _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> streamRewards({int limit = 100}) {
    return _db
        .collection('rewards')
        .orderBy('cost')
        .limit(limit)
        .snapshots();
  }

  Future<int> redeemReward({
    required String userId,
    required String rewardId,
    required int cost,
  }) async {
    final userRef = _db.collection('users').doc(userId);
    final redemptionRef = _db.collection('redemptions').doc();
    final rewardRef = _db.collection('rewards').doc(rewardId);

    return _db.runTransaction<int>((tx) async {
      final userSnap = await tx.get(userRef);
      int points = 0;
      if (userSnap.exists) {
        final data = userSnap.data() as Map<String, dynamic>?;
        points = ((data?['points'] ?? 0) as num).toInt();
      } else {
        // Si no existe, lo creamos con 0 puntos
        tx.set(userRef, {'points': 0});
        points = 0;
      }

      if (points < cost) {
        throw Exception('Puntos insuficientes');
      }

      // Leer detalles del premio para guardarlos en el cupón
      String? title;
      String? description;
      String? icon;
      String? imageBase64;
      final rewardSnap = await tx.get(rewardRef);
      if (rewardSnap.exists) {
        final r = rewardSnap.data() as Map<String, dynamic>;
        title = r['title'] as String?;
        description = r['description'] as String?;
        icon = r['icon'] as String?;
        imageBase64 = r['imageBase64'] as String?;
      }

      final newPoints = points - cost;
      tx.update(userRef, {'points': newPoints});
      tx.set(redemptionRef, {
        'userId': userId,
        'rewardId': rewardId,
        'cost': cost,
        'createdAt': FieldValue.serverTimestamp(),
        // Datos del cupón
        'rewardTitle': title,
        'rewardDescription': description,
        'rewardIcon': icon,
        'rewardImageBase64': imageBase64,
        'status': 'active', // active | used | expired
        'code': redemptionRef.id.substring(0, 8).toUpperCase(),
      });

      return newPoints;
    });
  }

  Future<int> getUserPoints(String userId) async {
    final ref = _db.collection('users').doc(userId);
    final snap = await ref.get();
    if (!snap.exists) return 0;
    final data = snap.data() as Map<String, dynamic>?;
    return ((data?['points'] ?? 0) as num).toInt();
  }

  Future<void> seedUserPointsIfAbsent(String userId, int points) async {
    final ref = _db.collection('users').doc(userId);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({'points': points});
    }
  }

  Future<String> addReward({
    required String title,
    required String description,
    required int cost,
    required String icon,
    String? imageBase64,
  }) async {
    final ref = await _db.collection('rewards').add({
      'title': title,
      'description': description,
      'cost': cost,
      'icon': icon,
      'imageBase64': imageBase64,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> deleteReward(String rewardId) async {
    await _db.collection('rewards').doc(rewardId).delete();
  }

  Future<void> seedDefaultRewardsIfEmpty() async {
    final col = _db.collection('rewards');
    final snap = await col.limit(1).get();
    if (snap.docs.isNotEmpty) return;
    final batch = _db.batch();
    final defaults = [
      {
        'title': 'Descuento en café',
        'description': '10% en cafetería aliada',
        'cost': 200,
        'icon': 'local_cafe',
        'imageBase64': null,
      },
      {
        'title': 'Bolsa reutilizable',
        'description': 'Tela reciclada',
        'cost': 350,
        'icon': 'shopping_bag',
        'imageBase64': null,
      },
      {
        'title': 'Botella térmica',
        'description': 'Acero reutilizable',
        'cost': 800,
        'icon': 'water_drop',
        'imageBase64': null,
      },
    ];
    for (final r in defaults) {
      final doc = col.doc();
      batch.set(doc, {
        ...r,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamUserCoupons({
    required String userId,
    int limit = 100,
  }) {
    return _db
        .collection('redemptions')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }
}
