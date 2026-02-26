const admin = require("firebase-admin");
const {onSchedule} = require("firebase-functions/v2/scheduler");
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
