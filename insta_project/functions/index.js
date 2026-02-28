const admin = require("firebase-admin");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const {logger} = require("firebase-functions");
const {TranscoderServiceClient} = require("@google-cloud/video-transcoder").v1;
const {randomUUID} = require("node:crypto");

admin.initializeApp();

const db = admin.firestore();
const storage = admin.storage().bucket();
const transcoderClient = new TranscoderServiceClient();
const transcoderLocation = process.env.TRANSCODER_LOCATION || "europe-west1";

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

function buildDownloadUrl(bucketName, objectPath, token) {
  return `https://firebasestorage.googleapis.com/v0/b/${bucketName}/o/` +
    `${encodeURIComponent(objectPath)}?alt=media&token=${token}`;
}

async function ensureDownloadToken(file) {
  const [meta] = await file.getMetadata();
  const existing = meta?.metadata?.firebaseStorageDownloadTokens;
  if (existing) return String(existing).split(",")[0];

  const token = randomUUID();
  await file.setMetadata({
    metadata: {
      ...(meta?.metadata || {}),
      firebaseStorageDownloadTokens: token,
    },
  });
  return token;
}

async function rewritePlaylistWithTokenizedUrls(bucketName, prefix) {
  const [files] = await storage.getFiles({prefix});
  if (!files.length) return;

  const tokensByPath = {};
  for (const file of files) {
    const token = await ensureDownloadToken(file);
    tokensByPath[file.name] = token;
  }

  const playlistFiles = files.filter((f) => f.name.endsWith(".m3u8"));
  for (const file of playlistFiles) {
    const [rawBuffer] = await file.download();
    const content = rawBuffer.toString("utf8");
    const lines = content.split("\n");
    let changed = false;

    const rewritten = lines.map((line) => {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith("#")) return line;
      if (/^https?:\/\//i.test(trimmed)) return line;

      const baseDir = file.name.split("/").slice(0, -1).join("/");
      const normalizedPath = `${baseDir}/${trimmed}`.replace(/\/+/g, "/");
      const token = tokensByPath[normalizedPath];
      if (!token) return line;
      changed = true;
      return buildDownloadUrl(bucketName, normalizedPath, token);
    });

    if (!changed) continue;
    const token = tokensByPath[file.name];
    await file.save(rewritten.join("\n"), {
      resumable: false,
      contentType: "application/vnd.apple.mpegurl",
      metadata: {
        metadata: {
          firebaseStorageDownloadTokens: token,
          rewritten: "true",
        },
      },
    });
  }
}

function parseStorageObjectPath(mediaUrl, fallbackBucketName) {
  const raw = String(mediaUrl || "").trim();
  if (!raw) return null;
  if (raw.startsWith("gs://")) {
    const noScheme = raw.replace("gs://", "");
    const firstSlash = noScheme.indexOf("/");
    if (firstSlash < 0) return null;
    return {
      bucketName: noScheme.slice(0, firstSlash),
      objectPath: noScheme.slice(firstSlash + 1),
    };
  }

  try {
    const parsed = new URL(raw);
    const pathMatch = parsed.pathname.match(/\/o\/(.+)$/);
    if (!pathMatch) return null;
    return {
      bucketName: fallbackBucketName,
      objectPath: decodeURIComponent(pathMatch[1]),
    };
  } catch (_) {
    return null;
  }
}

function roundEven(value) {
  const rounded = Math.max(2, Math.round(value));
  return rounded % 2 === 0 ? rounded : rounded - 1;
}

function buildRatioPreservingProfiles(width, height) {
  const safeWidth = Number(width || 0);
  const safeHeight = Number(height || 0);
  const hasReliableSize = safeWidth >= 240 && safeHeight >= 240;

  if (!hasReliableSize) {
    return [
      {key: "240p", width: 426, height: 240, bitrate: 450000},
      {key: "360p", width: 640, height: 360, bitrate: 900000},
      {key: "480p", width: 854, height: 480, bitrate: 1500000},
      {key: "720p", width: 1280, height: 720, bitrate: 3000000},
      {key: "1080p", width: 1920, height: 1080, bitrate: 5000000},
    ];
  }

  const isPortrait = safeHeight > safeWidth;
  const ratio = safeWidth / safeHeight;
  const longEdgeTargets = [426, 640, 960, 1280, 1920];
  const bitrates = [450000, 900000, 1800000, 3200000, 5200000];

  const profiles = [];
  const seen = new Set();

  for (let i = 0; i < longEdgeTargets.length; i++) {
    const targetLongEdge = Math.min(
      longEdgeTargets[i],
      Math.max(safeWidth, safeHeight),
    );
    let outWidth;
    let outHeight;
    if (isPortrait) {
      outHeight = roundEven(targetLongEdge);
      outWidth = roundEven(outHeight * ratio);
    } else {
      outWidth = roundEven(targetLongEdge);
      outHeight = roundEven(outWidth / ratio);
    }
    const key = `${outWidth}x${outHeight}`;
    if (seen.has(key)) continue;
    seen.add(key);
    profiles.push({
      key: `${Math.min(outWidth, outHeight)}p`,
      width: outWidth,
      height: outHeight,
      bitrate: bitrates[i],
    });
  }

  return profiles.length > 0 ? profiles : [
    {key: "240p", width: 426, height: 240, bitrate: 450000},
    {key: "360p", width: 640, height: 360, bitrate: 900000},
    {key: "480p", width: 854, height: 480, bitrate: 1500000},
    {key: "720p", width: 1280, height: 720, bitrate: 3000000},
    {key: "1080p", width: 1920, height: 1080, bitrate: 5000000},
  ];
}

function buildAdaptiveTranscoderConfig(width, height) {
  const profiles = buildRatioPreservingProfiles(width, height);

  const elementaryStreams = profiles.map((profile) => ({
    key: `video-${profile.key}`,
    videoStream: {
      h264: {
        heightPixels: profile.height,
        widthPixels: profile.width,
        bitrateBps: profile.bitrate,
        frameRate: 30,
      },
    },
  }));
  elementaryStreams.push({
    key: "audio-aac",
    audioStream: {
      codec: "aac",
      bitrateBps: 128000,
    },
  });

  const muxStreams = profiles.map((profile) => ({
    key: profile.key,
    container: "ts",
    elementaryStreams: [`video-${profile.key}`, "audio-aac"],
    segmentSettings: {segmentDuration: {seconds: 4}},
  }));

  return {
    elementaryStreams,
    muxStreams,
    manifests: [
      {
        fileName: "master.m3u8",
        type: "HLS",
        muxStreams: profiles.map((profile) => profile.key),
      },
    ],
    spriteSheets: [
      {
        filePrefix: "poster",
        spriteWidthPixels: Math.max(...profiles.map((p) => p.width)),
        spriteHeightPixels: Math.max(...profiles.map((p) => p.height)),
        columnCount: 1,
        rowCount: 1,
        quality: 90,
        extractionStrategy: "EXTRACT_FIRST_FRAME",
      },
    ],
  };
}

async function startTranscoderForPost({postId, postData}) {
  const userId = String(postData.userId || "").trim();
  const mediaType = String(postData.mediaType || "").trim().toLowerCase();
  const mediaUrl = String(postData.imageUrl || "").trim();
  if (!userId || mediaType !== "video" || !mediaUrl) return;
  if (String(postData.processingStatus || "") === "ready") return;
  if (String(postData.transcoderJobName || "").trim()) return;

  const source = parseStorageObjectPath(mediaUrl, storage.name);
  if (!source?.objectPath || !source?.bucketName) {
    logger.warn("Video source path parse failed", {postId, mediaUrl});
    return;
  }

  const projectId = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
  if (!projectId) {
    logger.error("Project ID not found for transcoder");
    return;
  }

  const postRef = db.collection("posts").doc(postId);
  const outputPrefix = `processed/${userId}/${postId}`;
  const parent = `projects/${projectId}/locations/${transcoderLocation}`;
  const inputUri = `gs://${source.bucketName}/${source.objectPath}`;
  const outputUri = `gs://${source.bucketName}/${outputPrefix}/`;
  const width = Number(postData.videoWidth || 0);
  const height = Number(postData.videoHeight || 0);
  const config = buildAdaptiveTranscoderConfig(width, height);

  const [job] = await transcoderClient.createJob({
    parent,
    job: {
      inputUri,
      outputUri,
      config,
    },
  });

  await postRef.set({
    processingStatus: "processing",
    transcoderJobName: String(job.name || ""),
    transcoderOutputPrefix: outputPrefix,
    playback: {
      type: "none",
      url: "",
    },
    posterUrl: "",
    variants: {},
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});
}

async function finalizeProcessedPost({postId, postData}) {
  const userId = String(postData.userId || "").trim();
  if (!userId) return false;

  const outputPrefix = String(postData.transcoderOutputPrefix || "").trim() ||
    `processed/${userId}/${postId}`;
  const prefix = `${outputPrefix}/`;

  await rewritePlaylistWithTokenizedUrls(storage.name, prefix);
  const [files] = await storage.getFiles({prefix});
  if (!files.length) return false;

  const filesByName = {};
  for (const file of files) {
    filesByName[file.name] = file;
  }

  const masterPath = `${prefix}master.m3u8`;
  const masterFile = filesByName[masterPath];
  if (!masterFile) return false;

  const masterToken = await ensureDownloadToken(masterFile);
  const playbackUrl = buildDownloadUrl(storage.name, masterPath, masterToken);

  const variants = {};
  for (const file of files) {
    if (!file.name.endsWith(".m3u8")) continue;
    if (file.name === masterPath) continue;
    const key = file.name.split("/").pop()?.replace(".m3u8", "") || "";
    if (!key) continue;
    const token = await ensureDownloadToken(file);
    variants[key] = buildDownloadUrl(storage.name, file.name, token);
  }

  const posterFile = files.find((f) =>
    f.name.startsWith(`${prefix}poster`) &&
      (f.name.endsWith(".jpeg") ||
        f.name.endsWith(".jpg") ||
        f.name.endsWith(".png")),
  );

  let posterUrl = "";
  if (posterFile) {
    const posterToken = await ensureDownloadToken(posterFile);
    posterUrl = buildDownloadUrl(storage.name, posterFile.name, posterToken);
  }

  await db.collection("posts").doc(postId).set({
    processingStatus: "ready",
    posterUrl,
    thumbnailUrl: posterUrl,
    playback: {
      type: "hls",
      url: playbackUrl,
    },
    variants,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});
  return true;
}

exports.startVideoTranscoding = onDocumentCreated(
  {
    region: "europe-west1",
    document: "posts/{postId}",
    retry: false,
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const postId = String(event.params.postId || "").trim();
    if (!postId) return;
    const postData = snap.data() || {};
    try {
      await startTranscoderForPost({postId, postData});
    } catch (error) {
      logger.error("Video transcoding job creation failed", {
        postId,
        error: error?.message || error,
      });
      await db.collection("posts").doc(postId).set({
        processingStatus: "failed",
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, {merge: true});
    }
  },
);

exports.finalizeVideoProcessing = onSchedule(
  {
    schedule: "every 1 minutes",
    timeZone: "Etc/UTC",
    region: "europe-west1",
    retry: false,
  },
  async () => {
    const processingSnap = await db
      .collection("posts")
      .where("mediaType", "==", "video")
      .where("processingStatus", "==", "processing")
      .limit(20)
      .get();

    if (processingSnap.empty) return;
    for (const doc of processingSnap.docs) {
      const postId = doc.id;
      const postData = doc.data() || {};
      const jobName = String(postData.transcoderJobName || "").trim();
      if (!jobName) continue;

      try {
        const [job] = await transcoderClient.getJob({name: jobName});
        const state = String(job.state || "").toUpperCase();
        if (state === "SUCCEEDED") {
          await finalizeProcessedPost({postId, postData});
        } else if (state === "FAILED") {
          await doc.ref.set({
            processingStatus: "failed",
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          }, {merge: true});
        }
      } catch (error) {
        logger.warn("Transcoder job poll failed", {
          postId,
          jobName,
          error: error?.message || error,
        });
      }
    }
  },
);
