import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/dispute_model.dart';
import '../mock/mock_flag.dart';
import '../mock/mock_data.dart';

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

// ── Mock ───────────────────────────────────────────────────────────────────────
class MockDisputeService implements DisputeService {
  // In-memory store for dev / offline testing
  static final List<DisputeModel> _disputes = [];

  @override
  Future<void> submitDispute(DisputeModel dispute) async {
    await Future.delayed(const Duration(milliseconds: 400));
    _disputes.removeWhere((d) => d.id == dispute.id);
    _disputes.add(dispute);
  }

  @override
  Future<List<DisputeModel>> getAllDisputes() async {
    await Future.delayed(const Duration(milliseconds: 300));
    final list = List<DisputeModel>.from(_disputes);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<List<DisputeModel>> getDisputesForPurchase(String purchaseId) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return _disputes
        .where((d) => d.purchaseId == purchaseId)
        .toList();
  }

  @override
  Future<void> resolveDispute(
    String disputeId,
    DisputeStatus status,
    String? adminNote,
  ) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final idx = _disputes.indexWhere((d) => d.id == disputeId);
    if (idx != -1) {
      _disputes[idx] = _disputes[idx].copyWith(
        status: status,
        adminNote: adminNote,
        resolvedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<void> flagOwner(String ownerId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    // In mock: mark the user as flagged in MockData
    final idx = MockData.users.indexWhere((u) => u.id == ownerId);
    if (idx != -1) {
      MockData.users[idx] = MockData.users[idx].copyWith(flagged: true);
    }
  }
}

// ── Firebase ───────────────────────────────────────────────────────────────────
class FirebaseDisputeService implements DisputeService {
  static final _db = FirebaseFirestore.instance;
  static const _col = 'disputes';

  @override
  Future<void> submitDispute(DisputeModel dispute) async {
    await _db.collection(_col).doc(dispute.id).set(dispute.toJson());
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
DisputeService buildDisputeService() {
  if (useFirebase) return FirebaseDisputeService();
  return MockDisputeService();
}
