const admin = require("firebase-admin");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const {logger} = require("firebase-functions");

admin.initializeApp();

const db = admin.firestore();
const storage = admin.storage().bucket();

exports.cleanupExpiredStories = onSchedule(
  {
    schedule: "every 15 minutes",
    timeZone: "Etc/UTC",
    region: "europe-west1",
    retryCount: 1,
  },
  async () => {
    const now = admin.firestore.Timestamp.now();
    const expiredSnap = await db
      .collection("stories")
      .where("expiresAt", "<=", now)
      .get();

    if (expiredSnap.empty) {
      logger.info("No expired stories found.");
      return;
    }

    const storyDocs = expiredSnap.docs;
    const batchSize = 400;
    let deletedDocs = 0;
    let deletedFiles = 0;

    for (const doc of storyDocs) {
      const data = doc.data() || {};
      const userId = String(data.userId || "");
      const storyId = String(data.storyId || doc.id);
      if (!userId || !storyId) continue;

      try {
        await storage.deleteFiles({
          prefix: `stories/${userId}/${storyId}/`,
          force: true,
        });
        deletedFiles += 1;
      } catch (err) {
        logger.warn(`Storage cleanup failed for story ${storyId}`, err);
      }
    }

    for (let i = 0; i < storyDocs.length; i += batchSize) {
      const end = Math.min(i + batchSize, storyDocs.length);
      const batch = db.batch();
      for (const doc of storyDocs.slice(i, end)) {
        batch.delete(doc.ref);
      }
      await batch.commit();
      deletedDocs += end - i;
    }

    logger.info("Expired stories cleanup completed.", {
      deletedDocs,
      deletedFiles,
    });
  },
);

exports.sendDmPushNotification = onDocumentCreated(
  {
    document: "dm_threads/{threadId}/messages/{messageId}",
    region: "europe-west1",
    retry: false,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const messageData = snap.data() || {};
    const threadId = String(event.params.threadId || "");
    const senderId = String(messageData.senderId || "");
    const messageType = String(messageData.type || "text");
    const rawText = String(messageData.text || "").trim();
    const sharedPostMediaType = String(messageData.sharedPostMediaType || "")
      .trim()
      .toLowerCase();

    if (!threadId || !senderId) return;

    const threadDoc = await db.collection("dm_threads").doc(threadId).get();
    if (!threadDoc.exists) return;
    const threadData = threadDoc.data() || {};
    const participants = Array.isArray(threadData.participants) ?
      threadData.participants.map((id) => String(id || "")) :
      [];
    const recipientId = participants.find((id) => id && id !== senderId) || "";
    if (!recipientId) return;

    const [recipientDoc, senderDoc] = await Promise.all([
      db.collection("users").doc(recipientId).get(),
      db.collection("users").doc(senderId).get(),
    ]);

    if (!recipientDoc.exists) return;
    const recipientData = recipientDoc.data() || {};
    const token = String(recipientData.fcmToken || "").trim();
    if (!token) return;

    const senderData = senderDoc.exists ? (senderDoc.data() || {}) : {};
    const senderUsername = String(senderData.username || "Showstagram");

    let body = "Sana yeni bir mesaj gönderdi";
    if (messageType === "profile") {
      body = "Sana bir profil paylaştı";
    } else if (messageType === "post") {
      body = sharedPostMediaType === "video" ?
        "Sana bir video paylaştı" :
        "Sana bir post paylaştı";
    } else if (rawText) {
      body = rawText.length > 120 ? `${rawText.slice(0, 117)}...` : rawText;
    }

    try {
      await admin.messaging().send({
        token,
        notification: {
          title: `@${senderUsername}`,
          body,
        },
        data: {
          type: "dm",
          route: "dm_chat",
          threadId,
          senderId,
          title: `@${senderUsername}`,
          body,
        },
        android: {
          priority: "high",
          notification: {
            channelId: "high_importance_channel",
            icon: "ic_launcher",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
            },
          },
        },
      });
    } catch (err) {
      logger.error("DM push gönderilemedi", {
        threadId,
        senderId,
        recipientId,
        error: err?.message || err,
      });
    }
  },
);

exports.sendSocialPushNotification = onDocumentCreated(
  {
    document: "notifications/{notificationId}",
    region: "europe-west1",
    retry: false,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const notif = snap.data() || {};
    const recipientId = String(notif.recipientId || "");
    const senderId = String(notif.senderId || "");
    const type = String(notif.type || "");
    const postId = String(notif.postId || "");
    const mentionSource = String(notif.mentionSource || "");
    const commentText = String(notif.commentText || "").trim();
    if (!recipientId || !senderId || !type) return;
    if (recipientId === senderId) return;

    const [recipientDoc, senderDoc] = await Promise.all([
      db.collection("users").doc(recipientId).get(),
      db.collection("users").doc(senderId).get(),
    ]);

    if (!recipientDoc.exists) return;
    const token = String((recipientDoc.data() || {}).fcmToken || "").trim();
    if (!token) return;

    const senderData = senderDoc.exists ? (senderDoc.data() || {}) : {};
    const senderUsername = String(senderData.username || "showstagram");
    const senderPhotoUrl = String(senderData.photoUrl || "");

    let body = "Yeni bir bildirimin var";
    let route = "activity";
    if (type === "follow") {
      body = "seni takip etmeye başladı";
      route = "user_profile";
    } else if (type === "unfollow") {
      body = "seni takipten çıktı";
      route = "user_profile";
    } else if (type === "like") {
      body = "gönderini beğendi";
      route = postId ? "post_detail" : "activity";
    } else if (type === "comment") {
      body = commentText ? `yorum yaptı: ${commentText}` : "gönderine yorum yaptı";
      route = postId ? "post_detail" : "activity";
    } else if (type === "mention") {
      body = mentionSource === "caption" ?
        "açıklamada senden bahsetti" :
        "yorumda senden bahsetti";
      route = postId ? "post_detail" : "activity";
    }

    if (body.length > 120) {
      body = `${body.slice(0, 117)}...`;
    }

    try {
      await admin.messaging().send({
        token,
        notification: {
          title: `@${senderUsername}`,
          body,
        },
        data: {
          type,
          route,
          postId,
          senderId,
          mentionSource,
          openCommentsOnOpen: `${type === "comment" || mentionSource === "comment"}`,
          username: senderUsername,
          avatarUrl: senderPhotoUrl,
          title: `@${senderUsername}`,
          body,
        },
        android: {
          priority: "high",
          notification: {
            channelId: "high_importance_channel",
            icon: "ic_launcher",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
            },
          },
        },
      });
    } catch (err) {
      logger.error("Sosyal bildirim push gönderilemedi", {
        notificationId: event.params.notificationId,
        recipientId,
        senderId,
        type,
        error: err?.message || err,
      });
    }
  },
);
