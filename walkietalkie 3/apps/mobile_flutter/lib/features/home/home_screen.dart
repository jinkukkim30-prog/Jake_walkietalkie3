import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/contact_sync_service.dart';
import '../../services/notifications_service.dart';
import '../call/call_screen.dart';
import '../contacts/contacts_tab.dart';
import '../groups/groups_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _idx = 0;
  bool _syncing = false;

  final _contactSync = ContactSyncService();
  final _notifications = NotificationsService();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _incomingOfferSub;
  final Set<String> _handledOfferSignalIds = {};
  String? _activeCallId;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _notifications.initAndRegisterToken();
    _listenIncomingOffers();
  }

  /// '바로 스피커 출력'에 가까운 UX를 위해:
  /// - 내게 도착한 offer 신호를 감지하면 자동으로 1:1 PTT 화면을 열어 연결합니다(앱이 포그라운드일 때).
  /// - 백그라운드/종료 상태는 FCM + 탭 진입으로 단계적 확장 권장.
  void _listenIncomingOffers() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final q = FirebaseFirestore.instance
        .collectionGroup('signals')
        .where('toUid', isEqualTo: user.uid)
        .orderBy('createdAt');

    _incomingOfferSub?.cancel();
    _incomingOfferSub = q.snapshots().listen((snap) {
      for (final change in snap.docChanges) {
        if (change.type != DocumentChangeType.added) continue;

        final doc = change.doc;
        if (_handledOfferSignalIds.contains(doc.id)) continue;
        _handledOfferSignalIds.add(doc.id);

        final data = doc.data();
        if (data == null) continue;

        final type = data['type'] as String?;
        if (type != 'offer') continue;

        // Derive callId from parent path: calls/{callId}/signals/{signalId}
        final callId = doc.reference.parent.parent?.id ?? '';
        if (!callId.startsWith('direct_')) continue;

        // Avoid stacking multiple calls
        if (_activeCallId != null) continue;

        final fromUid = data['fromUid'] as String? ?? '';
        if (fromUid.isEmpty) continue;

        _activeCallId = callId;

        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;

          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => CallScreen.join(peerUid: fromUid)),
          );

          _activeCallId = null;
        });
      }
    });
  }

  Future<void> _syncContacts() async {
    setState(() => _syncing = true);
    try {
      final result = await _contactSync.syncNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('연락처 동기화: ${result.synced}개, 설치됨: ${result.installed}명')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('동기화 실패: $e')),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  void dispose() {
    _incomingOfferSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;

    final tabs = [
      ContactsTab(onSyncPressed: _syncContacts, syncing: _syncing),
      const GroupsTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('워크키토키 (${user.displayName ?? ''})'),
        actions: [
          IconButton(
            onPressed: _syncing ? null : _syncContacts,
            icon: _syncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
            tooltip: '연락처 동기화',
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'logout') {
                await FirebaseAuth.instance.signOut();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'logout', child: Text('로그아웃')),
            ],
          ),
        ],
      ),
      body: tabs[_idx],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _idx,
        onDestinationSelected: (i) => setState(() => _idx = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.people), label: '친구'),
          NavigationDestination(icon: Icon(Icons.groups), label: '그룹'),
        ],
      ),
    );
  }
}
