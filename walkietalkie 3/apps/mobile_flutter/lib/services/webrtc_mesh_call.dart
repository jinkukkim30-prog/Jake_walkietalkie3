import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../config/app_config.dart';
import 'signaling_service.dart';

typedef RemoteTrackHandler = void Function(String peerUid, MediaStreamTrack track);

class MeshWebRtcCall {
  final String callId;
  final String selfUid;
  final List<String> participants;
  final SignalingService signaling;

  MediaStream? _localStream;
  final Map<String, RTCPeerConnection> _pcs = {};
  StreamSubscription? _signalSub;

  MediaStreamTrack? _localAudioTrack;
  bool _transmitting = false;

  MeshWebRtcCall({
    required this.callId,
    required this.selfUid,
    required this.participants,
    SignalingService? signaling,
  }) : signaling = signaling ?? SignalingService();

  /// createCallDoc:
  /// - Firestore rules상 calls 문서는 CREATE만 허용하는 구성이 안전합니다.
  /// - 따라서 참가자 모두가 set(merge)로 업데이트하지 않도록, '리더' 한 명만 createCallDoc=true로 시작하세요.
  ///
  /// shouldOffer:
  /// - 어떤 피어에게 offer를 생성할지 결정합니다.
  /// - 그룹 Mesh는 기본적으로 uid 비교로 initiator를 정해 double-offer를 피합니다.
  Future<void> start({
    RemoteTrackHandler? onRemoteTrack,
    required bool createCallDoc,
    bool Function(String peerUid)? shouldOffer,
  }) async {
    // Prepare audio output
    await Helper.setSpeakerphoneOn(true);

    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });

    _localAudioTrack = _localStream!.getAudioTracks().isNotEmpty ? _localStream!.getAudioTracks().first : null;
    // Default muted and enable only while PTT.
    _setTrackEnabled(false);

    // Ensure call doc exists before any signaling writes (rules depend on it)
    if (createCallDoc) {
      await signaling.createCallDocIfAbsent(
        callId: callId,
        participants: participants,
        type: participants.length == 2 ? 'direct' : 'group',
        createdBy: selfUid,
      );
    } else {
      // Wait for leader/caller to create call doc
      await signaling
          .callDocStream(callId)
          .firstWhere((snap) => snap.exists)
          .timeout(const Duration(seconds: 12));
    }

    // Listen incoming signals
    _signalSub = signaling.incomingSignals(callId: callId, toUid: selfUid).listen((snap) async {
      for (final doc in snap.docs) {
        final data = doc.data();
        final fromUid = data['fromUid'] as String? ?? '';
        final type = data['type'] as String? ?? '';
        final payload = (data['payload'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};

        try {
          if (type == 'offer') {
            await _handleOffer(fromUid, payload, onRemoteTrack);
          } else if (type == 'answer') {
            await _handleAnswer(fromUid, payload);
          } else if (type == 'ice') {
            await _handleIce(fromUid, payload);
          }
        } finally {
          // best-effort cleanup to avoid growth
          await signaling.deleteSignal(callId: callId, signalDocId: doc.id);
        }
      }
    });

    // Create peer connections for each participant
    for (final peerUid in participants) {
      if (peerUid == selfUid) continue;
      await _ensurePeerConnection(peerUid, onRemoteTrack);
    }

    final offerDecider = shouldOffer ?? (String peerUid) => _isInitiator(selfUid, peerUid);

    // Initiate offers
    for (final peerUid in participants) {
      if (peerUid == selfUid) continue;
      if (offerDecider(peerUid)) {
        await _createAndSendOffer(peerUid);
      }
    }
  }

  bool _isInitiator(String a, String b) => a.compareTo(b) < 0;

  Future<void> _ensurePeerConnection(String peerUid, RemoteTrackHandler? onRemoteTrack) async {
    if (_pcs.containsKey(peerUid)) return;

    final pc = await createPeerConnection({
      'iceServers': AppConfig.iceServers,
      'sdpSemantics': 'unified-plan',
    });

    // Add local track
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }

    pc.onIceCandidate = (candidate) async {
      if (candidate.candidate == null) return;
      await signaling.sendSignal(
        callId: callId,
        fromUid: selfUid,
        toUid: peerUid,
        type: 'ice',
        payload: {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        },
      );
    };

    pc.onTrack = (event) {
      final track = event.track;
      if (track.kind == 'audio' && onRemoteTrack != null) {
        onRemoteTrack(peerUid, track);
      }
    };

    _pcs[peerUid] = pc;
  }

  Future<void> _createAndSendOffer(String peerUid) async {
    final pc = _pcs[peerUid];
    if (pc == null) return;

    final offer = await pc.createOffer({'offerToReceiveAudio': 1});
    await pc.setLocalDescription(offer);

    await signaling.sendSignal(
      callId: callId,
      fromUid: selfUid,
      toUid: peerUid,
      type: 'offer',
      payload: {'sdp': offer.sdp, 'type': offer.type},
    );
  }

  Future<void> _handleOffer(String fromUid, Map<String, dynamic> payload, RemoteTrackHandler? onRemoteTrack) async {
    await _ensurePeerConnection(fromUid, onRemoteTrack);
    final pc = _pcs[fromUid]!;
    final sdp = payload['sdp'] as String?;
    final type = payload['type'] as String? ?? 'offer';
    if (sdp == null) return;

    await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
    final answer = await pc.createAnswer({'offerToReceiveAudio': 1});
    await pc.setLocalDescription(answer);

    await signaling.sendSignal(
      callId: callId,
      fromUid: selfUid,
      toUid: fromUid,
      type: 'answer',
      payload: {'sdp': answer.sdp, 'type': answer.type},
    );
  }

  Future<void> _handleAnswer(String fromUid, Map<String, dynamic> payload) async {
    final pc = _pcs[fromUid];
    if (pc == null) return;

    final sdp = payload['sdp'] as String?;
    final type = payload['type'] as String? ?? 'answer';
    if (sdp == null) return;

    await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
  }

  Future<void> _handleIce(String fromUid, Map<String, dynamic> payload) async {
    final pc = _pcs[fromUid];
    if (pc == null) return;

    final candidate = payload['candidate'] as String?;
    if (candidate == null) return;

    final sdpMid = payload['sdpMid'] as String?;
    final sdpMLineIndex = payload['sdpMLineIndex'] as int?;
    await pc.addCandidate(RTCIceCandidate(candidate, sdpMid, sdpMLineIndex));
  }

  void setTransmitting(bool enabled) {
    _transmitting = enabled;
    _setTrackEnabled(enabled);
  }

  void _setTrackEnabled(bool enabled) {
    final track = _localAudioTrack;
    if (track == null) return;
    track.enabled = enabled;
  }

  bool get isTransmitting => _transmitting;

  Future<void> dispose() async {
    await _signalSub?.cancel();
    for (final pc in _pcs.values) {
      await pc.close();
    }
    _pcs.clear();

    await _localStream?.dispose();
    _localStream = null;
    _localAudioTrack = null;
  }
}
