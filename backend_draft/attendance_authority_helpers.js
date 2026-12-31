/**
 * Pure server-authoritative attendance, geofence, and employee ID helpers.
 *
 * Mirrors the exact verified policy shared by:
 * - `dot_shot_digital_attendance/lib/core/utils/attendance_rules.dart`
 * - `dot_shot_admin/lib/core/constants/app_constants.dart`
 *
 * Shift policy (IST, UTC+05:30):
 * - Start: 10:30 AM
 * - Late cutoff: 10:45 AM (<= 10:45 eligible for FULL DAY; >= 10:46 HALF DAY)
 * - End: 07:00 PM (19:00)
 * - Standard working minutes: 480 (8 hours)
 * - Allowed break minutes: 45
 * - Geofence radius: 50.0 m
 */

const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;
const LATE_CUTOFF_MINUTES = 10 * 60 + 45; // 10:45 AM IST
const OFFICE_END_MINUTES = 19 * 60; // 07:00 PM IST
const MAX_GEOFENCE_METERS = 50.0;

function toIstParts(date) {
  const ist = new Date(date.getTime() + IST_OFFSET_MS);
  return {
    year: ist.getUTCFullYear(),
    month: ist.getUTCMonth() + 1,
    day: ist.getUTCDate(),
    hour: ist.getUTCHours(),
    minute: ist.getUTCMinutes(),
    minutesOfDay: ist.getUTCHours() * 60 + ist.getUTCMinutes(),
  };
}

function getIstDateKey(date) {
  const { year, month, day } = toIstParts(date);
  return `${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

function calculateFinalStatus(checkInDate, checkOutDate) {
  if (!checkInDate || !checkOutDate) {
    throw new Error("Both checkInDate and checkOutDate are required.");
  }
  const inParts = toIstParts(checkInDate);
  const outParts = toIstParts(checkOutDate);
  const isLate = inParts.minutesOfDay > LATE_CUTOFF_MINUTES;
  const isEarlyOut = outParts.minutesOfDay < OFFICE_END_MINUTES;
  return isLate || isEarlyOut ? "HALF DAY" : "FULL DAY";
}

function calculateOvertimeMinutes(checkOutDate) {
  if (!checkOutDate) return 0;
  const outParts = toIstParts(checkOutDate);
  const extra = outParts.minutesOfDay - OFFICE_END_MINUTES;
  return extra > 0 ? extra : 0;
}

function validateCheckInState(existingRecord) {
  if (existingRecord && existingRecord.checkInTime) {
    return { allowed: false, reason: "Duplicate check-in rejected." };
  }
  return { allowed: true };
}

function validateCheckOutState(existingRecord, requesterUid) {
  if (!existingRecord || !existingRecord.checkInTime) {
    return { allowed: false, reason: "Check-in is required before check-out." };
  }
  if (existingRecord.uid && existingRecord.uid !== requesterUid) {
    return { allowed: false, reason: "Unauthorized attendance record owner." };
  }
  if (existingRecord.checkOutTime) {
    return { allowed: false, reason: "Duplicate check-out rejected." };
  }
  const statusLower =
    typeof existingRecord.status === "string"
      ? existingRecord.status.trim().toLowerCase()
      : "";
  const sourceUpper =
    typeof existingRecord.checkoutSource === "string"
      ? existingRecord.checkoutSource.trim().toUpperCase()
      : "";
  const typeLower =
    typeof existingRecord.checkoutType === "string"
      ? existingRecord.checkoutType.trim().toLowerCase()
      : "";
  if (
    existingRecord.isAutoCheckout === true ||
    sourceUpper === "AUTO" ||
    typeLower === "auto_checkout" ||
    statusLower === "forgot checkout"
  ) {
    return { allowed: false, reason: "Record already finalized by auto-checkout." };
  }
  return { allowed: true };
}

function haversineMeters(lat1, lon1, lat2, lon2) {
  const toRad = (deg) => (deg * Math.PI) / 180;
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function validateGeofence({
  userLat,
  userLon,
  officeLat,
  officeLon,
  isMocked = false,
  maxMeters = MAX_GEOFENCE_METERS,
}) {
  if (isMocked === true) {
    return { valid: false, reason: "Mock GPS location rejected." };
  }
  if (
    typeof userLat !== "number" ||
    typeof userLon !== "number" ||
    Number.isNaN(userLat) ||
    Number.isNaN(userLon)
  ) {
    return { valid: false, reason: "Invalid coordinates." };
  }
  const distance = haversineMeters(userLat, userLon, officeLat, officeLon);
  if (distance > maxMeters) {
    return {
      valid: false,
      distanceMeters: distance,
      reason: "Outside allowed office geofence.",
    };
  }
  return { valid: true, distanceMeters: distance };
}

function isValidEmployeeId(empId) {
  if (typeof empId !== "string") return false;
  return /^(DD[A-Z]{2}\d{3,}|EMP-[A-Z0-9]{4,})$/.test(empId.trim().toUpperCase());
}

module.exports = {
  LATE_CUTOFF_MINUTES,
  OFFICE_END_MINUTES,
  MAX_GEOFENCE_METERS,
  getIstDateKey,
  calculateFinalStatus,
  calculateOvertimeMinutes,
  validateCheckInState,
  validateCheckOutState,
  haversineMeters,
  validateGeofence,
  isValidEmployeeId,
};
