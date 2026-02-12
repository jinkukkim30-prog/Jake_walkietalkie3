import 'package:cloud_firestore/cloud_firestore.dart';

class ContactItem {
  final String contactHash;
  final String contactDisplayName;

  final bool isInstalled;
  final String? installedUid;
  final String? installedDisplayName;

  ContactItem({
    required this.contactHash,
    required this.contactDisplayName,
    required this.isInstalled,
    required this.installedUid,
    required this.installedDisplayName,
  });

  factory ContactItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ContactItem(
      contactHash: d['contactHash'] as String? ?? doc.id,
      contactDisplayName: d['contactDisplayName'] as String? ?? '',
      isInstalled: (d['isInstalled'] as bool?) ?? false,
      installedUid: d['installedUid'] as String?,
      installedDisplayName: d['installedDisplayName'] as String?,
    );
  }
}
