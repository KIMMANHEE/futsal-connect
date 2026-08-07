/**
 * Futsal Connect — Cloud Functions
 *
 * 동호회에 새 공지/투표가 생성되면 그 동호회 멤버들의 기기로 FCM 푸시를 보낸다.
 * 작성자 본인은 제외한다.
 */
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();
const db = getFirestore();

/** 동호회 멤버들의 FCM 토큰을 모은다(작성자 제외, 중복 제거). */
async function tokensForClub(clubId, excludeUid) {
  const clubSnap = await db.doc(`clubs/${clubId}`).get();
  const memberUids = (clubSnap.get("memberUids") || []).filter(
    (uid) => uid !== excludeUid
  );
  const tokens = [];
  for (const uid of memberUids) {
    const userSnap = await db.doc(`users/${uid}`).get();
    const userTokens = userSnap.get("fcmTokens") || [];
    tokens.push(...userTokens);
  }
  return [...new Set(tokens)];
}

/** 동호회 멤버들에게 알림을 전송하고, 유효하지 않은 토큰을 정리한다. */
async function notifyClub(clubId, excludeUid, notification) {
  const tokens = await tokensForClub(clubId, excludeUid);
  if (tokens.length === 0) return;

  const res = await getMessaging().sendEachForMulticast({
    tokens,
    notification,
    android: { priority: "high" },
  });

  // 만료/무효 토큰 제거.
  const invalid = [];
  res.responses.forEach((r, i) => {
    if (
      !r.success &&
      r.error &&
      [
        "messaging/registration-token-not-registered",
        "messaging/invalid-registration-token",
      ].includes(r.error.code)
    ) {
      invalid.push(tokens[i]);
    }
  });
  if (invalid.length > 0) {
    const clubSnap = await db.doc(`clubs/${clubId}`).get();
    const memberUids = clubSnap.get("memberUids") || [];
    const { FieldValue } = require("firebase-admin/firestore");
    await Promise.all(
      memberUids.map((uid) =>
        db
          .doc(`users/${uid}`)
          .set({ fcmTokens: FieldValue.arrayRemove(...invalid) }, { merge: true })
      )
    );
  }
}

exports.onNewAnnouncement = onDocumentCreated(
  "clubs/{clubId}/announcements/{announcementId}",
  async (event) => {
    const data = event.data && event.data.data();
    if (!data) return;
    await notifyClub(event.params.clubId, data.createdBy, {
      title: `📢 ${data.title || "새 공지"}`,
      body: data.body || "",
    });
  }
);

exports.onNewVote = onDocumentCreated(
  "clubs/{clubId}/votes/{voteId}",
  async (event) => {
    const data = event.data && event.data.data();
    if (!data) return;
    await notifyClub(event.params.clubId, data.createdBy, {
      title: "🗳️ 새 경기 투표",
      body: data.title || "새 투표가 올라왔어요",
    });
  }
);
