#!/usr/bin/env node

/*
 * Firestore schema migration:
 * - users: normalize fields, rename profilepic -> profileImage, remove role/userId,
 *   add roles: [vendor|planner|host]
 * - create root collections: vendors, planners, hosts
 *
 * Usage:
 *   node scripts/migrate-firestore-schema.js --dry-run
 *   node scripts/migrate-firestore-schema.js --commit
 *
 * Environment:
 *   GOOGLE_APPLICATION_CREDENTIALS=<path-to-service-account.json>
 *   FIREBASE_PROJECT_ID=<project-id> (optional if service account includes it)
 */

const admin = require('firebase-admin');

const args = new Set(process.argv.slice(2));
const isCommit = args.has('--commit');
const isDryRun = !isCommit || args.has('--dry-run');

const ROLE_VENDOR = 'vendor';
const ROLE_PLANNER = 'planner';
const ROLE_HOST = 'host';

function normalizeRole(rawRole) {
  if (!rawRole || typeof rawRole !== 'string') {
    return null;
  }

  const normalized = rawRole.trim().toLowerCase();

  if (normalized === 'eventplanner' || normalized === 'event planner') {
    return ROLE_PLANNER;
  }

  if (normalized === 'vendor') {
    return ROLE_VENDOR;
  }

  if (normalized === 'eventhoster' || normalized === 'event hoster' || normalized === 'host' || normalized === 'event host') {
    return ROLE_HOST;
  }

  return null;
}

function normalizeRolesArray(rawRoles) {
  if (!Array.isArray(rawRoles)) {
    return [];
  }

  const out = [];
  for (const item of rawRoles) {
    if (typeof item !== 'string') {
      continue;
    }

    const normalized = normalizeRole(item) || item.trim().toLowerCase();
    if (!normalized) {
      continue;
    }

    if (!out.includes(normalized)) {
      out.push(normalized);
    }
  }

  return out;
}

function uniqueSorted(values) {
  return [...new Set(values)].sort();
}

function pickUserName(userData, docId) {
  if (typeof userData.name === 'string' && userData.name.trim().length > 0) {
    return userData.name.trim();
  }

  if (typeof userData.email === 'string' && userData.email.includes('@')) {
    return userData.email.split('@')[0];
  }

  return `user_${docId}`;
}

function preferExisting(existingValue, fallbackValue) {
  if (existingValue === undefined || existingValue === null) {
    return fallbackValue;
  }
  return existingValue;
}

function buildVendorPayload(existingData, base) {
  const name = preferExisting(existingData?.name, base.name);
  const serviceType = preferExisting(existingData?.serviceType, '');

  return {
    userId: base.userId,
    name,
    serviceType,
    priceRange: preferExisting(existingData?.priceRange, 0),
    location: preferExisting(existingData?.location, ''),
    rating: preferExisting(existingData?.rating, 0),
    image: preferExisting(existingData?.image, ''),
    // Compatibility fields for current app UI.
    businessName: preferExisting(existingData?.businessName, name),
    category: preferExisting(existingData?.category, serviceType),
    isActive: preferExisting(existingData?.isActive, true),
  };
}

function buildPlannerPayload(existingData, base) {
  return {
    userId: base.userId,
    name: preferExisting(existingData?.name, base.name),
    experience: preferExisting(existingData?.experience, 0),
    rating: preferExisting(existingData?.rating, 0),
    location: preferExisting(existingData?.location, ''),
  };
}

function buildHostPayload(existingData, base) {
  return {
    userId: base.userId,
    name: preferExisting(existingData?.name, base.name),
    organization: preferExisting(existingData?.organization, ''),
  };
}

async function ensureFirebase() {
  if (!admin.apps.length) {
    const projectId = process.env.FIREBASE_PROJECT_ID;
    admin.initializeApp(projectId ? { projectId } : undefined);
  }

  return admin.firestore();
}

async function runMigration() {
  const db = await ensureFirebase();

  const summary = {
    dryRun: isDryRun,
    totalUsersProcessed: 0,
    usersUpdated: 0,
    vendorsCreated: 0,
    plannersCreated: 0,
    hostsCreated: 0,
    errors: [],
  };

  if (isDryRun) {
    console.log('Running in DRY RUN mode. No writes will be committed.');
    console.log('Pass --commit to execute writes.');
  } else {
    console.log('Running in COMMIT mode. Writes will be applied.');
  }

  const usersSnapshot = await db.collection('users').get();
  summary.totalUsersProcessed = usersSnapshot.size;

  const bulkWriter = isDryRun ? null : db.bulkWriter();

  if (bulkWriter) {
    bulkWriter.onWriteError((error) => {
      console.error('BulkWriter error:', error.documentRef.path, error.message);
      return false;
    });
  }

  for (const userDoc of usersSnapshot.docs) {
    const userId = userDoc.id;

    try {
      const userData = userDoc.data() || {};
      const normalizedFromRole = normalizeRole(userData.role);
      const normalizedFromRoles = normalizeRolesArray(userData.roles);
      const roles = uniqueSorted([
        ...normalizedFromRoles,
        ...(normalizedFromRole ? [normalizedFromRole] : []),
      ]);

      const userUpdate = {
        roles,
      };

      if (typeof userData.name === 'string' && userData.name.trim().length > 0) {
        userUpdate.name = userData.name.trim();
      }

      if (typeof userData.email === 'string' && userData.email.trim().length > 0) {
        userUpdate.email = userData.email.trim().toLowerCase();
      }

      if (typeof userData.mobile === 'string' && userData.mobile.trim().length > 0) {
        userUpdate.mobile = userData.mobile.trim();
      } else if (typeof userData.mobile === 'number') {
        userUpdate.mobile = String(userData.mobile);
      }

      if (userData.createdAt !== undefined) {
        userUpdate.createdAt = userData.createdAt;
      }

      if (typeof userData.profileImage === 'string' && userData.profileImage.trim().length > 0) {
        userUpdate.profileImage = userData.profileImage.trim();
      } else if (typeof userData.profilepic === 'string' && userData.profilepic.trim().length > 0) {
        userUpdate.profileImage = userData.profilepic.trim();
      }

      userUpdate.role = admin.firestore.FieldValue.delete();
      userUpdate.userId = admin.firestore.FieldValue.delete();
      if (userData.profilepic !== undefined) {
        userUpdate.profilepic = admin.firestore.FieldValue.delete();
      }

      if (!isDryRun) {
        bulkWriter.set(userDoc.ref, userUpdate, { merge: true });
      }
      summary.usersUpdated += 1;

      const baseIdentity = {
        userId,
        name: pickUserName(userData, userId),
      };

      if (roles.includes(ROLE_VENDOR)) {
        const vendorRef = db.collection('vendors').doc(userId);
        const vendorExisting = await vendorRef.get();
        const vendorPayload = buildVendorPayload(
          vendorExisting.exists ? vendorExisting.data() : null,
          baseIdentity,
        );

        if (!isDryRun) {
          bulkWriter.set(vendorRef, vendorPayload, { merge: true });
        }

        if (!vendorExisting.exists) {
          summary.vendorsCreated += 1;
        }
      }

      if (roles.includes(ROLE_PLANNER)) {
        const plannerRef = db.collection('planners').doc(userId);
        const plannerExisting = await plannerRef.get();
        const plannerPayload = buildPlannerPayload(
          plannerExisting.exists ? plannerExisting.data() : null,
          baseIdentity,
        );

        if (!isDryRun) {
          bulkWriter.set(plannerRef, plannerPayload, { merge: true });
        }

        if (!plannerExisting.exists) {
          summary.plannersCreated += 1;
        }
      }

      if (roles.includes(ROLE_HOST)) {
        const hostRef = db.collection('hosts').doc(userId);
        const hostExisting = await hostRef.get();
        const hostPayload = buildHostPayload(
          hostExisting.exists ? hostExisting.data() : null,
          baseIdentity,
        );

        if (!isDryRun) {
          bulkWriter.set(hostRef, hostPayload, { merge: true });
        }

        if (!hostExisting.exists) {
          summary.hostsCreated += 1;
        }
      }
    } catch (error) {
      summary.errors.push({ userId, message: error?.message || String(error) });
    }
  }

  if (bulkWriter) {
    await bulkWriter.close();
  }

  return summary;
}

runMigration()
  .then((summary) => {
    console.log('\nMigration Summary');
    console.log('=================');
    console.log(`Mode: ${summary.dryRun ? 'DRY RUN' : 'COMMIT'}`);
    console.log(`Total users processed: ${summary.totalUsersProcessed}`);
    console.log(`Users normalized: ${summary.usersUpdated}`);
    console.log(`Vendors created: ${summary.vendorsCreated}`);
    console.log(`Planners created: ${summary.plannersCreated}`);
    console.log(`Hosts created: ${summary.hostsCreated}`);
    console.log(`Errors encountered: ${summary.errors.length}`);

    if (summary.errors.length > 0) {
      console.log('\nError Details');
      console.log('-------------');
      for (const entry of summary.errors) {
        console.log(`${entry.userId}: ${entry.message}`);
      }
    }
  })
  .catch((error) => {
    console.error('Migration failed:', error);
    process.exitCode = 1;
  });
