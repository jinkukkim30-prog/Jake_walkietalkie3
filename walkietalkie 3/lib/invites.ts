import { Timestamp } from 'firebase-admin/firestore';
import { getDb } from './firebaseAdmin';

export type InviteDoc = {
  token: string;
  groupId?: string;
  groupName?: string;
  inviterUid?: string;
  inviterName?: string;
  createdAt?: Timestamp;
  expiresAt?: Timestamp;
};

export async function getInviteByToken(token: string): Promise<InviteDoc | null> {
  const db = getDb();
  if (!db) return null;

  const snap = await db.collection('invites').doc(token).get();
  if (!snap.exists) return null;

  const data = snap.data() ?? {};
  return {
    token,
    groupId: data.groupId,
    groupName: data.groupName,
    inviterUid: data.inviterUid,
    inviterName: data.inviterName,
    createdAt: data.createdAt,
    expiresAt: data.expiresAt,
  };
}
