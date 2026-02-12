import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../call/group_call_screen.dart';
import 'create_group_screen.dart';

class GroupsTab extends StatelessWidget {
  const GroupsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final memberStream = FirebaseFirestore.instance
        .collectionGroup('members')
        .where(FieldPath.documentId, isEqualTo: uid)
        .snapshots();

    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: memberStream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return Center(child: Text('에러: ${snap.error}'));

          final memberDocs = snap.data?.docs ?? [];
          if (memberDocs.isEmpty) {
            return const Center(child: Text('참여 중인 그룹이 없습니다.'));
          }

          // For each membership doc, derive groupRef
          final groupRefs = memberDocs
              .map((m) => m.reference.parent.parent)
              .whereType<DocumentReference<Map<String, dynamic>>>()
              .toList();

          return ListView.separated(
            itemCount: groupRefs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final groupRef = groupRefs[i];
              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: groupRef.snapshots(),
                builder: (context, gSnap) {
                  if (!gSnap.hasData) {
                    return const ListTile(title: Text('로딩...'));
                  }
                  final g = gSnap.data!;
                  final data = g.data() ?? {};
                  final name = (data['name'] as String?) ?? '그룹';
                  final ownerUid = (data['ownerUid'] as String?) ?? '';

                  return ListTile(
                    leading: const Icon(Icons.groups),
                    title: Text(name),
                    subtitle: Text(ownerUid == uid ? '오너' : '멤버'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => GroupCallScreen(groupId: g.id)),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateGroupScreen()));
        },
        label: const Text('그룹 만들기'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}
