import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/recycle_point.dart';

class RecyclePointRepository {
  final _db = FirebaseFirestore.instance;

  // Puntos aprobados para usuarios generales
  Stream<List<RecyclePoint>> streamApprovedPoints({int limit = 500}) {
    return _db
        .collection('recycle_points')
        .where('approved', isEqualTo: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs
            .map((d) => RecyclePoint.fromMap(d.id, d.data()))
            .toList());
  }

  // Para admin: ver todos (aprobados y pendientes)
  Stream<List<RecyclePoint>> streamAllPoints({int limit = 1000}) {
    return _db
        .collection('recycle_points')
        .limit(limit)
        .snapshots()
        .map((s) => s.docs
            .map((d) => RecyclePoint.fromMap(d.id, d.data()))
            .toList());
  }

  Future<String> addPoint({
    required String name,
    required String description,
    required String type,
    required double lat,
    required double lng,
    required bool approved,
    required String createdBy,
  }) async {
    final ref = await _db.collection('recycle_points').add({
      'name': name,
      'description': description,
      'type': type,
      'lat': lat,
      'lng': lng,
      'approved': approved,
      'createdBy': createdBy,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> approvePoint(String pointId) async {
    await _db
        .collection('recycle_points')
        .doc(pointId)
        .set({'approved': true}, SetOptions(merge: true));
  }

  Future<void> deletePoint(String pointId) async {
    await _db.collection('recycle_points').doc(pointId).delete();
  }
}
