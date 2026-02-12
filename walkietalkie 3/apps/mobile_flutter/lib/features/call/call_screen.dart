import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/signaling_service.dart';
import '../../services/webrtc_mesh_call.dart';

class CallScreen extends StatefulWidget {
  final String peerUid;
  final bool isCaller;

  const CallScreen._({required this.peerUid, required this.isCaller});

  /// Caller initiates offer by default.
  factory CallScreen.direct({required String peerUid}) => const CallScreen._(peerUid: peerUid, isCaller: true);

  /// Join an incoming call (callee side).
  factory CallScreen.join({required String peerUid}) => CallScreen._(peerUid: peerUid, isCaller: false);

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  MeshWebRtcCall? _call;
  bool _starting = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final selfUid = FirebaseAuth.instance.currentUser!.uid;
    final callId = directCallId(selfUid, widget.peerUid);
    final participants = [selfUid, widget.peerUid];

    final call = MeshWebRtcCall(callId: callId, selfUid: selfUid, participants: participants);

    try {
      await call.start(
        createCallDoc: true,
        shouldOffer: (_) => widget.isCaller,
      );
      setState(() {
        _call = call;
        _starting = false;
      });
    } catch (e) {
      await call.dispose();
      setState(() {
        _error = '$e';
        _starting = false;
      });
    }
  }

  void _setTalking(bool talking) {
    final call = _call;
    if (call == null) return;
    call.setTransmitting(talking);
    setState(() {});
  }

  @override
  void dispose() {
    _call?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_starting) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('PTT')),
        body: Center(child: Text('시작 실패: $_error')),
      );
    }

    final talking = _call?.isTransmitting ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(widget.isCaller ? '1:1 PTT (발신)' : '1:1 PTT (수신)')),
      body: SafeArea(
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('버튼을 누르고 말하면 상대방 스피커로 출력됩니다.'),
                    const SizedBox(height: 12),
                    Text(talking ? '송신 중...' : '대기 중'),
                    const SizedBox(height: 8),
                    Text('상대 uid: ${widget.peerUid}', style: const TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: _PttButton(
                  onTalkStart: () => _setTalking(true),
                  onTalkEnd: () => _setTalking(false),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PttButton extends StatelessWidget {
  final VoidCallback onTalkStart;
  final VoidCallback onTalkEnd;

  const _PttButton({required this.onTalkStart, required this.onTalkEnd});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onTalkStart(),
      onTapUp: (_) => onTalkEnd(),
      onTapCancel: () => onTalkEnd(),
      child: Container(
        width: 140,
        height: 140,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.primary,
        ),
        child: const Center(
          child: Text(
            '말하기',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
