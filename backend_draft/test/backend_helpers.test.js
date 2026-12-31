const test = require("node:test");
const assert = require("node:assert/strict");

const {
  isValidNotificationType,
  isValidFcmToken,
  isStaleTokenError,
  collectUniqueValidTokens,
  shouldDispatchNotification,
  isAuthorizedLeaveReviewer,
} = require("../fcm_dispatch_helpers");

const {
  getIstDateKey,
  calculateFinalStatus,
  calculateOvertimeMinutes,
  validateCheckInState,
  validateCheckOutState,
  validateGeofence,
  isValidEmployeeId,
} = require("../attendance_authority_helpers");

const {
  STATUS_FORGOT_CHECKOUT,
  CHECKOUT_SOURCE_AUTO,
  CHECKOUT_TYPE_AUTO,
  getAutoCheckoutUtcDate,
  shiftIstDateKey,
  getEligibleDateKeys,
  evaluateAutoCheckoutEligibility,
  buildAutoCheckoutUpdate,
  runAutoCheckoutBatch,
} = require("../auto_checkout_helpers");

test("FCM helpers validate types, deduplicate tokens, and prevent duplicates", () => {
  assert.equal(isValidNotificationType("check_in"), true);
  assert.equal(isValidNotificationType("evil_arbitrary_type"), false);
  assert.equal(isValidFcmToken("short"), false);
  assert.equal(isValidFcmToken("valid_fcm_token_123456"), true);
  assert.equal(isStaleTokenError("messaging/registration-token-not-registered"), true);
  assert.equal(isStaleTokenError("messaging/internal-error"), false);

  const tokens = collectUniqueValidTokens([
    " token_abcdef123456 ",
    "token_abcdef123456",
    "bad",
    null,
    "token_xyz987654321",
  ]);
  assert.deepEqual(tokens, ["token_abcdef123456", "token_xyz987654321"]);

  const seen = new Set(["notif_1"]);
  assert.equal(shouldDispatchNotification("notif_1", seen), false);
  assert.equal(shouldDispatchNotification("notif_2", seen), true);
  assert.equal(shouldDispatchNotification("", seen), false);
});

test("Only admin or manager roles are authorized to review leave", () => {
  assert.equal(isAuthorizedLeaveReviewer("admin"), true);
  assert.equal(isAuthorizedLeaveReviewer("Manager"), true);
  assert.equal(isAuthorizedLeaveReviewer("employee"), false);
  assert.equal(isAuthorizedLeaveReviewer(""), false);
  assert.equal(isAuthorizedLeaveReviewer(null), false);
});

test("Attendance status and overtime match IST policy strictly", () => {
  // 2026-10-20 10:45 IST == 05:15 UTC; 19:00 IST == 13:30 UTC
  const onTimeIn = new Date("2026-10-20T05:15:00Z");
  const lateIn = new Date("2026-10-20T05:16:00Z");
  const onTimeOut = new Date("2026-10-20T13:30:00Z");
  const earlyOut = new Date("2026-10-20T13:29:00Z");
  const overtimeOut = new Date("2026-10-20T14:45:00Z"); // 20:15 IST

  assert.equal(getIstDateKey(onTimeIn), "2026-10-20");
  assert.equal(calculateFinalStatus(onTimeIn, onTimeOut), "FULL DAY");
  assert.equal(calculateFinalStatus(lateIn, overtimeOut), "HALF DAY");
  assert.equal(calculateFinalStatus(onTimeIn, earlyOut), "HALF DAY");
  assert.equal(calculateOvertimeMinutes(overtimeOut), 75);
  assert.equal(calculateOvertimeMinutes(earlyOut), 0);
});

test("Duplicate check-in, duplicate check-out, and unauthorized check-out are rejected", () => {
  assert.equal(validateCheckInState(null).allowed, true);
  assert.equal(validateCheckInState({ checkInTime: "2026-10-20T05:00:00Z" }).allowed, false);

  assert.equal(validateCheckOutState(null, "u1").allowed, false);
  assert.equal(validateCheckOutState({ uid: "u2", checkInTime: "x" }, "u1").allowed, false);
  assert.equal(
    validateCheckOutState({ uid: "u1", checkInTime: "x", checkOutTime: "y" }, "u1").allowed,
    false
  );
  assert.equal(
    validateCheckOutState({ uid: "u1", checkInTime: "x", isAutoCheckout: true }, "u1").allowed,
    false
  );
  assert.equal(validateCheckOutState({ uid: "u1", checkInTime: "x" }, "u1").allowed, true);
});

test("Geofence rejects mock GPS, invalid coordinates, and out-of-range positions", () => {
  assert.equal(
    validateGeofence({
      userLat: 22.7144855,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
      isMocked: true,
    }).valid,
    false
  );
  assert.equal(
    validateGeofence({
      userLat: NaN,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
    }).valid,
    false
  );
  assert.equal(
    validateGeofence({
      userLat: 22.7244855,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
    }).valid,
    false
  );
  assert.equal(
    validateGeofence({
      userLat: 22.7144855,
      userLon: 75.9123616,
      officeLat: 22.7144855,
      officeLon: 75.9123616,
    }).valid,
    true
  );
});

test("Employee ID validation matches existing DD and EMP formats", () => {
  assert.equal(isValidEmployeeId("DDVP203"), true);
  assert.equal(isValidEmployeeId("EMP-A1B2C3"), true);
  assert.equal(isValidEmployeeId("INVALID"), false);
});

test("validateCheckOutState blocks checkoutSource AUTO, checkoutType auto_checkout, and Forgot Checkout", () => {
  assert.equal(
    validateCheckOutState({ uid: "u1", checkInTime: "x", checkoutSource: "AUTO" }, "u1").allowed,
    false
  );
  assert.equal(
    validateCheckOutState({ uid: "u1", checkInTime: "x", checkoutType: "auto_checkout" }, "u1").allowed,
    false
  );
  assert.equal(
    validateCheckOutState({ uid: "u1", checkInTime: "x", status: "Forgot Checkout" }, "u1").allowed,
    false
  );
});

test("Auto-checkout IST timezone boundaries, catch-up lookback, and exact 22:00 IST timestamp", () => {
  // 2026-12-30 22:00:00 IST == 2026-12-30 16:30:00 UTC
  assert.equal(
    getAutoCheckoutUtcDate("2026-12-30").toISOString(),
    "2026-12-30T16:30:00.000Z"
  );
  // Invalid calendar dates rejected
  assert.equal(getAutoCheckoutUtcDate("2026-02-30"), null);
  assert.equal(getAutoCheckoutUtcDate("2026-13-01"), null);

  // Month/year rollover shift
  assert.equal(shiftIstDateKey("2027-01-01", -1), "2026-12-31");
  assert.equal(shiftIstDateKey("2026-12-31", 1), "2027-01-01");

  // 21:59:59 IST -> today NOT eligible yet
  const beforeCutoff = new Date("2026-12-30T16:29:59Z");
  const keysBefore = getEligibleDateKeys({ now: beforeCutoff, lookbackDays: 7 });
  assert.equal(keysBefore.includes("2026-12-30"), false);
  assert.equal(keysBefore.includes("2026-12-29"), true);
  assert.equal(keysBefore.length, 7);

  // 22:00:00 IST -> today IS eligible
  const atCutoff = new Date("2026-12-30T16:30:00Z");
  const keysAt = getEligibleDateKeys({ now: atCutoff, lookbackDays: 7 });
  assert.equal(keysAt.includes("2026-12-30"), true);
  assert.equal(keysAt.length, 8);

  // IST midnight rollover: 2026-12-31 00:30 IST == 2026-12-30 19:00 UTC
  const afterMidnightIst = new Date("2026-12-30T19:00:00Z");
  const keysAfterMidnight = getEligibleDateKeys({ now: afterMidnightIst, lookbackDays: 7 });
  assert.equal(keysAfterMidnight.includes("2026-12-30"), true);
  assert.equal(keysAfterMidnight.includes("2026-12-31"), false);
});

test("Auto-checkout closes open breaks, computes estimated hours with zero overtime, and preserves 10 PM timestamp on delayed runs", () => {
  // Check-in: 2026-12-30 10:30 AM IST (05:00 UTC)
  // Break: 13:00 IST - 13:45 IST (45 min) + open break from 17:00 IST (closed at 22:00 IST = 5h)
  // Total elapsed: 11h 30m; total breaks: 5h 45m -> net estimated work: 05h 45m
  const record = {
    uid: "u1",
    employeeId: "EMP001",
    date: "2026-12-30",
    status: "Working",
    checkInTime: new Date("2026-12-30T05:00:00Z"),
    checkOutTime: null,
    breaks: [
      {
        startTime: new Date("2026-12-30T07:30:00Z"),
        endTime: new Date("2026-12-30T08:15:00Z"),
      },
      {
        startTime: new Date("2026-12-30T11:30:00Z"),
        endTime: null,
      },
    ],
  };

  // Delayed catch-up execution next morning at 06:30 IST (01:00 UTC on Dec 31)
  const delayedNow = new Date("2026-12-31T01:00:00Z");
  const built = buildAutoCheckoutUpdate(record, {
    now: delayedNow,
    runType: "morning_sweep",
  });

  assert.equal(built.eligible, true);
  assert.equal(built.update.checkOutTime.toISOString(), "2026-12-30T16:30:00.000Z");
  assert.equal(built.update.checkOut.toISOString(), "2026-12-30T16:30:00.000Z");
  assert.equal(built.update.autoCheckoutAt.toISOString(), "2026-12-30T16:30:00.000Z");
  assert.equal(built.update.status, STATUS_FORGOT_CHECKOUT);
  assert.equal(built.update.isAutoCheckout, true);
  assert.equal(built.update.checkoutType, CHECKOUT_TYPE_AUTO);
  assert.equal(built.update.checkoutSource, CHECKOUT_SOURCE_AUTO);
  assert.equal(built.update.payrollRequiresReview, true);
  assert.equal(built.update.isOnBreak, false);
  assert.equal(built.update.extraTimeMinutes, 0);
  assert.equal(built.update.overtimeMinutes, 0);
  assert.equal(built.update.extraTime, "+00h 00m");
  assert.equal(built.update.workingHours, "05h 45m");
  assert.equal(built.update.totalBreakMinutes, 345);
  assert.equal(
    built.update.breaks[1].endTime.toISOString(),
    "2026-12-30T16:30:00.000Z"
  );
});

test("Auto-checkout skips missing check-in, manual checkout, holidays, week-offs, leave, and records outside lookback", () => {
  const now = new Date("2026-12-30T17:00:00Z"); // 22:30 IST

  assert.equal(
    evaluateAutoCheckoutEligibility({ date: "2026-12-30", status: "Absent" }, { now }).eligible,
    false
  );
  assert.equal(
    evaluateAutoCheckoutEligibility(
      {
        date: "2026-12-30",
        status: "FULL DAY",
        checkInTime: new Date("2026-12-30T05:00:00Z"),
        checkOutTime: new Date("2026-12-30T13:30:00Z"),
        checkoutSource: "MANUAL",
      },
      { now }
    ).eligible,
    false
  );
  assert.equal(
    evaluateAutoCheckoutEligibility(
      {
        date: "2026-12-30",
        status: "Week Off",
        isWeekOff: true,
        checkInTime: new Date("2026-12-30T05:00:00Z"),
      },
      { now }
    ).eligible,
    false
  );
  assert.equal(
    evaluateAutoCheckoutEligibility(
      {
        date: "2026-12-30",
        status: "Office Leave",
        isCompanyLeave: true,
      },
      { now }
    ).eligible,
    false
  );
  assert.equal(
    evaluateAutoCheckoutEligibility(
      {
        date: "2026-12-30",
        status: "Leave",
        leaveStatus: "Approved",
      },
      { now }
    ).eligible,
    false
  );
  // Outside 7-day lookback window
  assert.equal(
    evaluateAutoCheckoutEligibility(
      {
        date: "2026-12-20",
        status: "Working",
        checkInTime: new Date("2026-12-20T05:00:00Z"),
      },
      { now, lookbackDays: 7 }
    ).reason,
    "outside_lookback_window"
  );
  // Check-in after 10 PM IST cutoff
  assert.equal(
    evaluateAutoCheckoutEligibility(
      {
        date: "2026-12-30",
        status: "Working",
        checkInTime: new Date("2026-12-30T16:45:00Z"),
      },
      { now }
    ).reason,
    "checkin_after_cutoff"
  );
});

test("runAutoCheckoutBatch processes multiple employees idempotently and never overwrites manual checkout", async () => {
  const store = new Map([
    [
      "EMP1_2026-12-30",
      {
        uid: "u1",
        employeeId: "EMP1",
        date: "2026-12-30",
        status: "Working",
        checkInTime: new Date("2026-12-30T05:00:00Z"), // 10:30 IST
        checkOutTime: null,
        breaks: [],
      },
    ],
    [
      "EMP2_2026-12-30",
      {
        uid: "u2",
        employeeId: "EMP2",
        date: "2026-12-30",
        status: "Working",
        checkInTime: new Date("2026-12-30T05:30:00Z"), // 11:00 IST
        checkOutTime: null,
        breaks: [],
      },
    ],
    [
      "EMP3_2026-12-30",
      {
        uid: "u3",
        employeeId: "EMP3",
        date: "2026-12-30",
        status: "FULL DAY",
        checkInTime: new Date("2026-12-30T05:00:00Z"),
        checkOutTime: new Date("2026-12-30T13:30:00Z"),
        checkoutSource: "MANUAL",
        workingHours: "08h 30m",
        breaks: [],
      },
    ],
  ]);

  const makeSnap = (id) => ({
    id,
    exists: store.has(id),
    ref: { id },
    data: () => ({ ...store.get(id) }),
  });

  const fakeDb = {
    collection: () => ({
      where: (field, op, value) => ({
        get: async () => ({
          docs: Array.from(store.entries())
            .filter(([, data]) => data[field] === value)
            .map(([id]) => makeSnap(id)),
        }),
      }),
    }),
    runTransaction: async (fn) => {
      const tx = {
        get: async (ref) => makeSnap(ref.id),
        update: (ref, patch) => {
          store.set(ref.id, { ...store.get(ref.id), ...patch });
        },
      };
      return fn(tx);
    },
  };

  const now = new Date("2026-12-30T16:30:00Z"); // exact 22:00 IST
  const run1 = await runAutoCheckoutBatch({ db: fakeDb, now, runType: "primary" });
  assert.equal(run1.finalized, 2);
  assert.equal(run1.skipped, 1);
  assert.equal(run1.errors, 0);
  assert.equal(store.get("EMP1_2026-12-30").workingHours, "11h 30m");
  assert.equal(store.get("EMP2_2026-12-30").workingHours, "11h 00m");
  assert.equal(store.get("EMP3_2026-12-30").status, "FULL DAY");
  assert.equal(store.get("EMP3_2026-12-30").checkoutSource, "MANUAL");

  // Duplicate / catch-up run is strictly idempotent
  const run2 = await runAutoCheckoutBatch({
    db: fakeDb,
    now: new Date("2026-12-30T18:00:00Z"),
    runType: "catch_up",
  });
  assert.equal(run2.finalized, 0);
  assert.equal(run2.skipped, 3);
  assert.equal(store.get("EMP1_2026-12-30").checkOutTime.toISOString(), "2026-12-30T16:30:00.000Z");
  assert.equal(store.get("EMP3_2026-12-30").checkOutTime.toISOString(), "2026-12-30T13:30:00.000Z");

  // Concurrent primary + catch-up execution finalize each record once
  store.set("EMP4_2026-12-30", {
    uid: "u4",
    employeeId: "EMP4",
    date: "2026-12-30",
    status: "Working",
    checkInTime: new Date("2026-12-30T05:00:00Z"),
    checkOutTime: null,
    breaks: [],
  });
  const [c1, c2] = await Promise.all([
    runAutoCheckoutBatch({ db: fakeDb, now, runType: "primary" }),
    runAutoCheckoutBatch({ db: fakeDb, now, runType: "catch_up" }),
  ]);
  assert.equal(c1.finalized + c2.finalized, 1);
});
