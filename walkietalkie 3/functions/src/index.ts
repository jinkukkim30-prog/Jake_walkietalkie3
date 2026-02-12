/**
 * Firebase Cloud Functions (TypeScript)
 *
 * - Auth trigger는 1st gen을 사용(2nd gen에서 Auth 이벤트 지원이 제한될 수 있음)
 * - Firestore trigger/Callable은 2nd gen 사용
 */
import * as admin from "firebase-admin";
import { createHash } from "crypto";
import { z } from "zod";

import * as functionsV1 from "firebase-functions/v1";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { onDocumentCreated } from "firebase-functions/v2/firestore";

admin.initializeApp();

function sha256(input: string): string {
  return createHash("sha256").update(input).digest("hex");
}

/**
 * 1st gen Auth trigger: 사용자가 전화번호 OTP로 가입/로그인 후 user profile 문서를 생성합니다.
 * - phoneHash = sha256(E.164 phoneNumber)
 */
export const onUserCreate = functionsV1.auth.user().onCreate(async (user) => {
  const uid = user.uid;
  const phoneNumber = user.phoneNumber ?? null;

  const userRef = admin.firestore().collection("users").doc(uid);

  const existing = await userRef.get();
  if (existing.exists) return;

  const phoneHash = phoneNumber ? sha256(phoneNumber) : null;

  await userRef.set(
    {
      uid,
      phoneNumber,
      phoneHash,
      displayName: user.displayName ?? null,
      photoURL: user.photoURL ?? null,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      lastSeenAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
});

/**
 * Callable(v2): 연락처 해시를 서버에서 매칭해 users/{uid}/contacts 를 갱신합니다.
 * - 클라이언트는 연락처를 E.164로 정규화한 뒤 sha256 해시(contactHash)만 보냅니다.
 */
const SyncContactsInput = z.object({
  contacts: z
    .array(
      z.object({
        hash: z.string().min(32).max(128),
        displayName: z.string().optional().default(""),
      })
    )
    .max(2000),
});

export const syncContacts = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Login required");
  }

  const input = SyncContactsInput.parse(request.data);
  const contacts = input.contacts;

  // chunk hashes for Firestore 'in' query
  const hashes = contacts.map((c) => c.hash);
  const chunkSize = 10; // safe default
  const chunks: string[][] = [];
  for (let i = 0; i < hashes.length; i += chunkSize) {
    chunks.push(hashes.slice(i, i + chunkSize));
  }

  // Build map hash -> installed user info
  const matchMap = new Map<string, { installedUid: string; installedDisplayName: string | null }>();

  for (const chunk of chunks) {
    if (chunk.length === 0) continue;
    const snap = await admin
      .firestore()
      .collection("users")
      .where("phoneHash", "in", chunk)
      .get();

    snap.forEach((doc) => {
      const data = doc.data() as any;
      if (typeof data.phoneHash === "string") {
        matchMap.set(data.phoneHash, {
          installedUid: doc.id,
          installedDisplayName: data.displayName ?? null,
        });
      }
    });
  }

  const batch = admin.firestore().batch();
  const now = admin.firestore.FieldValue.serverTimestamp();

  for (const c of contacts) {
    const m = matchMap.get(c.hash);

    const contactRef = admin.firestore().collection("users").doc(uid).collection("contacts").doc(c.hash);
    batch.set(
      contactRef,
      {
        contactHash: c.hash,
        contactDisplayName: c.displayName ?? "",
        isInstalled: !!m,
        installedUid: m?.installedUid ?? null,
        installedDisplayName: m?.installedDisplayName ?? null,
        lastSyncedAt: now,
      },
      { merge: true }
    );
  }

  await batch.commit();

  return {
    synced: contacts.length,
    installed: Array.from(matchMap.values()).length,
  };
});

/**
 * Firestore trigger(v2): 1:1 direct call의 offer 신호 생성 시 수신자에게 푸시 알림을 보냅니다.
 * - signals 문서는 1회 호출마다 새로 생성되므로, 매번 알림을 보낼 수 있습니다.
 */
export const notifyCallOffer = onDocumentCreated("calls/{callId}/signals/{signalId}", async (event) => {
  const { callId } = event.params as any;

  // group call offers는 제외
  if (typeof callId !== "string" || !callId.startsWith("direct_")) return;

  const sig = event.data?.data() as any;
  if (!sig) return;

  const type = sig.type as string | undefined;
  if (type !== "offer") return;

  const fromUid = sig.fromUid as string | undefined;
  const toUid = sig.toUid as string | undefined;
  if (!fromUid || !toUid || fromUid === toUid) return;

  // Fetch sender name
  let senderName = "친구";
  const senderSnap = await admin.firestore().collection("users").doc(fromUid).get();
  if (senderSnap.exists) {
    senderName = (senderSnap.data()?.displayName as string) || senderName;
  }

  const payload: admin.messaging.MessagingPayload = {
    notification: {
      title: "워크키토키",
      body: `${senderName}님이 PTT를 시작했어요. 탭해서 참여하세요.`,
    },
    data: {
      type: "direct_offer",
      callId,
      fromUid,
    },
  };

  const tokensSnap = await admin.firestore().collection("users").doc(toUid).collection("fcmTokens").get();
  const tokens = tokensSnap.docs.map((d) => d.id).filter(Boolean);
  if (tokens.length > 0) {
    await admin.messaging().sendToDevice(tokens, payload);
  }
});


/**
 * Firestore trigger(v2): 그룹 멤버 추가 시(오너 제외) 푸시 알림
 */
export const notifyGroupInvite = onDocumentCreated("groups/{groupId}/members/{memberUid}", async (event) => {
  const { groupId, memberUid } = event.params as any;

  const groupSnap = await admin.firestore().collection("groups").doc(groupId).get();
  if (!groupSnap.exists) return;

  const ownerUid = groupSnap.data()?.ownerUid as string | undefined;
  if (!ownerUid || memberUid === ownerUid) return;

  const ownerSnap = await admin.firestore().collection("users").doc(ownerUid).get();
  const ownerName = (ownerSnap.data()?.displayName as string) || "그룹 오너";

  const groupName = (groupSnap.data()?.name as string) || "그룹";

  const payload: admin.messaging.MessagingPayload = {
    notification: {
      title: "그룹에 초대되었어요",
      body: `${ownerName}님이 '${groupName}' 그룹에 초대했어요.`,
    },
    data: {
      type: "group_invite",
      groupId,
    },
  };

  const tokensSnap = await admin.firestore().collection("users").doc(memberUid).collection("fcmTokens").get();
  const tokens = tokensSnap.docs.map((d) => d.id).filter(Boolean);
  if (tokens.length > 0) {
    await admin.messaging().sendToDevice(tokens, payload);
  }
});
