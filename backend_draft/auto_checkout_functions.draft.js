/**
 * Non-Deploying Draft: Firebase Cloud Functions v2 Scheduled Auto-Checkout
 *
 * Policy: Option A — Fixed 10:00 PM IST (`Asia/Kolkata`).
 *
 * INTEGRATION TARGET:
 * Merge into the authoritative Functions repository at:
 *   `dot_shot_admin/functions/index.js`
 *
 * BEFORE MERGING & DEPLOYING:
 * 1. Check `dot_shot_admin` for any pre-existing `auto_checkout.js`,
 *    `.github/workflows/auto_checkout.yml`, or legacy scheduled function so
 *    there are NO duplicate/conflicting schedulers.
 * 2. Ensure `firebase-functions >= 5.0.0` and `firebase-admin >= 12.0.0`.
 * 3. Copy `auto_checkout_helpers.js` (and `attendance_authority_helpers.js`)
 *    into `dot_shot_admin/functions/` alongside `index.js`.
 * 4. Verify in Firebase Emulator Suite before explicit deployment approval.
 */

const { onSchedule } = require("firebase-functions/v2/scheduler");
const admin = require("firebase-admin");
const {
  AUTO_CHECKOUT_TIMEZONE,
  DEFAULT_CATCHUP_LOOKBACK_DAYS,
  runAutoCheckoutBatch,
} = require("./auto_checkout_helpers");

if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();
const timestampFactory = (date) => admin.firestore.Timestamp.fromDate(date);
const serverTimestampFactory = () => admin.firestore.FieldValue.serverTimestamp();

/**
 * Primary daily scheduler: runs at exactly 10:00 PM IST (22:00 Asia/Kolkata).
 */
exports.autoCheckoutDailyIst = onSchedule(
  {
    schedule: "0 22 * * *",
    timeZone: AUTO_CHECKOUT_TIMEZONE,
    retryCount: 3,
    minBackoffSeconds: 60,
    maxBackoffSeconds: 600,
    memory: "256MiB",
    timeoutSeconds: 300,
  },
  async () => {
    const summary = await runAutoCheckoutBatch({
      db,
      now: new Date(),
      lookbackDays: DEFAULT_CATCHUP_LOOKBACK_DAYS,
      runType: "primary",
      timestampFactory,
      serverTimestampFactory,
      logger: console,
    });

    await db
      .collection("auto_checkout_runs")
      .doc(`primary_${summary.eligibleDateKeys[summary.eligibleDateKeys.length - 1] || "none"}`)
      .set(
        {
          ...summary,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

    console.log("[autoCheckoutDailyIst] Summary:", JSON.stringify(summary));
  }
);

/**
 * Catch-up scheduler: runs at 22:15, 22:45, 23:15, and 23:45 IST to recover
 * from any failed/delayed primary execution (with a next-morning sweep at
 * 06:30 IST handled by `autoCheckoutMorningSweepIst`).
 *
 * Always stamps each record with THAT attendance date's exact 22:00:00 IST
 * timestamp (never the delayed catch-up execution time). Safe to run
 * repeatedly because every write executes inside a Firestore transaction.
 */
exports.autoCheckoutCatchUpIst = onSchedule(
  {
    schedule: "15,45 22,23 * * *",
    timeZone: AUTO_CHECKOUT_TIMEZONE,
    retryCount: 2,
    minBackoffSeconds: 120,
    memory: "256MiB",
    timeoutSeconds: 300,
  },
  async () => {
    const summary = await runAutoCheckoutBatch({
      db,
      now: new Date(),
      lookbackDays: DEFAULT_CATCHUP_LOOKBACK_DAYS,
      runType: "catch_up",
      timestampFactory,
      serverTimestampFactory,
      logger: console,
    });

    console.log("[autoCheckoutCatchUpIst] Summary:", JSON.stringify(summary));
  }
);

/**
 * Next-day morning safety sweep (06:30 IST) for any missed prior-day records
 * within the 7-day catch-up window.
 */
exports.autoCheckoutMorningSweepIst = onSchedule(
  {
    schedule: "30 6 * * *",
    timeZone: AUTO_CHECKOUT_TIMEZONE,
    retryCount: 2,
    minBackoffSeconds: 120,
    memory: "256MiB",
    timeoutSeconds: 300,
  },
  async () => {
    const summary = await runAutoCheckoutBatch({
      db,
      now: new Date(),
      lookbackDays: DEFAULT_CATCHUP_LOOKBACK_DAYS,
      runType: "morning_sweep",
      timestampFactory,
      serverTimestampFactory,
      logger: console,
    });

    console.log("[autoCheckoutMorningSweepIst] Summary:", JSON.stringify(summary));
  }
);
