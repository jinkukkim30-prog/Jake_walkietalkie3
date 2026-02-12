import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../services/webrtc_mesh_call.dart';

class GroupCallScreen extends StatefulWidget {
  final String groupId;
  const GroupCallScreen({super.key, required this.groupId});

  @override
  State<GroupCallScreen> createState() => _GroupCallScreenState();
}

class _GroupCallScreenState extends State<GroupCallScreen> {
  MeshWebRtcCall? _call;
  List<String> _participants = [];
  bool _starting = true;
  String? _error;

  Timer? _heartbeat;

  DocumentReference<Map<String, dynamic>> get _groupRef =>
      FirebaseFirestore.instance.collection('groups').doc(widget.groupId);

  CollectionReference<Map<String, dynamic>> get _membersRef => _groupRef.collection('members');

  @override
  void initState() {
    super.initState();
  }

  Future<void> _ensureCallStarted(List<String> participants) async {
    final selfUid = FirebaseAuth.instance.currentUser!.uid;

    // If participants changed, restart
    if (_call != null) {
      final current = _participants.toSet();
      final next = participants.toSet();
      if (current.length == next.length && current.containsAll(next)) return;

      await _call!.dispose();
      _call = null;
    }

    setState(() {
      _starting = true;
      _error = null;
    });

    final callId = 'group_${widget.groupId}';
    final call = MeshWebRtcCall(callId: callId, selfUid: selfUid, participants: participants);

    try {
      // 누구나 createCallDoc=true로 시도해도, 트랜잭션이 '없으면 생성'만 수행하므로 안전합니다.
      await call.start(createCallDoc: true);
      setState(() {
        _call = call;
        _participants = participants;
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

  Future<bool> _acquireFloor() async {
    final selfUid = FirebaseAuth.instance.currentUser!.uid;
    final ttl = Duration(seconds: AppConfig.floorLockTtlSeconds);
    final now = DateTime.now();

    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(_groupRef);
        final data = snap.data() ?? {};
        final active = data['activeSpeakerUid'] as String?;
        final expiresTs = data['activeSpeakerExpiresAt'] as Timestamp?;
        final expiresAt = expiresTs?.toDate();
        final expired = expiresAt == null || expiresAt.isBefore(now);

        if (active == null || expired || active == selfUid) {
          tx.update(_groupRef, {
            'activeSpeakerUid': selfUid,
            'activeSpeakerExpiresAt': Timestamp.fromDate(now.add(ttl)),
            'activeSpeakerUpdatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          throw StateError('BUSY');
        }
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> _releaseFloor() async {
    final selfUid = FirebaseAuth.instance.currentUser!.uid;
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(_groupRef);
        final data = snap.data() ?? {};
        final active = data['activeSpeakerUid'] as String?;
        if (active == selfUid) {
          tx.update(_groupRef, {
            'activeSpeakerUid': null,
            'activeSpeakerExpiresAt': null,
            'activeSpeakerUpdatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
    } catch (_) {
      // ignore
    }
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(
      Duration(seconds: AppConfig.floorLockHeartbeatSeconds),
      (_) async {
        final selfUid = FirebaseAuth.instance.currentUser!.uid;
        final now = DateTime.now();
        final ttl = Duration(seconds: AppConfig.floorLockTtlSeconds);
        try {
          await FirebaseFirestore.instance.runTransaction((tx) async {
            final snap = await tx.get(_groupRef);
            final data = snap.data() ?? {};
            final active = data['activeSpeakerUid'] as String?;
            if (active != selfUid) return;

            tx.update(_groupRef, {
              'activeSpeakerExpiresAt': Timestamp.fromDate(now.add(ttl)),
              'activeSpeakerUpdatedAt': FieldValue.serverTimestamp(),
            });
          });
        } catch (_) {}
      },
    );
  }

  void _stopHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = null;
  }

  Future<void> _setTalking(bool talk) async {
    final call = _call;
    if (call == null) return;

    if (talk) {
      final ok = await _acquireFloor();
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('지금 다른 사람이 말하고 있어요.')),
        );
        return;
      }
      call.setTransmitting(true);
      _startHeartbeat();
      setState(() {});
    } else {
      _stopHeartbeat();
      call.setTransmitting(false);
      await _releaseFloor();
      setState(() {});
    }
  }

  Future<void> _renameGroup(String currentName) async {
    final ctrl = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('그룹 이름 변경'),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          FilledButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('저장')),
        ],
      ),
    );
    if (newName == null || newName.isEmpty) return;
    await _groupRef.update({'name': newName});
  }

  Future<void> _leaveGroup() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await _membersRef.doc(uid).delete();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _toggleMute(bool value) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await _membersRef.doc(uid).set({'muteNotifications': value}, SetOptions(merge: true));
  }

  Future<void> _kickMember(String memberUid) async {
    await _membersRef.doc(memberUid).delete();
  }

  Future<void> _forceClearFloor() async {
    await _groupRef.update({
      'activeSpeakerUid': null,
      'activeSpeakerExpiresAt': null,
      'activeSpeakerUpdatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  void dispose() {
    _stopHeartbeat();
    _call?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selfUid = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _groupRef.snapshots(),
      builder: (context, groupSnap) {
        if (!groupSnap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final g = groupSnap.data!;
        final gd = g.data() ?? {};
        final name = (gd['name'] as String?) ?? '그룹';
        final ownerUid = (gd['ownerUid'] as String?) ?? '';
        final isOwner = ownerUid == selfUid;

        final activeSpeaker = gd['activeSpeakerUid'] as String?;
        final expiresTs = gd['activeSpeakerExpiresAt'] as Timestamp?;
        final expiresAt = expiresTs?.toDate();
        final now = DateTime.now();
        final expired = expiresAt == null || expiresAt.isBefore(now);
        final busyByOther = activeSpeaker != null && !expired && activeSpeaker != selfUid;

        return Scaffold(
          appBar: AppBar(
            title: Text(name),
            actions: [
              if (isOwner)
                IconButton(
                  icon: const Icon(Icons.edit),
                  tooltip: '그룹 이름 변경',
                  onPressed: () => _renameGroup(name),
                ),
              if (isOwner)
                IconButton(
                  icon: const Icon(Icons.lock_open),
                  tooltip: '발언권 강제 해제',
                  onPressed: _forceClearFloor,
                ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'leave') {
                    await _leaveGroup();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'leave', child: Text('그룹 나가기')),
                ],
              ),
            ],
          ),
          body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _membersRef.snapshots(),
            builder: (context, memSnap) {
              if (!memSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final members = memSnap.data!.docs;
              final participantUids = members.map((d) => d.id).toList();

              // Start/restart call when members are loaded or changed
              WidgetsBinding.instance.addPostFrameCallback((_) {
                final current = _participants.toSet();
                final next = participantUids.toSet();
                final needRestart = _call == null || current.length != next.length || !current.containsAll(next);
                if (needRestart) {
                  _ensureCallStarted(participantUids);
                }
              });

              final myMemberDoc = members.where((d) => d.id == selfUid).firstOrNull;
              final muted = (myMemberDoc?.data()['muteNotifications'] as bool?) ?? false;

              if (_starting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (_error != null) {
                return Center(child: Text('시작 실패: $_error'));
              }

              final talking = _call?.isTransmitting ?? false;

              return SafeArea(
                child: Stack(
                  children: [
                    ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 220),
                      children: [
                        Row(
                          children: [
                            Chip(label: Text(isOwner ? '오너' : '멤버')),
                            const SizedBox(width: 8),
                            Chip(label: Text(busyByOther ? '채널 사용 중' : '채널 비어있음')),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          activeSpeaker == null || expired
                              ? '현재 발화자: 없음'
                              : '현재 발화자: ${activeSpeaker == selfUid ? '나' : activeSpeaker}',
                        ),
                        const SizedBox(height: 16),
                        SwitchListTile(
                          value: muted,
                          onChanged: (v) => _toggleMute(v),
                          title: const Text('알림 끄기'),
                          subtitle: const Text('그룹 초대/호출 알림을 개인적으로 끕니다.'),
                        ),
                        const Divider(),
                        const Text('멤버', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        ...members.map((m) {
                          final uid = m.id;
                          final role = (m.data()['role'] as String?) ?? 'member';
                          final isMe = uid == selfUid;
                          final label = isMe ? '나' : uid;
                          final isActive = !expired && uid == activeSpeaker;

                          return ListTile(
                            leading: Icon(isActive ? Icons.record_voice_over : Icons.person),
                            title: Text(label),
                            subtitle: Text(role),
                            onLongPress: (isOwner && !isMe)
                                ? () async {
                                    final ok = await showDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: const Text('멤버 강퇴'),
                                        content: Text('$label 님을 그룹에서 제거할까요?'),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소')),
                                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('제거')),
                                        ],
                                      ),
                                    );
                                    if (ok == true) {
                                      await _kickMember(uid);
                                    }
                                  }
                                : null,
                          );
                        }),
                      ],
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(talking ? '송신 중...' : (busyByOther ? '다른 사람이 말하는 중' : '대기 중')),
                            const SizedBox(height: 10),
                            IgnorePointer(
                              ignoring: busyByOther,
                              child: _PttButton(
                                onTalkStart: () => _setTalking(true),
                                onTalkEnd: () => _setTalking(false),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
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
        width: 160,
        height: 160,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.primary,
        ),
        child: const Center(
          child: Text(
            '말하기',
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
