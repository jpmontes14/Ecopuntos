import 'package:cloud_firestore/cloud_firestore.dart';

class RecycleRepository {
  final _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> streamMaterials({int limit = 100}) {
    return _db.collection('materials').orderBy('name').limit(limit).snapshots();
  }

  Future<void> seedMaterialsIfEmpty(List<Map<String, dynamic>> seeds) async {
    final col = _db.collection('materials');
    final snap = await col.limit(1).get();
    if (snap.docs.isEmpty) {
      final batch = _db.batch();
      for (final m in seeds) {
        final doc = col.doc();
        batch.set(doc, m);
      }
      await batch.commit();
    }
  }

  Future<void> seedUserPointsIfAbsent(String userId, int points) async {
    final ref = _db.collection('users').doc(userId);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({'points': points});
    }
  }

  Future<int> getUserPoints(String userId) async {
    final ref = _db.collection('users').doc(userId);
    final snap = await ref.get();
    if (!snap.exists) return 0;
    final data = snap.data() as Map<String, dynamic>?;
    return ((data?['points'] ?? 0) as num).toInt();
  }

  Future<int> registerRecycle({
    required String userId,
    required String materialId,
    required double quantity,
    required String pointId,
    required String pointName,
    required double pointLat,
    required double pointLng,
  }) async {
    final userRef = _db.collection('users').doc(userId);
    final materialRef = _db.collection('materials').doc(materialId);
    final recycleRef = _db.collection('recycles').doc();

    return _db.runTransaction<int>((tx) async {
      final userSnap = await tx.get(userRef);
      int points = 0;
      if (userSnap.exists) {
        final data = userSnap.data() as Map<String, dynamic>?;
        points = ((data?['points'] ?? 0) as num).toInt();
      } else {
        tx.set(userRef, {'points': 0});
        points = 0;
      }

      final matSnap = await tx.get(materialRef);
      if (!matSnap.exists) {
        throw Exception('Material no encontrado');
      }
      final m = matSnap.data()!;
      final rate = ((m['rate'] ?? 0) as num).toDouble();
      final unit = (m['unit'] ?? 'kg') as String;
      final name = (m['name'] ?? '') as String;

      final awarded = (rate * quantity).round();
      // No sumamos puntos aún: queda PENDIENTE para aprobación del administrador.
      final newPoints = points; // retornamos los puntos actuales sin cambio
      tx.set(recycleRef, {
        'userId': userId,
        'materialId': materialId,
        'materialName': name,
        'quantity': quantity,
        'unit': unit,
        'rate': rate,
        'pointsAwarded': awarded,
        'pointId': pointId,
        'pointName': pointName,
        'pointLat': pointLat,
        'pointLng': pointLng,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'pending', // pending | approved | rejected
      });

      return newPoints;
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamUserRecycles(
      {required String userId, int limit = 50}) {
    return _db
        .collection('recycles')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamUserRecyclesApproved(
      {required String userId, int limit = 50}) {
    return _db
        .collection('recycles')
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: 'approved')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamPendingRecycles(
      {int limit = 100}) {
    return _db
        .collection('recycles')
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  Future<void> approveRecycle({
    required String recycleId,
    required String adminId,
  }) async {
    final recycleRef = _db.collection('recycles').doc(recycleId);
    await _db.runTransaction((tx) async {
      final rSnap = await tx.get(recycleRef);
      if (!rSnap.exists) return;
      final r = rSnap.data() as Map<String, dynamic>;
      if ((r['status'] ?? 'pending') != 'pending') return;
      final userId = r['userId'] as String;
      final pts = ((r['pointsAwarded'] ?? 0) as num).toInt();
      final userRef = _db.collection('users').doc(userId);
      final userSnap = await tx.get(userRef);
      int current = 0;
      if (userSnap.exists) {
        final data = userSnap.data() as Map<String, dynamic>?;
        current = ((data?['points'] ?? 0) as num).toInt();
      }
      final newPoints = current + pts;
      tx.update(userRef, {'points': newPoints});
      tx.update(recycleRef, {
        'status': 'approved',
        'approvedAt': FieldValue.serverTimestamp(),
        'approvedBy': adminId,
      });
    });
  }

  Future<void> rejectRecycle({
    required String recycleId,
    required String adminId,
    String? reason,
  }) async {
    final recycleRef = _db.collection('recycles').doc(recycleId);
    await _db.runTransaction((tx) async {
      final rSnap = await tx.get(recycleRef);
      if (!rSnap.exists) return;
      final r = rSnap.data() as Map<String, dynamic>;
      if ((r['status'] ?? 'pending') != 'pending') return;
      tx.update(recycleRef, {
        'status': 'rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectedBy': adminId,
        if (reason != null) 'rejectReason': reason,
      });
    });
  }
}
