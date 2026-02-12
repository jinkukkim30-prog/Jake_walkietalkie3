import 'package:cloud_firestore/cloud_firestore.dart';

class SignalingService {
  final FirebaseFirestore _db;
  SignalingService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> callRef(String callId) => _db.collection('calls').doc(callId);

  CollectionReference<Map<String, dynamic>> signalsRef(String callId) => callRef(callId).collection('signals');

  /// Create call doc if absent (no-op if exists). 
  /// Note: Firestore rules should allow CREATE for participants.
  Future<void> createCallDocIfAbsent({
    required String callId,
    required List<String> participants,
    required String type, // 'direct'|'group'
    required String createdBy,
    String? groupId,
  }) async {
    final ref = callRef(callId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.exists) return;

      tx.set(ref, {
        'callId': callId,
        'type': type,
        'participants': participants,
        'createdBy': createdBy,
        'groupId': groupId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> callDocStream(String callId) {
    return callRef(callId).snapshots();
  }

  Future<void> sendSignal({
    required String callId,
    required String fromUid,
    required String toUid,
    required String type, // offer|answer|ice
    Map<String, dynamic>? payload,
  }) async {
    await signalsRef(callId).add({
      'fromUid': fromUid,
      'toUid': toUid,
      'type': type,
      'payload': payload ?? {},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> incomingSignals({
    required String callId,
    required String toUid,
  }) {
    return signalsRef(callId)
        .where('toUid', isEqualTo: toUid)
        .orderBy('createdAt')
        .snapshots();
  }

  Future<void> deleteSignal({
    required String callId,
    required String signalDocId,
  }) async {
    await signalsRef(callId).doc(signalDocId).delete();
  }
}

/// Deterministic callId for direct call
String directCallId(String uidA, String uidB) {
  final pair = [uidA, uidB]..sort();
  return 'direct_${pair[0]}_${pair[1]}';
}
