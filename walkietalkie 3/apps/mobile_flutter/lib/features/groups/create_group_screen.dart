import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../models/contact_item.dart';
import '../call/group_call_screen.dart';

class CreateGroupScreen extends StatefulWidget {
  final List<String> initialMemberUids;
  const CreateGroupScreen({super.key, this.initialMemberUids = const []});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final _nameCtrl = TextEditingController(text: '새 그룹');
  final _selected = <String>{};

  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _selected.addAll(widget.initialMemberUids);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final user = FirebaseAuth.instance.currentUser!;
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

    setState(() => _creating = true);

    try {
      final groupRef = FirebaseFirestore.instance.collection('groups').doc();
      await groupRef.set({
        'ownerUid': user.uid,
        'name': _nameCtrl.text.trim().isEmpty ? '그룹' : _nameCtrl.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'activeSpeakerUid': null,
        'activeSpeakerExpiresAt': null,
        'activeSpeakerUpdatedAt': null,
      });

      final batch = FirebaseFirestore.instance.batch();

      // owner
      batch.set(groupRef.collection('members').doc(user.uid), {
        'role': 'owner',
        'muteNotifications': false,
        'joinedAt': FieldValue.serverTimestamp(),
      });

      // members
      for (final uid in _selected) {
        batch.set(groupRef.collection('members').doc(uid), {
          'role': 'member',
          'muteNotifications': false,
          'joinedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => GroupCallScreen(groupId: groupRef.id)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('생성 실패: $e')));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final contactsRef = FirebaseFirestore.instance.collection('users').doc(user.uid).collection('contacts');

    return Scaffold(
      appBar: AppBar(title: const Text('그룹 만들기')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: '그룹 이름'),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: contactsRef.where('isInstalled', isEqualTo: true).snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) return Center(child: Text('에러: ${snap.error}'));

                final docs = snap.data?.docs ?? [];
                final items = docs.map((d) => ContactItem.fromDoc(d)).where((c) => c.installedUid != null).toList();

                if (items.isEmpty) {
                  return const Center(child: Text('설치된 친구가 없습니다.\n연락처 동기화를 해 주세요.'));
                }

                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    final uid = item.installedUid!;
                    final selected = _selected.contains(uid);

                    return ListTile(
                      leading: Checkbox(
                        value: selected,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selected.add(uid);
                            } else {
                              _selected.remove(uid);
                            }
                          });
                        },
                      ),
                      title: Text(item.contactDisplayName),
                      subtitle: const Text('설치됨'),
                      onTap: () {
                        setState(() {
                          if (selected) {
                            _selected.remove(uid);
                          } else {
                            _selected.add(uid);
                          }
                        });
                      },
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _creating ? null : _create,
                  child: _creating
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text('생성 (${_selected.length}명 선택)'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
