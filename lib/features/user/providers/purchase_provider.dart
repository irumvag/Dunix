import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/purchase_model.dart';
import '../../../services/purchase_service.dart';
import '../../../mock/mock_flag.dart';
import '../../auth/providers/auth_provider.dart';

final purchaseServiceProvider = Provider<PurchaseService>(
  (ref) => buildPurchaseService(),
);

class PurchaseNotifier
    extends StateNotifier<AsyncValue<List<PurchaseModel>>> {
  PurchaseNotifier(this._service, this._userId)
      : super(const AsyncLoading()) {
    if (_userId != null) load();
  }

  final PurchaseService _service;
  final String? _userId;

  Future<void> load() async {
    if (_userId == null) return;
    state = const AsyncLoading();
    try {
      final data = await _service.getUserPurchases(_userId);
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  void addPurchase(PurchaseModel p) {
    state.whenData((list) {
      state = AsyncData([p, ...list]);
    });
  }

  /// Called after codes are generated — patches the in-memory list so the UI
  /// updates immediately without a full reload.
  void updateCodes(String purchaseId, List<String> codes) {
    state.whenData((list) {
      state = AsyncData(list.map((p) {
        if (p.id == purchaseId) return p.copyWith(redemptionCodes: codes);
        return p;
      }).toList());
    });
  }

  /// Legacy single-code alias.
  @Deprecated('Use updateCodes instead.')
  void updateCode(String purchaseId, String code) =>
      updateCodes(purchaseId, [code]);
}

final purchaseProvider =
    StateNotifierProvider<PurchaseNotifier, AsyncValue<List<PurchaseModel>>>(
  (ref) {
    final userId = ref.watch(authProvider).state.user?.id;
    return PurchaseNotifier(ref.read(purchaseServiceProvider), userId);
  },
);

/// Real-time stream of customer purchases (used for payment-confirmation
/// notifications and owner-approval notifications).
final customerPurchaseStreamProvider =
    StreamProvider.autoDispose<List<PurchaseModel>>((ref) async* {
  if (useMock) {
    yield [];
    return;
  }

  final userId = ref.watch(authProvider).state.user?.id;
  if (userId == null || userId.isEmpty) {
    yield [];
    return;
  }

  yield* FirebaseFirestore.instance
      .collection('purchases')
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => PurchaseModel.fromJson({'id': d.id, ...d.data()}))
          .toList());
});

/// Real-time stream of the current user's Firestore doc.
/// Owners watch this for ownerStatus changes (approved / rejected).
final userDocStreamProvider = StreamProvider.autoDispose<Map<String, dynamic>?>((ref) async* {
  if (useMock) {
    yield null;
    return;
  }

  final userId = ref.watch(authProvider).state.user?.id;
  if (userId == null || userId.isEmpty) {
    yield null;
    return;
  }

  yield* FirebaseFirestore.instance
      .collection('users')
      .doc(userId)
      .snapshots()
      .map((snap) => snap.data());
});
