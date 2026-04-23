const admin = require('firebase-admin');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { setGlobalOptions } = require('firebase-functions/v2/options');
const { logger } = require('firebase-functions');

admin.initializeApp();
setGlobalOptions({ maxInstances: 10, region: 'asia-south1' });

exports.sendNotificationPush = onDocumentCreated(
  'notifications/{notificationId}',
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;

    const notificationId = event.params.notificationId;
    const notificationData = snapshot.data() || {};
    const userId = (notificationData.userId || '').toString().trim();

    if (!userId) {
      logger.warn('Notification missing userId', { notificationId });
      return;
    }

    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    if (!userDoc.exists) {
      logger.warn('User not found for notification', { notificationId, userId });
      return;
    }

    const userData = userDoc.data() || {};
    const rawTokens = Array.isArray(userData.fcmTokens) ? userData.fcmTokens : [];
    const tokens = rawTokens
      .map((token) => (token || '').toString().trim())
      .filter((token) => token.length > 0);

    if (tokens.length === 0) {
      logger.info('No FCM tokens available for user', { userId });
      await snapshot.ref.set(
        {
          pushSkipped: true,
          pushSkippedReason: 'no_tokens',
          pushProcessedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
      return;
    }

    const title = (notificationData.title || 'Tevent').toString();
    const body = (notificationData.message || 'You have a new notification.').toString();
    const requestId = (notificationData.requestId || '').toString();
    const type = (notificationData.type || '').toString();
    const vendorDisplayName = (
      notificationData.vendorName ||
      notificationData.title ||
      'Tevent'
    ).toString();

    const message = {
      tokens,
      notification: {
        title,
        body,
      },
      data: {
        notificationId,
        userId,
        requestId,
        type,
        title,
        body,
        vendorDisplayName,
        click_action: 'FLUTTER_NOTIFICATION_CLICK',
      },
      android: {
        priority: 'high',
        notification: {
          channelId: 'tevent_alerts',
          sound: 'default',
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
            badge: 1,
          },
        },
      },
    };

    const result = await admin.messaging().sendEachForMulticast(message);

    logger.info('Push send result', {
      notificationId,
      successCount: result.successCount,
      failureCount: result.failureCount,
    });

    const invalidTokens = [];
    result.responses.forEach((response, index) => {
      if (!response.success) {
        const code = response.error?.code || '';
        if (
          code === 'messaging/registration-token-not-registered' ||
          code === 'messaging/invalid-registration-token'
        ) {
          invalidTokens.push(tokens[index]);
        }
      }
    });

    const updates = {
      pushSentAt: admin.firestore.FieldValue.serverTimestamp(),
      pushSuccessCount: result.successCount,
      pushFailureCount: result.failureCount,
    };

    if (invalidTokens.length > 0) {
      await admin
        .firestore()
        .collection('users')
        .doc(userId)
        .set(
          {
            fcmTokens: admin.firestore.FieldValue.arrayRemove(...invalidTokens),
            fcmTokenCleanupAt: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true },
        );
      updates.invalidTokensRemoved = invalidTokens.length;
    }

    await snapshot.ref.set(updates, { merge: true });
  },
);
