# Backend Security Draft (Non-Deploying)

The authoritative Firebase Cloud Functions codebase **already exists** in the companion admin repository:
- `dot_shot_admin/functions/index.js` (Node 18, `firebase-admin ^12.0.0`, `firebase-functions ^5.0.0`)
- Existing triggers: `sendAdminNotification`, `sendUserNotification`, `onAttendanceWritten`, `onLeaveRequestWritten`, `onEodReportWritten`, `onTaskWritten`, `onUserWritten`

**Do NOT deploy a second competing Functions codebase from this repository.**

## Included Pure Helper Modules
- `fcm_dispatch_helpers.js`: notification type allowlist, token validation/deduplication, stale token classification, idempotency guard, and leave reviewer role authorization.
- `attendance_authority_helpers.js`: IST shift rules (`10:30 AM`, `10:45 AM` cutoff, `07:00 PM` end, `480` min shift, `45` min break), Haversine `50 m` geofence + mock GPS rejection, duplicate check-in/check-out guards, auto-checkout conflict guard, and employee ID validation.
- `auto_checkout_helpers.js`: Fixed 10:00 PM IST (`Asia/Kolkata`) automatic checkout policy helpers — exact `22:00:00 IST` timestamp builder, 7-day catch-up window, holiday/week-off/leave/manual-checkout guards, open-break closer, zero overtime enforcement, `payrollRequiresReview: true`, and transaction-safe idempotent `runAutoCheckoutBatch`.
- `auto_checkout_functions.draft.js`: Non-deploying Firebase Functions v2 `onSchedule` draft (`autoCheckoutDailyIst`, `autoCheckoutCatchUpIst`, `autoCheckoutMorningSweepIst`).
- `test/backend_helpers.test.js`: unit tests using Node's built-in `node:test` runner (`node --test`).

## Planned Integration Into `dot_shot_admin/functions/index.js`
1. Merge `fcm_dispatch_helpers.js` into `sendAdminNotification` / `sendUserNotification`.
2. Deduplicate notification creation so Employee App client writes and `onAttendanceWritten` / `onEodReportWritten` / `onTaskWritten` / `onLeaveRequestWritten` triggers do not generate duplicate `admin_notifications`.
3. Align `onEodReportWritten` (`hours` vs `hoursWorked`) and `onLeaveRequestWritten` (`selectedDates` vs `startDate`/`endDate`).
4. Add callable HTTPS Functions (with App Check enforcement) for server-authoritative check-in, check-out, leave review, and unique employee ID assignment.
5. Reconcile `storage.rules` profile image filename pattern: Employee App writes `profile_images/{uid}.jpg` while Admin App writes `profile_images/{uid}_{timestamp}.jpg`.
6. Before merging `auto_checkout_functions.draft.js`, verify `dot_shot_admin` has no conflicting `auto_checkout.js`, `.github/workflows/auto_checkout.yml`, or legacy scheduled checkout job. Then wire up `autoCheckoutDailyIst`, `autoCheckoutCatchUpIst`, and `autoCheckoutMorningSweepIst` and verify with Firebase Emulator Suite before deploying.
