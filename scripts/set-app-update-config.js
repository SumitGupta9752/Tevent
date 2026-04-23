#!/usr/bin/env node

/*
 * Set app update config in Firestore at:
 *   app_level_config/global
 *
 * Usage examples:
 *   node set-app-update-config.js --enable
 *   node set-app-update-config.js --disable
 *   node set-app-update-config.js --enable --force
 *   node set-app-update-config.js --enable --url="https://play.google.com/store/apps/details?id=com.Tevent.app"
 *
 * Environment:
 *   GOOGLE_APPLICATION_CREDENTIALS=<service-account-json-path>
 *   FIREBASE_PROJECT_ID=<project-id> (optional)
 */

const admin = require('firebase-admin');

function readArg(name, fallback = '') {
  const prefix = `--${name}=`;
  const match = process.argv.find((arg) => arg.startsWith(prefix));
  if (!match) return fallback;
  return match.slice(prefix.length).trim();
}

async function main() {
  const args = new Set(process.argv.slice(2));

  const enable = args.has('--enable') || args.has('--on');
  const disable = args.has('--disable') || args.has('--off');
  const force = args.has('--force');

  if (!enable && !disable) {
    throw new Error('Pass either --enable or --disable.');
  }

  const projectId = process.env.FIREBASE_PROJECT_ID || undefined;
  if (projectId) {
    admin.initializeApp({ projectId });
  } else {
    admin.initializeApp();
  }

  const defaultUrl = 'https://play.google.com/store/apps/details?id=com.Tevent.app';
  const updateUrl = readArg('url', defaultUrl);
  const title = readArg('title', 'Update available');
  const message = readArg(
    'message',
    'A new version of Tevent is available. Please update now.',
  );

  const payload = {
    update_available_btn: enable,
    update_url: updateUrl,
    update_title: title,
    update_message: message,
    force_update: enable ? force : false,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  };

  const db = admin.firestore();
  await db.collection('app_level_config').doc('global').set(payload, { merge: true });

  console.log('Updated Firestore document: app_level_config/global');
  console.log(JSON.stringify(payload, null, 2));
}

main().catch((error) => {
  console.error('Failed to set app update config.');
  console.error(error?.message || error);
  process.exit(1);
});
