/**
 * Pure, transaction-safe Fixed 10:00 PM IST Automatic Checkout helpers.
 *
 * Policy (Option A — Fixed 10:00 PM IST):
 * - Timezone: Asia/Kolkata (IST, UTC+05:30, no DST).
 * - Scheduled checkout timestamp: EXACTLY 22:00:00.000 IST (16:30:00.000 UTC)
 *   for the record's own attendance date (`record.date`), NEVER execution time.
 * - Overtime / extra time: strictly 0 (`+00h 00m`).
 * - Duration: estimated `(22:00 IST - checkInTime) - recordedBreaks` with
 *   `payrollRequiresReview: true` so payroll excludes it from verified totals.
 * - Catch-up window: default 7 days (idempotent, transaction-safe).
 *
 * NOTE: Merge with `dot_shot_admin/functions/index.js` — do NOT deploy a
 * second competing Functions codebase from the Employee App repository.
 */

const { getIstDateKey } = require("./attendance_authority_helpers");

const AUTO_CHECKOUT_TIMEZONE = "Asia/Kolkata";
const AUTO_CHECKOUT_HOUR_IST = 22;
const AUTO_CHECKOUT_MINUTE_IST = 0;
const DEFAULT_CATCHUP_LOOKBACK_DAYS = 7;

const STATUS_FORGOT_CHECKOUT = "Forgot Checkout";
const CHECKOUT_TYPE_AUTO = "auto_checkout";
const CHECKOUT_SOURCE_AUTO = "AUTO";
const CHECKOUT_SOURCE_MANUAL = "MANUAL";
const AUTO_CHECKOUT_REASON = "missed_checkout_10pm_ist";

const NON_WORKING_STATUSES = new Set([
  "week off",
  "office leave",
  "public holiday",
  "emergency leave",
  "custom leave",
  "leave",
  "absent",
]);

const YMD_REGEX = /^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/;

/**
 * Converts a Firestore Timestamp, Date, or ISO string to a JS Date (or null).
 */
function toDateOrNull(val) {
  if (!val) return null;
  if (val instanceof Date) {
    return Number.isNaN(val.getTime()) ? null : val;
  }
  if (typeof val.toDate === "function") {
    const dt = val.toDate();
    return dt instanceof Date && !Number.isNaN(dt.getTime()) ? dt : null;
  }
  if (typeof val === "string" || typeof val === "number") {
    const dt = new Date(val);
    return Number.isNaN(dt.getTime()) ? null : dt;
  }
  return null;
}

/**
 * Parses `YYYY-MM-DD` strictly and returns the exact UTC Date representing
 * 22:00:00.000 IST (16:30:00.000 UTC) on that calendar date.
 */
function getAutoCheckoutUtcDate(dateKey) {
  if (typeof dateKey !== "string") return null;
  const match = YMD_REGEX.exec(dateKey.trim());
  if (!match) return null;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const check = new Date(Date.UTC(year, month - 1, day, 0, 0, 0, 0));
  if (
    check.getUTCFullYear() !== year ||
    check.getUTCMonth() + 1 !== month ||
    check.getUTCDate() !== day
  ) {
    return null;
  }
  // 22:00:00 IST == 16:30:00 UTC on the same IST date.
  return new Date(Date.UTC(year, month - 1, day, 16, 30, 0, 0));
}

/**
 * Shifts a `YYYY-MM-DD` key by `deltaDays` calendar days safely across month,
 * year, and leap-year boundaries.
 */
function shiftIstDateKey(dateKey, deltaDays) {
  const cutoff = getAutoCheckoutUtcDate(dateKey);
  if (!cutoff) return null;
  const shifted = new Date(cutoff.getTime() + deltaDays * 24 * 60 * 60 * 1000);
  return getIstDateKey(shifted);
}

/**
 * Returns IST `YYYY-MM-DD` keys whose 22:00:00 IST deadline has passed at `now`,
 * bounded by `lookbackDays` (default 7 days). Ordered oldest -> newest.
 */
function getEligibleDateKeys({
  now = new Date(),
  lookbackDays = DEFAULT_CATCHUP_LOOKBACK_DAYS,
} = {}) {
  const nowDate = toDateOrNull(now);
  if (!nowDate) return [];

  const todayIst = getIstDateKey(nowDate);
  const safeLookback = Math.max(0, Math.floor(lookbackDays));
  const result = [];

  for (let offset = safeLookback; offset >= 0; offset--) {
    const candidate = offset === 0 ? todayIst : shiftIstDateKey(todayIst, -offset);
    if (!candidate) continue;
    const cutoff = getAutoCheckoutUtcDate(candidate);
    if (cutoff && nowDate.getTime() >= cutoff.getTime()) {
      result.push(candidate);
    }
  }
  return result;
}

/**
 * Returns true if the record represents a company holiday, week-off, or leave.
 */
function isNonWorkingCalendarRecord(record) {
  if (!record || typeof record !== "object") return true;
  if (record.isWeekOff === true || record.isCompanyLeave === true) return true;
  const status =
    typeof record.status === "string" ? record.status.trim().toLowerCase() : "";
  if (NON_WORKING_STATUSES.has(status)) return true;
  if (
    typeof record.leaveStatus === "string" &&
    record.leaveStatus.trim().length > 0 &&
    !toDateOrNull(record.checkInTime || record.checkIn)
  ) {
    return true;
  }
  return false;
}

/**
 * Checks whether an attendance record is already finalized manually or by auto.
 */
function isRecordAlreadyFinalized(record) {
  if (!record || typeof record !== "object") return false;
  if (toDateOrNull(record.checkOutTime || record.checkOut)) return true;
  if (record.isAutoCheckout === true) return true;
  const source =
    typeof record.checkoutSource === "string"
      ? record.checkoutSource.trim().toUpperCase()
      : "";
  if (source === CHECKOUT_SOURCE_AUTO || source === CHECKOUT_SOURCE_MANUAL) {
    return true;
  }
  const type =
    typeof record.checkoutType === "string"
      ? record.checkoutType.trim().toLowerCase()
      : "";
  if (type === CHECKOUT_TYPE_AUTO) return true;
  const status =
    typeof record.status === "string" ? record.status.trim().toLowerCase() : "";
  if (status === "forgot checkout" || status === "forgot_checkout") {
    return true;
  }
  return false;
}

/**
 * Evaluates whether a single Firestore attendance document should be finalized
 * by the fixed 10:00 PM IST automatic checkout job.
 */
function evaluateAutoCheckoutEligibility(
  record,
  { now = new Date(), lookbackDays = DEFAULT_CATCHUP_LOOKBACK_DAYS } = {}
) {
  if (!record || typeof record !== "object") {
    return { eligible: false, reason: "missing_record" };
  }

  if (isNonWorkingCalendarRecord(record)) {
    return { eligible: false, reason: "non_working_or_leave" };
  }

  const checkInDate = toDateOrNull(record.checkInTime || record.checkIn);
  if (!checkInDate) {
    return { eligible: false, reason: "missing_check_in" };
  }

  if (toDateOrNull(record.checkOutTime || record.checkOut)) {
    return { eligible: false, reason: "existing_checkout" };
  }

  const source =
    typeof record.checkoutSource === "string"
      ? record.checkoutSource.trim().toUpperCase()
      : "";
  if (source === CHECKOUT_SOURCE_MANUAL) {
    return { eligible: false, reason: "existing_manual_checkout" };
  }

  if (isRecordAlreadyFinalized(record)) {
    return { eligible: false, reason: "already_auto_checked_out" };
  }

  const dateKey =
    typeof record.date === "string" && YMD_REGEX.test(record.date.trim())
      ? record.date.trim()
      : getIstDateKey(checkInDate);

  const cutoffDate = getAutoCheckoutUtcDate(dateKey);
  if (!cutoffDate) {
    return { eligible: false, reason: "invalid_date_key" };
  }

  const nowDate = toDateOrNull(now);
  if (!nowDate) {
    return { eligible: false, reason: "invalid_now" };
  }

  if (nowDate.getTime() < cutoffDate.getTime()) {
    return { eligible: false, reason: "before_10pm_ist_cutoff" };
  }

  const oldestAllowedKey = shiftIstDateKey(
    getIstDateKey(nowDate),
    -Math.max(0, Math.floor(lookbackDays))
  );
  if (oldestAllowedKey && dateKey < oldestAllowedKey) {
    return { eligible: false, reason: "outside_lookback_window" };
  }

  // Ensure check-in date matches record.date in IST and is not after 10 PM IST.
  if (getIstDateKey(checkInDate) !== dateKey) {
    return { eligible: false, reason: "checkin_date_mismatch" };
  }

  if (checkInDate.getTime() > cutoffDate.getTime()) {
    return { eligible: false, reason: "checkin_after_cutoff" };
  }

  return { eligible: true, dateKey, cutoffDate, checkInDate };
}

/**
 * Closes any ongoing break sessions at `cutoffDate` (10:00 PM IST).
 * Returns sanitized breaks array and total break duration in milliseconds.
 */
function closeOpenBreaksAtCutoff(
  rawBreaks,
  cutoffDate,
  { timestampFactory = (d) => d } = {}
) {
  const source = Array.isArray(rawBreaks) ? rawBreaks : [];
  const updatedBreaks = [];
  let totalBreakMs = 0;

  for (const item of source) {
    if (!item || typeof item !== "object") continue;
    const start = toDateOrNull(item.startTime);
    if (!start) continue;

    let end = toDateOrNull(item.endTime);
    if (!end) {
      // Close open break at 22:00 IST; never create negative duration if a
      // break somehow started after the cutoff.
      end =
        start.getTime() > cutoffDate.getTime()
          ? start
          : cutoffDate;
    }

    const diffMs = Math.max(0, end.getTime() - start.getTime());
    totalBreakMs += diffMs;

    updatedBreaks.push({
      startTime: timestampFactory(start),
      endTime: timestampFactory(end),
    });
  }

  return {
    updatedBreaks,
    totalBreakMs,
    totalBreakMinutes: Math.floor(totalBreakMs / 60000),
  };
}

/**
 * Formats duration in milliseconds as `XXh YYm`.
 */
function formatDurationHoursMinutes(durationMs) {
  const totalMinutes = Math.max(0, Math.floor(durationMs / 60000));
  const hours = Math.floor(totalMinutes / 60);
  const minutes = totalMinutes % 60;
  return `${String(hours).padStart(2, "0")}h ${String(minutes).padStart(2, "0")}m`;
}

/**
 * Builds the exact Firestore update payload for automatic checkout at 10 PM IST.
 * Returns `null` if the record is not eligible.
 */
function buildAutoCheckoutUpdate(
  record,
  {
    now = new Date(),
    lookbackDays = DEFAULT_CATCHUP_LOOKBACK_DAYS,
    runType = "scheduled",
    timestampFactory = (d) => d,
    serverTimestampFactory = () => new Date(),
  } = {}
) {
  const check = evaluateAutoCheckoutEligibility(record, { now, lookbackDays });
  if (!check.eligible) {
    return { eligible: false, reason: check.reason, update: null };
  }

  const { dateKey, cutoffDate, checkInDate } = check;
  const rawBreaks = Array.isArray(record.breaks)
    ? record.breaks
    : record.breakSessions;
  const { updatedBreaks, totalBreakMs, totalBreakMinutes } =
    closeOpenBreaksAtCutoff(rawBreaks, cutoffDate, { timestampFactory });

  const netWorkMs = Math.max(
    0,
    cutoffDate.getTime() - checkInDate.getTime() - totalBreakMs
  );
  const workingHours = formatDurationHoursMinutes(netWorkMs);
  const cutoffTimestamp = timestampFactory(cutoffDate);
  const serverNow = serverTimestampFactory();

  const update = {
    checkOut: cutoffTimestamp,
    checkOutTime: cutoffTimestamp,
    workingHours,
    workingMinutes: workingHours,
    status: STATUS_FORGOT_CHECKOUT,
    isAutoCheckout: true,
    checkoutType: CHECKOUT_TYPE_AUTO,
    checkoutSource: CHECKOUT_SOURCE_AUTO,
    autoCheckoutReason: AUTO_CHECKOUT_REASON,
    autoCheckoutScheduledFor: dateKey,
    autoCheckoutAt: cutoffTimestamp,
    autoCheckoutRunType: runType,
    autoCheckoutProcessedAt: serverNow,
    payrollRequiresReview: true,
    isOnBreak: false,
    breakMinutes: totalBreakMinutes,
    totalBreakMinutes,
    breaks: updatedBreaks,
    breakSessions: updatedBreaks,
    // Strictly zero overtime/extra time for automatic checkout.
    extraTimeMinutes: 0,
    overtimeMinutes: 0,
    extraTime: "+00h 00m",
    updatedAt: serverNow,
  };

  return {
    eligible: true,
    dateKey,
    cutoffDate,
    workingHours,
    totalBreakMinutes,
    update,
  };
}

/**
 * Transaction-safe, idempotent batch orchestrator intended to be invoked by
 * Firebase Cloud Scheduler jobs (`autoCheckoutDailyIst` &
 * `autoCheckoutCatchUpIst`).
 *
 * Expects a Firestore-like `db` with `.collection('attendance').where(...).get()`
 * and `.runTransaction(async (tx) => ...)`.
 */
async function runAutoCheckoutBatch({
  db,
  now = new Date(),
  lookbackDays = DEFAULT_CATCHUP_LOOKBACK_DAYS,
  runType = "scheduled",
  timestampFactory = (d) => d,
  serverTimestampFactory = () => new Date(),
  logger = console,
} = {}) {
  const eligibleDateKeys = getEligibleDateKeys({ now, lookbackDays });
  const summary = {
    runType,
    timeZone: AUTO_CHECKOUT_TIMEZONE,
    executedAt: toDateOrNull(now)?.toISOString() ?? null,
    eligibleDateKeys,
    scanned: 0,
    finalized: 0,
    skipped: 0,
    errors: 0,
    skipReasons: {},
    finalizedIds: [],
  };

  const recordSkip = (reason) => {
    summary.skipped += 1;
    summary.skipReasons[reason] = (summary.skipReasons[reason] || 0) + 1;
  };

  for (const dateKey of eligibleDateKeys) {
    let snapshot;
    try {
      snapshot = await db
        .collection("attendance")
        .where("date", "==", dateKey)
        .get();
    } catch (err) {
      summary.errors += 1;
      logger?.error?.(
        `[autoCheckout] Failed querying date=${dateKey}:`,
        err
      );
      continue;
    }

    const docs = snapshot && Array.isArray(snapshot.docs) ? snapshot.docs : [];
    for (const doc of docs) {
      summary.scanned += 1;
      const docRef = doc.ref;
      try {
        const result = await db.runTransaction(async (tx) => {
          const freshSnap = await tx.get(docRef);
          if (!freshSnap || !freshSnap.exists) {
            return { status: "skipped", reason: "missing_record" };
          }
          const freshData =
            typeof freshSnap.data === "function" ? freshSnap.data() : {};
          const built = buildAutoCheckoutUpdate(freshData, {
            now,
            lookbackDays,
            runType,
            timestampFactory,
            serverTimestampFactory,
          });
          if (!built.eligible) {
            return { status: "skipped", reason: built.reason };
          }
          tx.update(docRef, built.update);
          return {
            status: "finalized",
            docId: freshSnap.id || doc.id,
            dateKey: built.dateKey,
            workingHours: built.workingHours,
          };
        });

        if (result.status === "finalized") {
          summary.finalized += 1;
          summary.finalizedIds.push(result.docId);
        } else {
          recordSkip(result.reason || "ineligible");
        }
      } catch (err) {
        summary.errors += 1;
        logger?.error?.(
          `[autoCheckout] Transaction failed for doc=${doc.id}:`,
          err
        );
      }
    }
  }

  return summary;
}

module.exports = {
  AUTO_CHECKOUT_TIMEZONE,
  AUTO_CHECKOUT_HOUR_IST,
  AUTO_CHECKOUT_MINUTE_IST,
  DEFAULT_CATCHUP_LOOKBACK_DAYS,
  STATUS_FORGOT_CHECKOUT,
  CHECKOUT_TYPE_AUTO,
  CHECKOUT_SOURCE_AUTO,
  CHECKOUT_SOURCE_MANUAL,
  AUTO_CHECKOUT_REASON,
  getAutoCheckoutUtcDate,
  shiftIstDateKey,
  getEligibleDateKeys,
  isNonWorkingCalendarRecord,
  isRecordAlreadyFinalized,
  evaluateAutoCheckoutEligibility,
  closeOpenBreaksAtCutoff,
  formatDurationHoursMinutes,
  buildAutoCheckoutUpdate,
  runAutoCheckoutBatch,
};
