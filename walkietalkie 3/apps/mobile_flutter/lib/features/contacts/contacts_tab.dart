import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_config.dart';
import '../../models/contact_item.dart';
import '../call/call_screen.dart';
import '../groups/create_group_screen.dart';

class ContactsTab extends StatefulWidget {
  final VoidCallback onSyncPressed;
  final bool syncing;
  const ContactsTab({super.key, required this.onSyncPressed, required this.syncing});

  @override
  State<ContactsTab> createState() => _ContactsTabState();
}

class _ContactsTabState extends State<ContactsTab> {
  final _selected = <String>{}; // installedUid set
  bool get _selectMode => _selected.isNotEmpty;

  void _toggleSelect(String uid) {
    setState(() {
      if (_selected.contains(uid)) {
        _selected.remove(uid);
      } else {
        _selected.add(uid);
      }
    });
  }

  void _clearSelect() => setState(() => _selected.clear());

  Future<void> _invite(ContactItem item) async {
    final text = '워크키토키에서 무전기처럼 대화해요!\n설치: ${AppConfig.inviteLandingUrl}';
    await Share.share(text, subject: '워크키토키 초대');
  }

  Future<void> _startDirectCall(ContactItem item) async {
    final peerUid = item.installedUid;
    if (peerUid == null) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CallScreen.direct(peerUid: peerUid),
      ),
    );
  }

  Future<void> _createGroupFromSelection() async {
    if (_selected.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('그룹은 최소 2명 이상 선택해 주세요.')),
      );
      return;
    }
    if (_selected.length + 1 > AppConfig.maxGroupSizeMvp) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('MVP 그룹은 최대 ${AppConfig.maxGroupSizeMvp}명까지 권장합니다.')),
      );
      return;
    }

    final selected = _selected.toList();
    _clearSelect();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreateGroupScreen(initialMemberUids: selected),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final contactsRef =
        FirebaseFirestore.instance.collection('users').doc(user.uid).collection('contacts');

    return Column(
      children: [
        if (_selectMode)
          MaterialBanner(
            content: Text('${_selected.length}명 선택됨'),
            actions: [
              TextButton(onPressed: _createGroupFromSelection, child: const Text('그룹 만들기')),
              TextButton(onPressed: _clearSelect, child: const Text('취소')),
            ],
          ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: contactsRef.orderBy('contactDisplayName').snapshots(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(child: Text('에러: ${snap.error}'));
              }

              final docs = snap.data?.docs ?? [];
              if (docs.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('친구목록이 비어 있어요.\n연락처 동기화를 해 주세요.'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: widget.syncing ? null : widget.onSyncPressed,
                          child: const Text('연락처 동기화'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final items = docs.map((d) => ContactItem.fromDoc(d)).toList();

              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final item = items[i];
                  final installed = item.isInstalled && item.installedUid != null;
                  final installedUid = item.installedUid;

                  final selected = installedUid != null && _selected.contains(installedUid);

                  return ListTile(
                    onLongPress: installedUid == null ? null : () => _toggleSelect(installedUid),
                    leading: installed
                        ? Icon(selected ? Icons.check_circle : Icons.account_circle)
                        : const Icon(Icons.person_outline),
                    title: Text(item.contactDisplayName.isEmpty ? '연락처' : item.contactDisplayName),
                    subtitle: Text(installed ? '설치됨' : '미설치 — 초대 가능'),
                    trailing: installed
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_selectMode)
                                Checkbox(
                                  value: selected,
                                  onChanged: (_) => _toggleSelect(installedUid!),
                                ),
                              FilledButton(
                                onPressed: _selectMode ? null : () => _startDirectCall(item),
                                child: const Text('PTT'),
                              ),
                            ],
                          )
                        : OutlinedButton(
                            onPressed: () => _invite(item),
                            child: const Text('초대'),
                          ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
