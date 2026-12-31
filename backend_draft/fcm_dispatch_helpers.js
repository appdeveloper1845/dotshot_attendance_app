/**
 * Pure backend helper module for hardened FCM dispatch & deduplication.
 *
 * NOTE:
 * The project's authoritative Firebase Cloud Functions live in
 * `dot_shot_admin/functions/index.js`. Do NOT deploy a second competing
 * Functions codebase. Review and integrate these helpers into that file
 * once approved.
 */

const ALLOWED_NOTIFICATION_TYPES = new Set([
  "attendance",
  "break",
  "leave",
  "eod",
  "task",
  "profile",
  "login",
  "logout",
  "user",
  "system",
  "check_in",
  "check_out",
  "break_started",
  "work_resumed",
  "task_added",
  "task_updated",
  "leave_request",
  "leave_request_updated",
  "eod_updated",
  "eod_sent",
  "profile_updated",
  "face_registration",
  "signup",
  "late_arrival",
  "late_arrival_message",
  "late_arrival_approved",
  "late_arrival_rejected",
]);

const STALE_TOKEN_ERROR_CODES = new Set([
  "messaging/invalid-registration-token",
  "messaging/registration-token-not-registered",
]);

function isValidNotificationType(type) {
  if (typeof type !== "string") return false;
  return ALLOWED_NOTIFICATION_TYPES.has(type.trim().toLowerCase());
}

function isValidFcmToken(token) {
  return typeof token === "string" && token.trim().length > 10;
}

function isStaleTokenError(errorCode) {
  return typeof errorCode === "string" && STALE_TOKEN_ERROR_CODES.has(errorCode);
}

/**
 * Deduplicates tokens and drops invalid/empty values.
 */
function collectUniqueValidTokens(rawTokens) {
  const unique = new Set();
  if (!Array.isArray(rawTokens)) return [];
  for (const t of rawTokens) {
    if (isValidFcmToken(t)) {
      unique.add(t.trim());
    }
  }
  return Array.from(unique);
}

/**
 * Determines whether a notification event should be dispatched based on
 * previously dispatched event IDs (idempotency guard against duplicate retries).
 */
function shouldDispatchNotification(notificationId, dispatchedIds) {
  if (!notificationId || typeof notificationId !== "string") return false;
  const cleanId = notificationId.trim();
  if (!cleanId) return false;
  if (dispatchedIds && typeof dispatchedIds.has === "function" && dispatchedIds.has(cleanId)) {
    return false;
  }
  return true;
}

/**
 * Authorizes leave approval/rejection strictly for admin or manager roles.
 */
function isAuthorizedLeaveReviewer(role) {
  if (typeof role !== "string") return false;
  const clean = role.trim().toLowerCase();
  return clean === "admin" || clean === "manager";
}

module.exports = {
  ALLOWED_NOTIFICATION_TYPES,
  STALE_TOKEN_ERROR_CODES,
  isValidNotificationType,
  isValidFcmToken,
  isStaleTokenError,
  collectUniqueValidTokens,
  shouldDispatchNotification,
  isAuthorizedLeaveReviewer,
};
