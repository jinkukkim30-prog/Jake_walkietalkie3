import 'package:firebase_functions/firebase_functions.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../utils/hash_utils.dart';
import '../utils/phone_utils.dart';

class ContactSyncResult {
  final int synced;
  final int installed;
  ContactSyncResult({required this.synced, required this.installed});
}

class ContactSyncService {
  Future<ContactSyncResult> syncNow() async {
    final permitted = await FlutterContacts.requestPermission(readonly: true);
    if (!permitted) {
      throw Exception('연락처 권한이 필요합니다.');
    }

    final contacts = await FlutterContacts.getContacts(withProperties: true);

    final payload = <Map<String, dynamic>>[];
    final seen = <String>{};

    for (final c in contacts) {
      final name = (c.displayName).trim();
      for (final p in c.phones) {
        final normalized = normalizeToE164(p.number);
        if (normalized == null) continue;

        final hash = sha256Hex(normalized);
        if (seen.contains(hash)) continue;
        seen.add(hash);

        payload.add({
          'hash': hash,
          'displayName': name.isEmpty ? '연락처' : name,
        });
      }
    }

    final callable = FirebaseFunctions.instance.httpsCallable('syncContacts');
    final resp = await callable.call({'contacts': payload});

    final data = (resp.data as Map?) ?? {};
    return ContactSyncResult(
      synced: (data['synced'] as num?)?.toInt() ?? payload.length,
      installed: (data['installed'] as num?)?.toInt() ?? 0,
    );
  }
}
