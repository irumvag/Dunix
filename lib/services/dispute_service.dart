import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/dispute_model.dart';

// ── Abstract interface ─────────────────────────────────────────────────────────
abstract class DisputeService {
  Future<void> submitDispute(DisputeModel dispute);
  Future<List<DisputeModel>> getAllDisputes();
  Future<List<DisputeModel>> getDisputesForPurchase(String purchaseId);
  Future<void> resolveDispute(
    String disputeId,
    DisputeStatus status,
    String? adminNote,
  );
  Future<void> flagOwner(String ownerId);
}

// ── Firebase ───────────────────────────────────────────────────────────────────
class FirebaseDisputeService implements DisputeService {
  static final _db = FirebaseFirestore.instance;
  static const _col = 'disputes';

  @override
  Future<void> submitDispute(DisputeModel dispute) async {
    final data = dispute.toJson();
    if ((data['ownerId'] as String?)?.isEmpty ?? true) {
      final restaurantSnap =
          await _db.collection('restaurants').doc(dispute.restaurantId).get();
      final ownerId = restaurantSnap.data()?['ownerId'] as String?;
      if (ownerId == null || ownerId.isEmpty) {
        throw Exception('Cannot file dispute: restaurant has no owner.');
      }
      data['ownerId'] = ownerId;
    }
    await _db.collection(_col).doc(dispute.id).set(data);
  }

  @override
  Future<List<DisputeModel>> getAllDisputes() async {
    final snap = await _db
        .collection(_col)
        .orderBy('createdAt', descending: true)
        .get();
    return snap.docs
        .map((d) => DisputeModel.fromJson({'id': d.id, ...d.data()}))
        .toList();
  }

  @override
  Future<List<DisputeModel>> getDisputesForPurchase(String purchaseId) async {
    final snap = await _db
        .collection(_col)
        .where('purchaseId', isEqualTo: purchaseId)
        .get();
    return snap.docs
        .map((d) => DisputeModel.fromJson({'id': d.id, ...d.data()}))
        .toList();
  }

  @override
  Future<void> resolveDispute(
    String disputeId,
    DisputeStatus status,
    String? adminNote,
  ) async {
    final data = <String, dynamic>{
      'status': status.name,
      'resolvedAt': DateTime.now().toIso8601String(),
    };
    if (adminNote != null && adminNote.isNotEmpty) data['adminNote'] = adminNote;
    await _db.collection(_col).doc(disputeId).update(data);
  }

  @override
  Future<void> flagOwner(String ownerId) async {
    await _db.collection('users').doc(ownerId).update({'flagged': true});
  }
}

// ── Factory ────────────────────────────────────────────────────────────────────
DisputeService buildDisputeService() => FirebaseDisputeService();
