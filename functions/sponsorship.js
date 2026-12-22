const crypto = require("crypto");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const {defineSecret} = require("firebase-functions/params");
const admin = require("firebase-admin");
const logger = require("firebase-functions/logger");
const {DateTime} = require("luxon");

const GMAIL_USER = "gajananmaharajseattle@gmail.com";
const DEFAULT_SHEET_TAB = "Sponsorships";
const CANCELLED_SHEET_TAB = "cancelled";
const MAX_INSTANCES = 10;
const MAX_NAME_LEN = 99;
const MAX_GOTRA_LEN = 99;
const MAX_EMAIL_LEN = 199;
const MAX_PHONE_LEN = 30;
const MAX_NOTE_LEN = 499;
const MAX_DEVICE_ID_LEN = 200;
const MAX_REASON_LEN = 500;
const RECOVERY_TTL_MINUTES = 15;
const RECOVERY_COOLDOWN_SECONDS = 60;
const MAX_RECOVERY_ATTEMPTS = 5;
const ALLOWED_PAYMENT_METHODS = ["zelle", "cash", "alreadyPaid"];

const gmailAppPassword = defineSecret("GMAIL_APP_PASSWORD");
const sponsorshipSheetId = defineSecret("SPONSORSHIP_SHEET_ID");

/**
 * Escapes HTML special characters to prevent HTML injection / XSS in emails.
 * @param {*} value Raw string.
 * @return {string} Escaped string.
 */
function escapeHtml(value) {
  return String(value == null ? "" : value)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
}

/**
 * Strips CR/LF characters from email header values to prevent header injection.
 * @param {*} value Raw header string.
 * @return {string} Single-line trimmed string.
 */
function stripHeaderNewlines(value) {
  return String(value == null ? "" : value).replace(/[\r\n]+/g, " ").trim();
}

/**
 * Escapes RFC 5545 text values for .ics calendar invites.
 * @param {*} value Raw text.
 * @return {string} ICS-safe text.
 */
function escapeIcsText(value) {
  return String(value == null ? "" : value)
      .replace(/\\/g, "\\\\")
      .replace(/;/g, "\\;")
      .replace(/,/g, "\\,")
      .replace(/\r?\n/g, "\\n");
}

/**
 * Validates a single email address (rejecting commas, semicolons, newlines).
 * @param {*} value Candidate email.
 * @return {boolean} True when valid single address.
 */
function isValidSingleEmail(value) {
  if (typeof value !== "string") return false;
  const trimmed = value.trim();
  if (!trimmed || trimmed.length > MAX_EMAIL_LEN) return false;
  if (/[,;\r\n\s]/.test(trimmed)) return false;
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmed);
}

/**
 * Validates a Firestore document ID (non-empty string, <=128 chars, no `/`).
 * @param {*} value Candidate document ID.
 * @return {boolean} True when valid.
 */
function isValidDocId(value) {
  return typeof value === "string" &&
      value.length > 0 &&
      value.length <= 128 &&
      !value.includes("/");
}

/**
 * Validates that a URL string uses `https://` with a non-empty host.
 * @param {*} value Candidate URL.
 * @return {boolean} True when safe HTTPS URL.
 */
function isSafeHttpsUrl(value) {
  if (typeof value !== "string") return false;
  try {
    const parsed = new URL(value.trim());
    return parsed.protocol === "https:" && Boolean(parsed.hostname);
  } catch (_) {
    return false;
  }
}

/**
 * Neutralizes leading spreadsheet formula characters for CSV/Excel exports.
 * @param {*} value Cell value.
 * @return {string|number} Sanitized cell value.
 */
function sanitizeSheetCell(value) {
  if (typeof value !== "string") return value;
  if (/^\s*[=+\-@\t\r\n]/.test(value)) {
    return `'${value}`;
  }
  return value;
}

/**
 * Normalizes a slot's seva key into its reschedulable family so any Prasad
 * slot (`prasad_1`, `prasad_2`, `prasad_3`) can move to any other Prasad slot
 * while still preventing cross-seva moves (e.g. `haar` <-> `vastra`).
 * @param {?string} seva Raw slot seva value.
 * @return {?string} Normalized seva family.
 */
function sevaFamily(seva) {
  if (typeof seva !== "string" || !seva) return null;
  return seva.startsWith("prasad_") ? "prasad" : seva;
}

/**
 * Normalizes a phone number to digits only.
 * @param {*} value Raw phone.
 * @return {string} Digits only.
 */
function normalizePhone(value) {
  if (typeof value !== "string") return "";
  return value.replace(/\D/g, "");
}

/**
 * Resolves a slot's calendar date (`YYYY-MM-DD`) in its configured timezone.
 * @param {Object} slot Slot data.
 * @return {?string} Date key or null.
 */
function slotDateKey(slot) {
  if (!slot || !slot.startAt || typeof slot.startAt.toDate !== "function") {
    return null;
  }
  const zone = slot.timezone || "America/Los_Angeles";
  return DateTime.fromJSDate(slot.startAt.toDate(), {zone})
      .toFormat("yyyy-MM-dd");
}

/**
 * Resolves a slot's calendar month (`YYYY-MM`) in its configured timezone.
 * @param {Object} slot Slot data.
 * @return {?string} Month key or null.
 */
function slotMonthKey(slot) {
  if (!slot || !slot.startAt || typeof slot.startAt.toDate !== "function") {
    return null;
  }
  const zone = slot.timezone || "America/Los_Angeles";
  return DateTime.fromJSDate(slot.startAt.toDate(), {zone}).toFormat("yyyy-MM");
}

/**
 * Checks whether an `events` doc has `event_type` equal to specialEvent.
 * @param {?string} typeStr Raw event_type field.
 * @return {boolean} True for specialEvent variants.
 */
function isSpecialEventType(typeStr) {
  if (typeof typeStr !== "string") return false;
  const normalized = typeStr.trim().toLowerCase();
  return normalized === "specialevent" ||
      normalized === "special_event" ||
      normalized === "special event";
}

/**
 * Derives blocked Sunday dates (`YYYY-MM-DD` -> title) from Firestore `events`
 * documents where `event_type` is `specialEvent`. Any Sunday within
 * `[start_time, end_time]` (in `zone`) is blocked, and any Saturday special
 * event also blocks the immediately following Sunday.
 * @param {Array<Object>} eventDocs Firestore snapshots or plain data objects.
 * @param {string} [zone="America/Los_Angeles"] IANA timezone.
 * @return {Object<string, string>} Map of YYYY-MM-DD -> event title.
 */
function blockedSundaysFromEventDocs(eventDocs, zone = "America/Los_Angeles") {
  const blocked = {};
  if (!Array.isArray(eventDocs)) return blocked;
  for (const doc of eventDocs) {
    const ev = doc && typeof doc.data === "function" ? doc.data() : doc;
    if (!ev || !isSpecialEventType(ev.event_type)) continue;
    if (!ev.start_time || typeof ev.start_time.toDate !== "function") continue;

    const label = (ev.title_en && String(ev.title_en).trim()) ||
        (ev.title_mr && String(ev.title_mr).trim()) ||
        "Special Event";
    const startDt = DateTime.fromJSDate(ev.start_time.toDate(), {zone})
        .startOf("day");
    const endDt = (ev.end_time && typeof ev.end_time.toDate === "function") ?
      DateTime.fromJSDate(ev.end_time.toDate(), {zone}).startOf("day") :
      startDt;

    let cursor = startDt;
    let steps = 0;
    while (cursor <= endDt && steps < 60) {
      if (cursor.weekday === 7) {
        const key = cursor.toFormat("yyyy-MM-dd");
        if (!blocked[key]) blocked[key] = label;
      } else if (cursor.weekday === 6) {
        const nextSun = cursor.plus({days: 1});
        const key = nextSun.toFormat("yyyy-MM-dd");
        if (!blocked[key]) blocked[key] = label;
      }
      cursor = cursor.plus({days: 1});
      steps++;
    }
  }
  return blocked;
}

/**
 * Fetches the caller's allowlisted admin record (or null if not an admin).
 * @param {Object} db Firestore instance.
 * @param {Object} auth Callable request.auth.
 * @return {Promise<?Object>} Admin allowlist document data, or null.
 */
async function getCallerAdminRecord(db, auth) {
  if (!auth || !auth.token || !auth.token.email_verified || !auth.token.email) {
    return null;
  }
  const doc = await db
      .collection("admin_allowlist")
      .doc(auth.token.email)
      .get();
  return doc.exists ? (doc.data() || {}) : null;
}

/**
 * Checks whether [adminRecord] has sign-up management permissions for
 * [signupGroupId]: `super_admin`, or `group_admin`/`signup_coordinator`
 * scoped to the same `groupId`.
 * @param {?Object} adminRecord Allowlist doc data.
 * @param {?string} signupGroupId Target signup's groupId.
 * @return {boolean} True when authorized.
 */
function isAdminAuthorizedForSignup(adminRecord, signupGroupId) {
  if (!adminRecord) return false;
  const roles = Array.isArray(adminRecord.roles) ? adminRecord.roles : [];
  if (roles.includes("super_admin")) return true;
  if (!roles.includes("group_admin") && !roles.includes("signup_coordinator")) {
    return false;
  }
  if (!signupGroupId) return false;
  return adminRecord.groupId === signupGroupId;
}

/**
 * Builds an RFC 5545 .ics calendar invite or cancellation.
 * @param {Object} args Event parameters.
 * @return {string} ICS payload.
 */
function buildCalendarIcs({
  entryId,
  signupTitle,
  slotLabel,
  startIso,
  endIso,
  name,
  gotra,
  amount,
  zelle,
  method = "REQUEST",
  sequence = 0,
}) {
  const stamp = DateTime.utc().toFormat("yyyyMMdd'T'HHmmss'Z'");
  const dtStart = DateTime.fromISO(startIso).toUTC()
      .toFormat("yyyyMMdd'T'HHmmss'Z'");
  const dtEnd = DateTime.fromISO(endIso).toUTC()
      .toFormat("yyyyMMdd'T'HHmmss'Z'");
  const summary = escapeIcsText(`${signupTitle} - ${slotLabel}`);
  const descParts = [`Sponsor: ${name}`];
  if (gotra) descParts.push(`Gotra: ${gotra}`);
  if (amount != null) descParts.push(`Suggested Donation: $${amount}`);
  if (zelle && zelle.id) descParts.push(`Zelle ID: ${zelle.id}`);
  if (zelle && isSafeHttpsUrl(zelle.url)) {
    descParts.push(`Zelle Link: ${zelle.url.trim()}`);
  }

  const lines = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//Gajanan Maharaj Sevekari//Signups//EN",
    `METHOD:${method}`,
    "BEGIN:VEVENT",
    `UID:signup-entry-${entryId}@gajananmaharajsevekari`,
    `SEQUENCE:${sequence}`,
    `DTSTAMP:${stamp}`,
    `DTSTART:${dtStart}`,
    `DTEND:${dtEnd}`,
    `ORGANIZER;CN="Seattle GM Parivar":mailto:${GMAIL_USER}`,
    `SUMMARY:${summary}`,
    `DESCRIPTION:${escapeIcsText(descParts.join("\n"))}`,
    `STATUS:${method === "CANCEL" ? "CANCELLED" : "CONFIRMED"}`,
    "END:VEVENT",
    "END:VCALENDAR",
  ];
  return lines.join("\r\n");
}

/**
 * Formats payment method enum value for emails.
 * @param {?string} method Payment method key.
 * @return {string} Human-readable label.
 */
function formatPaymentMethod(method) {
  if (method === "zelle") return "Will pay by Zelle";
  if (method === "cash") return "Will pay by cash";
  if (method === "alreadyPaid") return "Already paid";
  return "";
}

/**
 * Callable: book one or more slots atomically on a sign-up.
 * Enforces published status, join code, future slots, capacity, global monthly
 * seva limits (e.g. max 2 Vastra per month), and duplicate contact guard.
 */
async function bookSlotsHandler({
  db = admin.firestore(),
  auth,
  data,
  now = new Date(),
}) {
  if (!auth || !auth.uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const ownerUid = auth.uid;
  const {
    signupId,
    slotIds,
    name,
    phone,
    email,
    gotra,
    paymentMethod,
    note,
    joinCode,
    deviceId,
  } = data || {};

  if (!isValidDocId(signupId)) {
    throw new HttpsError("invalid-argument", "Invalid signupId.");
  }
  if (!Array.isArray(slotIds) || slotIds.length < 1 || slotIds.length > 3) {
    throw new HttpsError("invalid-argument", "Select 1 to 3 slots.");
  }
  const uniqueSlotIds = [...new Set(slotIds)];
  if (!uniqueSlotIds.every(isValidDocId)) {
    throw new HttpsError("invalid-argument", "Invalid slotId.");
  }
  if (deviceId != null &&
      (typeof deviceId !== "string" || deviceId.length > MAX_DEVICE_ID_LEN)) {
    throw new HttpsError("invalid-argument", "Invalid deviceId.");
  }
  const cleanName = typeof name === "string" ? name.trim() : "";
  const cleanPhone = typeof phone === "string" ? phone.trim() : "";
  const cleanEmail = typeof email === "string" ? email.trim() : "";
  const cleanGotra = typeof gotra === "string" ? gotra.trim() : "";
  const cleanNote = typeof note === "string" ? note.trim() : "";

  if (!cleanName || cleanName.length > MAX_NAME_LEN) {
    throw new HttpsError("invalid-argument", "Invalid name.");
  }
  if (cleanPhone.length > MAX_PHONE_LEN ||
      normalizePhone(cleanPhone).length < 8) {
    throw new HttpsError("invalid-argument", "Invalid phone.");
  }
  if (!isValidSingleEmail(cleanEmail)) {
    throw new HttpsError("invalid-argument", "Invalid email.");
  }
  if (cleanGotra.length > MAX_GOTRA_LEN || cleanNote.length > MAX_NOTE_LEN) {
    throw new HttpsError("invalid-argument", "Field too long.");
  }
  if (paymentMethod != null &&
      !ALLOWED_PAYMENT_METHODS.includes(paymentMethod)) {
    throw new HttpsError("invalid-argument", "Invalid payment method.");
  }

  const signupRef = db.collection("signups").doc(signupId);
  const slotsCol = signupRef.collection("slots");
  const entriesCol = signupRef.collection("entries");

  const result = await db.runTransaction(async (tx) => {
    // 1. ALL READS FIRST
    const signupSnap = await tx.get(signupRef);
    if (!signupSnap.exists) return {status: "NOT_FOUND"};
    const signup = signupSnap.data() || {};

    if (signup.status !== "published") {
      return {status: "SIGNUP_CLOSED"};
    }
    if (signup.endDate && typeof signup.endDate.toDate === "function" &&
        signup.endDate.toDate() < now) {
      return {status: "SIGNUP_CLOSED"};
    }
    if (signup.requiresJoinCode && joinCode !== signup.joinCode) {
      return {status: "INVALID_JOIN_CODE"};
    }
    if (signup.askGotra && !cleanGotra) {
      throw new HttpsError("invalid-argument", "Gotra is required.");
    }
    if (signup.type === "sponsorship" && !paymentMethod) {
      throw new HttpsError("invalid-argument", "Payment method is required.");
    }

    const slotSnaps = [];
    for (const slotId of uniqueSlotIds) {
      const snap = await tx.get(slotsCol.doc(slotId));
      if (!snap.exists) return {status: "NOT_FOUND"};
      slotSnaps.push(snap);
    }

    // Read all slots if global monthly limits are configured
    const maxPerMonth = (signup.limits && signup.limits.maxPerMonth) || {};
    let allSlotDocs = null;
    if (Object.keys(maxPerMonth).length > 0) {
      const allSlotsSnap = await tx.get(slotsCol);
      allSlotDocs = allSlotsSnap.docs;
    }

    // Merge admin-configured `signup.blockedSundays` with live special events
    // from `events` collection so both manual and calendar blocks apply.
    let blockedSundays = (signup.blockedSundays &&
      typeof signup.blockedSundays === "object") ?
      {...signup.blockedSundays} : {};
    if ((signup.type === "sponsorship" || signup.type === "prasad") &&
        signup.groupId) {
      const eventsSnap = await tx.get(
          db.collection("events").where("groupId", "==", signup.groupId),
      );
      const firstSlot = slotSnaps.length > 0 ? (slotSnaps[0].data() || {}) : {};
      const zone = firstSlot.timezone || "America/Los_Angeles";
      blockedSundays = {
        ...blockedSundays,
        ...blockedSundaysFromEventDocs(eventsSnap.docs, zone),
      };
    }

    // Validate each requested slot (tracking pending additions per seva+month
    // so a single multi-slot request cannot bypass maxPerMonth).
    const pendingBySevaMonth = {};
    for (const snap of slotSnaps) {
      const slot = snap.data() || {};
      const dateKey = slotDateKey(slot);
      if (dateKey && blockedSundays[dateKey]) {
        return {status: "FESTIVAL_BLOCKED"};
      }
      if (slot.endAt && typeof slot.endAt.toDate === "function" &&
          slot.endAt.toDate() < now) {
        return {status: "SLOT_PAST"};
      }
      if ((slot.claimedCount || 0) >= (slot.capacity || 0)) {
        return {status: "SLOT_FULL"};
      }
      const seva = slot.seva;
      if (seva && maxPerMonth[seva] && allSlotDocs) {
        const month = slotMonthKey(slot);
        const monthCount = allSlotDocs.reduce((sum, d) => {
          const s = d.data() || {};
          if (s.seva === seva && slotMonthKey(s) === month) {
            return sum + (s.claimedCount || 0);
          }
          return sum;
        }, 0);
        const key = `${seva}_${month}`;
        const pending = (pendingBySevaMonth[key] || 0) + 1;
        if (monthCount + pending > maxPerMonth[seva]) {
          return {status: "MONTH_LIMIT_REACHED", seva};
        }
        pendingBySevaMonth[key] = pending;
      }
    }

    // 2. ALL WRITES
    const joinedAt = admin.firestore.Timestamp.fromDate(now);
    const entryIds = [];
    const emailSlots = [];

    for (const snap of slotSnaps) {
      const slot = snap.data() || {};
      const entryRef = entriesCol.doc();
      entryIds.push(entryRef.id);

      const publicEntry = {
        slotId: snap.id,
        name: cleanName,
        pledgeAmount: slot.suggestedAmount != null ?
          slot.suggestedAmount : null,
        ownerUid,
        ...(typeof deviceId === "string" && deviceId ? {deviceId} : {}),
        joinedAt,
      };
      const privateDetails = {
        phone: cleanPhone,
        email: cleanEmail,
        gotra: cleanGotra || null,
        paymentMethod: paymentMethod || null,
        note: cleanNote || null,
        deviceId: typeof deviceId === "string" ? deviceId : null,
        emailStatus: signup.type === "sponsorship" ? "pending" : null,
      };

      tx.set(entryRef, publicEntry);
      tx.set(entryRef.collection("private").doc("details"), privateDetails);
      tx.update(snap.ref, {
        claimedCount: admin.firestore.FieldValue.increment(1),
      });

      emailSlots.push({
        entryId: entryRef.id,
        slotId: snap.id,
        labelEn: slot.labelEn || "",
        seva: slot.seva || null,
        suggestedAmount: slot.suggestedAmount || 0,
        startIso: slot.startAt ? slot.startAt.toDate().toISOString() : null,
        endIso: slot.endAt ? slot.endAt.toDate().toISOString() : null,
        timezone: slot.timezone || "America/Los_Angeles",
      });
    }

    if (signup.type === "sponsorship") {
      const eventRef = db.collection("signup_email_events").doc();
      tx.set(eventRef, {
        kind: "booking",
        signupId,
        signupTitle: signup.titleEn || signup.titleMr || "Sponsorship",
        zelle: signup.zelle || null,
        entryIds,
        slots: emailSlots,
        name: cleanName,
        gotra: cleanGotra,
        phone: cleanPhone,
        email: cleanEmail,
        paymentMethod,
        createdAt: joinedAt,
      });
    }

    return {status: "SUCCESS", entryIds};
  });

  return result;
}

exports.bookSlots = onCall({maxInstances: MAX_INSTANCES}, (req) =>
  bookSlotsHandler({auth: req.auth, data: req.data}),
);

/**
 * Callable: cancel a sign-up entry (owner or admin).
 * All reads happen before any writes inside the transaction.
 */
async function cancelEntryHandler({
  db = admin.firestore(),
  auth,
  data,
  now = new Date(),
}) {
  if (!auth || !auth.uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const {signupId, entryId, reason} = data || {};
  if (!isValidDocId(signupId) || !isValidDocId(entryId)) {
    throw new HttpsError("invalid-argument", "Invalid signupId or entryId.");
  }
  const cleanReason = typeof reason === "string" ?
    reason.trim().slice(0, MAX_REASON_LEN) : "";

  const adminRecord = await getCallerAdminRecord(db, auth);
  const signupRef = db.collection("signups").doc(signupId);
  const entryRef = signupRef.collection("entries").doc(entryId);
  const privateRef = entryRef.collection("private").doc("details");

  return db.runTransaction(async (tx) => {
    // 1. ALL READS FIRST
    const [signupSnap, entrySnap, privateSnap] = await Promise.all([
      tx.get(signupRef),
      tx.get(entryRef),
      tx.get(privateRef),
    ]);
    if (!entrySnap.exists) return {status: "NOT_FOUND"};
    const signup = signupSnap.exists ? (signupSnap.data() || {}) : {};
    const entry = entrySnap.data() || {};
    const priv = privateSnap.exists ? (privateSnap.data() || {}) : {};
    const adminUser = isAdminAuthorizedForSignup(adminRecord, signup.groupId);

    if (!adminUser && entry.ownerUid !== auth.uid) {
      throw new HttpsError("permission-denied", "Not the entry owner.");
    }

    const slotRef = entry.slotId ?
      signupRef.collection("slots").doc(entry.slotId) : null;
    const slotSnap = slotRef ? await tx.get(slotRef) : null;
    const slot = slotSnap && slotSnap.exists ? (slotSnap.data() || {}) : null;

    if (!adminUser && slot && slot.endAt &&
        typeof slot.endAt.toDate === "function" &&
        slot.endAt.toDate() < now) {
      return {status: "SLOT_PAST"};
    }

    // 2. ALL WRITES
    tx.delete(entryRef);
    if (privateSnap.exists) tx.delete(privateRef);
    if (slotSnap && slotSnap.exists && (slot.claimedCount || 0) > 0) {
      tx.update(slotRef, {
        claimedCount: admin.firestore.FieldValue.increment(-1),
      });
    }

    const email = priv.email || entry.email || "";
    if (signup.type === "sponsorship") {
      const eventRef = db.collection("signup_email_events").doc();
      tx.set(eventRef, {
        kind: "cancellation",
        cancelledBy: adminUser && entry.ownerUid !== auth.uid ?
          "admin" : "sponsor",
        cancelReason: cleanReason,
        signupId,
        signupTitle: signup.titleEn || signup.titleMr || "Sponsorship",
        entryIds: [entryId],
        slots: slot ? [{
          entryId,
          slotId: entry.slotId,
          labelEn: slot.labelEn || "",
          suggestedAmount: slot.suggestedAmount || 0,
          startIso: slot.startAt ? slot.startAt.toDate().toISOString() : null,
          endIso: slot.endAt ? slot.endAt.toDate().toISOString() : null,
          timezone: slot.timezone || "America/Los_Angeles",
        }] : [],
        name: entry.name || "",
        gotra: priv.gotra || "",
        phone: priv.phone || entry.phone || "",
        email: isValidSingleEmail(email) ? email.trim() : "",
        paymentMethod: priv.paymentMethod || "",
        createdAt: admin.firestore.Timestamp.fromDate(now),
      });
    }

    return {status: "SUCCESS"};
  });
}

exports.cancelEntry = onCall({maxInstances: MAX_INSTANCES}, (req) =>
  cancelEntryHandler({auth: req.auth, data: req.data}),
);

/**
 * Callable: owner or admin updates entry details (keeping PII in private doc).
 */
async function updateMyEntryHandler({
  db = admin.firestore(),
  auth,
  data,
  now = new Date(),
}) {
  if (!auth || !auth.uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const {
    signupId,
    entryId,
    name,
    phone,
    email,
    gotra,
    paymentMethod,
    note,
  } = data || {};
  if (!isValidDocId(signupId) || !isValidDocId(entryId)) {
    throw new HttpsError("invalid-argument", "Invalid signupId or entryId.");
  }
  const cleanName = typeof name === "string" ? name.trim() : "";
  if (!cleanName || cleanName.length > MAX_NAME_LEN) {
    throw new HttpsError("invalid-argument", "Invalid name.");
  }
  const cleanPhone = typeof phone === "string" ? phone.trim() : "";
  if (cleanPhone && (cleanPhone.length > MAX_PHONE_LEN ||
      normalizePhone(cleanPhone).length < 8)) {
    throw new HttpsError("invalid-argument", "Invalid phone.");
  }
  const cleanEmail = typeof email === "string" ? email.trim() : "";
  if (cleanEmail && !isValidSingleEmail(cleanEmail)) {
    throw new HttpsError("invalid-argument", "Invalid email.");
  }
  const cleanGotra = typeof gotra === "string" ? gotra.trim() : "";
  const cleanNote = typeof note === "string" ? note.trim() : "";
  if (cleanGotra.length > MAX_GOTRA_LEN || cleanNote.length > MAX_NOTE_LEN) {
    throw new HttpsError("invalid-argument", "Field too long.");
  }
  if (paymentMethod != null &&
      !ALLOWED_PAYMENT_METHODS.includes(paymentMethod)) {
    throw new HttpsError("invalid-argument", "Invalid payment method.");
  }

  const adminRecord = await getCallerAdminRecord(db, auth);
  const signupRef = db.collection("signups").doc(signupId);
  const entryRef = signupRef.collection("entries").doc(entryId);
  const privateRef = entryRef.collection("private").doc("details");

  return db.runTransaction(async (tx) => {
    const [signupSnap, entrySnap] = await Promise.all([
      tx.get(signupRef),
      tx.get(entryRef),
    ]);
    if (!entrySnap.exists) return {status: "NOT_FOUND"};
    const signup = signupSnap.exists ? (signupSnap.data() || {}) : {};
    const entry = entrySnap.data() || {};
    const adminUser = isAdminAuthorizedForSignup(adminRecord, signup.groupId);
    if (!adminUser && entry.ownerUid !== auth.uid) {
      throw new HttpsError("permission-denied", "Not the entry owner.");
    }
    if (!adminUser && signup.status !== "published") {
      return {status: "SIGNUP_CLOSED"};
    }
    if (!adminUser && entry.slotId) {
      const slotSnap = await tx.get(
          signupRef.collection("slots").doc(entry.slotId),
      );
      const slot = slotSnap.exists ? (slotSnap.data() || {}) : null;
      if (slot && slot.endAt && typeof slot.endAt.toDate === "function" &&
          slot.endAt.toDate() < now) {
        return {status: "SLOT_PAST"};
      }
    }

    tx.update(entryRef, {
      name: cleanName,
      updatedAt: admin.firestore.Timestamp.fromDate(now),
    });
    const privateUpdates = {
      phone: cleanPhone || null,
      email: cleanEmail || null,
      note: cleanNote || null,
    };
    if (gotra !== undefined) {
      privateUpdates.gotra = cleanGotra || null;
    }
    if (paymentMethod !== undefined) {
      privateUpdates.paymentMethod = paymentMethod || null;
    }
    tx.set(privateRef, privateUpdates, {merge: true});
    return {status: "SUCCESS"};
  });
}

exports.updateMyEntry = onCall({maxInstances: MAX_INSTANCES}, (req) =>
  updateMyEntryHandler({auth: req.auth, data: req.data}),
);

/**
 * Handler: two-step emailed 6-digit recovery code to transfer ownership of a
 * sponsor's entries on a new device/install.
 */
async function recoverEntriesHandler({
  db = admin.firestore(),
  auth,
  data,
  now = new Date(),
  sendMail = null,
}) {
  if (!auth || !auth.uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const {signupId, email, action, code, deviceId} = data || {};
  if (!isValidDocId(signupId) || !isValidSingleEmail(email)) {
    throw new HttpsError("invalid-argument", "Valid email required.");
  }
  if (deviceId != null &&
      (typeof deviceId !== "string" || deviceId.length > MAX_DEVICE_ID_LEN)) {
    throw new HttpsError("invalid-argument", "Invalid deviceId.");
  }
  const normalizedEmail = email.trim().toLowerCase();
  const codeDocId = `${signupId}_${crypto.createHash("sha256")
      .update(normalizedEmail).digest("hex").slice(0, 24)}`;
  const codeRef = db.collection("signup_recovery_codes").doc(codeDocId);

  if (action === "request") {
    const existingSnap = await codeRef.get();
    if (existingSnap.exists) {
      const existing = existingSnap.data() || {};
      if (existing.lastSentAt &&
          typeof existing.lastSentAt.toDate === "function") {
        const lastSentMs = existing.lastSentAt.toDate().getTime();
        const elapsedMs = now.getTime() - lastSentMs;
        if (elapsedMs < RECOVERY_COOLDOWN_SECONDS * 1000) {
          return {status: "RATE_LIMITED"};
        }
      }
    }

    // Always stamp cooldown even when no matching entry exists, preventing
    // both email enumeration and repeated full-collection scans.
    const recordCooldownOnly = async () => {
      const cooldownExpiresAt = DateTime.fromJSDate(now).toUTC()
          .plus({seconds: RECOVERY_COOLDOWN_SECONDS}).toJSDate();
      await codeRef.set({
        signupId,
        email: normalizedEmail,
        lastSentAt: admin.firestore.Timestamp.fromDate(now),
        expiresAt: admin.firestore.Timestamp.fromDate(cooldownExpiresAt),
      }, {merge: true});
    };

    // Verify signup exists and email has at least one matching entry before
    // sending email, while returning generic CODE_SENT to avoid enumeration.
    const signupSnap = await db.collection("signups").doc(signupId).get();
    if (!signupSnap.exists) {
      await recordCooldownOnly();
      return {status: "CODE_SENT"};
    }
    const entriesSnap = await db.collection("signups").doc(signupId)
        .collection("entries").get();
    let hasMatch = false;
    const chunkSize = 25;
    for (let i = 0; i < entriesSnap.docs.length && !hasMatch; i += chunkSize) {
      const slice = entriesSnap.docs.slice(i, i + chunkSize);
      const privSnaps = await Promise.all(
          slice.map((d) => d.ref.collection("private").doc("details").get()),
      );
      for (let j = 0; j < slice.length; j++) {
        const privEmail = privSnaps[j].exists ?
          (privSnaps[j].data().email || "").trim().toLowerCase() :
          (slice[j].data().email || "").trim().toLowerCase();
        if (privEmail === normalizedEmail) {
          hasMatch = true;
          break;
        }
      }
    }
    if (!hasMatch) {
      await recordCooldownOnly();
      return {status: "CODE_SENT"};
    }

    const otp = String(crypto.randomInt(100000, 1000000));
    const expiresAt = DateTime.fromJSDate(now).toUTC()
        .plus({minutes: RECOVERY_TTL_MINUTES}).toJSDate();
    await codeRef.set({
      signupId,
      email: normalizedEmail,
      codeHash: crypto.createHash("sha256").update(otp).digest("hex"),
      attempts: 0,
      lastSentAt: admin.firestore.Timestamp.fromDate(now),
      expiresAt: admin.firestore.Timestamp.fromDate(expiresAt),
    });

    const mailPayload = {
      from: `"Seattle GM Parivar" <${GMAIL_USER}>`,
      to: normalizedEmail,
      subject: "Your Sign-Up Verification Code",
      html: `<p>Your 6-digit verification code is: ` +
        `<strong>${escapeHtml(otp)}</strong></p>` +
        `<p>This code expires in ${RECOVERY_TTL_MINUTES} minutes.</p>`,
    };
    if (typeof sendMail === "function") {
      await sendMail(mailPayload);
    } else {
      const pass = gmailAppPassword.value();
      if (pass) {
        const nodemailer = require("nodemailer");
        const transporter = nodemailer.createTransport({
          service: "gmail",
          auth: {user: GMAIL_USER, pass},
        });
        await transporter.sendMail(mailPayload);
      }
    }
    return {status: "CODE_SENT"};
  }

  if (action === "verify") {
    const candidateHash = crypto.createHash("sha256")
        .update(String(code || "").trim()).digest("hex");
    const verifyStatus = await db.runTransaction(async (tx) => {
      const snap = await tx.get(codeRef);
      if (!snap.exists) return "INVALID_CODE";
      const record = snap.data() || {};
      if ((record.attempts || 0) >= MAX_RECOVERY_ATTEMPTS) {
        return "TOO_MANY_ATTEMPTS";
      }
      if (!record.expiresAt || record.expiresAt.toDate() < now) {
        return "EXPIRED";
      }
      const storedBuf = Buffer.from(String(record.codeHash || ""), "utf8");
      const candBuf = Buffer.from(candidateHash, "utf8");
      const matches = storedBuf.length === candBuf.length &&
          crypto.timingSafeEqual(storedBuf, candBuf);
      if (!matches) {
        tx.update(codeRef, {
          attempts: admin.firestore.FieldValue.increment(1),
        });
        return "INVALID_CODE";
      }
      tx.delete(codeRef);
      return "OK";
    });

    if (verifyStatus !== "OK") {
      return {status: verifyStatus};
    }

    const entriesSnap = await db.collection("signups").doc(signupId)
        .collection("entries").get();
    const matchedRefs = [];
    const readChunk = 25;
    for (let i = 0; i < entriesSnap.docs.length; i += readChunk) {
      const slice = entriesSnap.docs.slice(i, i + readChunk);
      const privSnaps = await Promise.all(
          slice.map((d) => d.ref.collection("private").doc("details").get()),
      );
      for (let j = 0; j < slice.length; j++) {
        const privEmail = privSnaps[j].exists ?
          (privSnaps[j].data().email || "").trim().toLowerCase() :
          (slice[j].data().email || "").trim().toLowerCase();
        if (privEmail === normalizedEmail) {
          matchedRefs.push(slice[j].ref);
        }
      }
    }

    const updatePayload = {
      ownerUid: auth.uid,
      ...(typeof deviceId === "string" && deviceId ? {deviceId} : {}),
    };
    const writeChunk = 400;
    for (let i = 0; i < matchedRefs.length; i += writeChunk) {
      const batch = db.batch();
      for (const ref of matchedRefs.slice(i, i + writeChunk)) {
        batch.update(ref, updatePayload);
      }
      await batch.commit();
    }
    return {status: "SUCCESS", count: matchedRefs.length};
  }

  throw new HttpsError("invalid-argument", "Unknown recovery action.");
}

exports.recoverEntries = onCall(
    {maxInstances: MAX_INSTANCES, secrets: [gmailAppPassword]},
    (req) => recoverEntriesHandler({auth: req.auth, data: req.data}),
);

/**
 * Writes a row into the first empty row (row 2+) of [tabName] using RAW input
 * mode so user-supplied names cannot execute as spreadsheet formulas.
 * @param {string} sheetId Google Spreadsheet ID.
 * @param {Array<string|number>} row Values for columns A..L.
 * @param {string} [tabName] Sheet tab name.
 */
async function writeRowToSheetRaw(
    sheetId,
    row,
    tabName = DEFAULT_SHEET_TAB,
) {
  if (!sheetId) return;
  const {google} = require("googleapis");
  const auth = new google.auth.GoogleAuth({
    scopes: ["https://www.googleapis.com/auth/spreadsheets"],
  });
  const sheets = google.sheets({version: "v4", auth});
  await sheets.spreadsheets.values.append({
    spreadsheetId: sheetId,
    range: `'${tabName}'!A:L`,
    valueInputOption: "RAW",
    insertDataOption: "INSERT_ROWS",
    requestBody: {values: [row]},
  });
}

/**
 * Deletes [entryId] from the main Sponsorships tab and writes it to cancelled.
 * @param {string} sheetId Google Spreadsheet ID.
 * @param {string} entryId Entry ID in column A.
 * @param {Array<string|number>} cancelledRow Row to write to cancelled tab.
 */
async function moveRowToCancelledTab(sheetId, entryId, cancelledRow) {
  if (!sheetId) return;
  await writeRowToSheetRaw(sheetId, cancelledRow, CANCELLED_SHEET_TAB);

  const {google} = require("googleapis");
  const auth = new google.auth.GoogleAuth({
    scopes: ["https://www.googleapis.com/auth/spreadsheets"],
  });
  const sheets = google.sheets({version: "v4", auth});
  const res = await sheets.spreadsheets.values.get({
    spreadsheetId: sheetId,
    range: `'${DEFAULT_SHEET_TAB}'!A:A`,
  });
  const rows = res.data.values || [];
  const rowIndex = rows.findIndex((r) => r && r[0] === entryId);
  if (rowIndex === -1) return;

  const meta = await sheets.spreadsheets.get({
    spreadsheetId: sheetId,
    fields: "sheets.properties(sheetId,title)",
  });
  const mainSheet = (meta.data.sheets || []).find(
      (s) => s.properties && s.properties.title === DEFAULT_SHEET_TAB,
  );
  if (!mainSheet) return;

  await sheets.spreadsheets.batchUpdate({
    spreadsheetId: sheetId,
    requestBody: {
      requests: [{
        deleteDimension: {
          range: {
            sheetId: mainSheet.properties.sheetId,
            dimension: "ROWS",
            startIndex: rowIndex,
            endIndex: rowIndex + 1,
          },
        },
      }],
    },
  });
}

/**
 * Formats a sheet row for a sponsorship slot event.
 * @param {Object} data Event document data.
 * @param {Object} slot Slot info inside event.
 * @param {string} statusLabel "Active" or "Cancelled".
 * @return {Array<string|number>} Row values A..L.
 */
function buildSponsorshipSheetRow(data, slot, statusLabel) {
  const zone = slot.timezone || "America/Los_Angeles";
  const ts = data.createdAt && typeof data.createdAt.toDate === "function" ?
    DateTime.fromJSDate(data.createdAt.toDate(), {zone})
        .toFormat("yyyy-MM-dd HH:mm:ss") :
    DateTime.now().setZone(zone).toFormat("yyyy-MM-dd HH:mm:ss");
  const sundayDt = slot.startIso ?
    DateTime.fromISO(slot.startIso, {zone}) : null;
  return [
    sanitizeSheetCell(slot.entryId || ""),
    ts,
    statusLabel,
    sundayDt ? sundayDt.toFormat("yyyy-MM-dd") : "",
    sundayDt ? sundayDt.toFormat("yyyy-MM") : "",
    sanitizeSheetCell(slot.labelEn || ""),
    Number(slot.suggestedAmount) || 0,
    sanitizeSheetCell(data.name || ""),
    sanitizeSheetCell(data.gotra || ""),
    sanitizeSheetCell(data.phone || ""),
    sanitizeSheetCell(data.email || ""),
    formatPaymentMethod(data.paymentMethod),
  ];
}

/**
 * Trigger: sends confirmation or cancellation email with RFC 5545 .ics invite
 * and syncs sponsorship rows to Google Sheets using RAW mode.
 */
exports.onSignupEmailEvent = onDocumentCreated(
    {
      document: "signup_email_events/{eventId}",
      maxInstances: 1,
      concurrency: 1,
      secrets: [gmailAppPassword, sponsorshipSheetId],
    },
    async (event) => {
      const snap = event.data;
      if (!snap) return;
      const eventRef = snap.ref;
      const freshSnap = await eventRef.get();
      if (!freshSnap.exists) return;
      const data = freshSnap.data() || {};
      const slots = Array.isArray(data.slots) ? data.slots : [];

      // 1. Sync to Google Sheets (idempotent; serialized via maxInstances: 1)
      let sheetSynced = Boolean(data.sheetSynced);
      if (!sheetSynced) {
        try {
          const sheetId = sponsorshipSheetId.value();
          if (sheetId) {
            for (const slot of slots) {
              if (data.kind === "booking") {
                await writeRowToSheetRaw(
                    sheetId,
                    buildSponsorshipSheetRow(data, slot, "Active"),
                    DEFAULT_SHEET_TAB,
                );
              } else if (data.kind === "cancellation" && slot.entryId) {
                await moveRowToCancelledTab(
                    sheetId,
                    slot.entryId,
                    buildSponsorshipSheetRow(data, slot, "Cancelled"),
                );
              }
            }
          }
          sheetSynced = true;
          await eventRef.set({sheetSynced: true}, {merge: true});
        } catch (err) {
          logger.error("Failed to sync sponsorship to Google Sheet", {
            code: err && err.code,
            status: err && err.response && err.response.status,
            message: err && err.message,
          });
        }
      }

      if (!isValidSingleEmail(data.email)) {
        if (sheetSynced) await eventRef.delete();
        return;
      }
      if (data.emailSent) {
        if (sheetSynced) await eventRef.delete();
        return;
      }

      const pass = gmailAppPassword.value();
      if (!pass) {
        logger.warn("GMAIL_APP_PASSWORD not set; skipping email.");
        return;
      }

      const nodemailer = require("nodemailer");
      const transporter = nodemailer.createTransport({
        service: "gmail",
        auth: {user: GMAIL_USER, pass},
        connectionTimeout: 15000,
        greetingTimeout: 15000,
        socketTimeout: 20000,
      });

      const total = slots.reduce(
          (sum, s) => sum + (Number(s.suggestedAmount) || 0), 0);
      const safeName = escapeHtml(data.name || "");
      const safeGotra = escapeHtml(data.gotra || "");
      const safeTitle = escapeHtml(data.signupTitle || "Sponsorship");
      const firstSlot = slots[0] || {};
      const subjectTitle = stripHeaderNewlines(
          data.signupTitle || "Sponsorship");

      let subject;
      let html;
      let icalEvent;

      if (data.kind === "booking") {
        const slotListHtml = slots.map((s) =>
          `<li><strong>${escapeHtml(s.labelEn)}</strong> ` +
          `($${escapeHtml(s.suggestedAmount)})</li>`,
        ).join("");
        const zelle = data.zelle || {};
        const showZelle = data.paymentMethod === "zelle" &&
            (zelle.id || zelle.url);
        const safeZelleUrl = isSafeHttpsUrl(zelle.url) ? zelle.url.trim() : "";
        const zelleHtml = showZelle ?
          `<h3>Zelle Payment Information</h3><p>` +
          (zelle.payeeName ?
            `<strong>Payee:</strong> ${escapeHtml(zelle.payeeName)}<br/>` :
            "") +
          (zelle.id ?
            `<strong>Zelle ID:</strong> ${escapeHtml(zelle.id)}<br/>` : "") +
          (safeZelleUrl ?
            "<strong>Zelle Link:</strong> " +
            `<a href="${escapeHtml(safeZelleUrl)}">` +
            `${escapeHtml(safeZelleUrl)}</a>` : "") +
          `</p>` : "";

        subject = `Confirmation: ${subjectTitle}`;
        html = `<p>Namaskar ${safeName},</p>` +
          `<p>Thank you for your ${safeTitle} booking:</p>` +
          `<ul>${slotListHtml}</ul>` +
          `<p><strong>Gotra:</strong> ${safeGotra}<br/>` +
          `<strong>Total Suggested Donation:</strong> $${escapeHtml(total)}` +
          `<br/><strong>Payment Method:</strong> ` +
          `${escapeHtml(formatPaymentMethod(data.paymentMethod))}</p>` +
          zelleHtml +
          `<p>Jai Gajanan,<br/>Seattle GM Parivar</p>`;

        if (firstSlot.startIso && firstSlot.endIso) {
          icalEvent = {
            filename: "sponsorship.ics",
            method: "REQUEST",
            content: buildCalendarIcs({
              entryId: firstSlot.entryId,
              signupTitle: data.signupTitle || "Sponsorship",
              slotLabel: slots.map((s) => s.labelEn).join(" & "),
              startIso: firstSlot.startIso,
              endIso: firstSlot.endIso,
              name: data.name || "",
              gotra: data.gotra || "",
              amount: total,
              zelle: showZelle ? zelle : null,
              method: "REQUEST",
              sequence: 0,
            }),
          };
        }
      } else {
        const byAdmin = data.cancelledBy === "admin";
        const reasonHtml = byAdmin && data.cancelReason ?
          `<p><strong>Note from organizer:</strong> ` +
          `${escapeHtml(data.cancelReason)}</p>` : "";
        subject = `Cancelled: ${subjectTitle}`;
        html = `<p>Namaskar ${safeName},</p>` +
          (byAdmin ?
            `<p>Your ${safeTitle} booking was cancelled by an organizer.</p>` :
            `<p>Your ${safeTitle} booking has been cancelled as requested.</p>`
          ) + reasonHtml +
          `<p>Jai Gajanan,<br/>Seattle GM Parivar</p>`;

        if (firstSlot.startIso && firstSlot.endIso) {
          icalEvent = {
            filename: "sponsorship-cancel.ics",
            method: "CANCEL",
            content: buildCalendarIcs({
              entryId: firstSlot.entryId,
              signupTitle: data.signupTitle || "Sponsorship",
              slotLabel: firstSlot.labelEn || "Sponsorship",
              startIso: firstSlot.startIso,
              endIso: firstSlot.endIso,
              name: data.name || "",
              gotra: data.gotra || "",
              method: "CANCEL",
              sequence: 1,
            }),
          };
        }
      }

      const db = admin.firestore();
      try {
        await transporter.sendMail({
          from: `"Seattle GM Parivar" <${GMAIL_USER}>`,
          to: data.email.trim(),
          subject,
          html,
          ...(icalEvent ? {icalEvent} : {}),
        });
        await eventRef.set({emailSent: true}, {merge: true});
        if (data.kind === "booking" && Array.isArray(data.entryIds)) {
          for (const eid of data.entryIds) {
            await db.collection("signups").doc(data.signupId)
                .collection("entries").doc(eid)
                .collection("private").doc("details")
                .set({emailStatus: "sent"}, {merge: true});
          }
        }
        if (sheetSynced) {
          await eventRef.delete();
        }
      } catch (err) {
        logger.error("Failed to send signup email", {
          code: err && err.code,
          message: err && err.message,
        });
        if (data.kind === "booking" && Array.isArray(data.entryIds)) {
          for (const eid of data.entryIds) {
            await db.collection("signups").doc(data.signupId)
                .collection("entries").doc(eid)
                .collection("private").doc("details")
                .set({emailStatus: "failed"}, {merge: true});
          }
        }
      }
    },
);

/**
 * Callable: atomically move an existing entry to a different open slot on the
 * same sign-up (e.g. changing a Prasad Sunday date if another date is open).
 */
async function rescheduleEntryHandler({
  db = admin.firestore(),
  auth,
  data,
  now = new Date(),
}) {
  if (!auth || !auth.uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  const {signupId, entryId, newSlotId} = data || {};
  if (!isValidDocId(signupId) || !isValidDocId(entryId) ||
      !isValidDocId(newSlotId)) {
    throw new HttpsError("invalid-argument", "Invalid arguments.");
  }

  const adminRecord = await getCallerAdminRecord(db, auth);
  const signupRef = db.collection("signups").doc(signupId);
  const entryRef = signupRef.collection("entries").doc(entryId);
  const slotsCol = signupRef.collection("slots");

  const result = await db.runTransaction(async (tx) => {
    const signupSnap = await tx.get(signupRef);
    if (!signupSnap.exists) return {status: "NOT_FOUND"};
    const signup = signupSnap.data() || {};
    const callerIsAdmin = isAdminAuthorizedForSignup(
        adminRecord,
        signup.groupId,
    );

    if (!callerIsAdmin && signup.status !== "published") {
      return {status: "SIGNUP_CLOSED"};
    }
    if (!callerIsAdmin && signup.endDate &&
        typeof signup.endDate.toDate === "function" &&
        signup.endDate.toDate() < now) {
      return {status: "SIGNUP_CLOSED"};
    }

    const entrySnap = await tx.get(entryRef);
    if (!entrySnap.exists) return {status: "NOT_FOUND"};
    const entry = entrySnap.data() || {};

    if (!callerIsAdmin && entry.ownerUid !== auth.uid) {
      throw new HttpsError("permission-denied", "Not authorized.");
    }
    if (entry.slotId === newSlotId) {
      return {status: "SUCCESS", slotId: newSlotId};
    }

    const oldSlotRef = slotsCol.doc(entry.slotId);
    const newSlotRef = slotsCol.doc(newSlotId);
    const oldSlotSnap = await tx.get(oldSlotRef);
    const newSlotSnap = await tx.get(newSlotRef);
    if (!newSlotSnap.exists) return {status: "NOT_FOUND"};

    const oldSlot = oldSlotSnap.exists ? (oldSlotSnap.data() || {}) : null;
    const newSlot = newSlotSnap.data() || {};

    // Prevent cross-seva rescheduling (e.g. moving Haar $101 into Vastra $151),
    // while allowing any prasad_* slot to move to any other prasad_* slot.
    if (oldSlot && sevaFamily(oldSlot.seva) !== sevaFamily(newSlot.seva)) {
      throw new HttpsError(
          "invalid-argument",
          "Cannot reschedule to a different seva type.",
      );
    }

    if (!callerIsAdmin && oldSlot && oldSlot.endAt &&
        typeof oldSlot.endAt.toDate === "function" &&
        oldSlot.endAt.toDate() < now) {
      return {status: "SLOT_PAST"};
    }
    if (newSlot.endAt && typeof newSlot.endAt.toDate === "function" &&
        newSlot.endAt.toDate() < now) {
      return {status: "SLOT_PAST"};
    }
    if ((newSlot.claimedCount || 0) >= (newSlot.capacity || 0)) {
      return {status: "SLOT_FULL"};
    }

    // Enforce monthly seva limit on target month (accounting for freeing
    // oldSlot when moving within the same seva and month).
    const maxPerMonth = (signup.limits && signup.limits.maxPerMonth) || {};
    const targetSeva = newSlot.seva;
    if (targetSeva && maxPerMonth[targetSeva]) {
      const targetMonth = slotMonthKey(newSlot);
      const oldMonth = oldSlot ? slotMonthKey(oldSlot) : null;
      if (targetMonth && targetMonth !== oldMonth) {
        const allSlotsSnap = await tx.get(slotsCol);
        const monthCount = allSlotsSnap.docs.reduce((sum, d) => {
          const s = d.data() || {};
          if (s.seva === targetSeva && slotMonthKey(s) === targetMonth) {
            return sum + (s.claimedCount || 0);
          }
          return sum;
        }, 0);
        if (monthCount >= maxPerMonth[targetSeva]) {
          return {status: "MONTH_LIMIT_REACHED", seva: targetSeva};
        }
      }
    }

    let blocked = (signup.blockedSundays &&
      typeof signup.blockedSundays === "object") ?
      {...signup.blockedSundays} : {};
    if ((signup.type === "sponsorship" || signup.type === "prasad") &&
        signup.groupId) {
      const eventsSnap = await tx.get(
          db.collection("events").where("groupId", "==", signup.groupId),
      );
      const zone = newSlot.timezone || "America/Los_Angeles";
      blocked = {
        ...blocked,
        ...blockedSundaysFromEventDocs(eventsSnap.docs, zone),
      };
    }
    const dateKey = slotDateKey(newSlot);
    if (dateKey && blocked[dateKey]) {
      return {status: "FESTIVAL_BLOCKED"};
    }

    // All reads done — perform atomic move.
    if (oldSlotSnap.exists) {
      const prev = Math.max(0, (oldSlot.claimedCount || 0) - 1);
      tx.update(oldSlotRef, {claimedCount: prev});
    }
    tx.update(newSlotRef, {claimedCount: (newSlot.claimedCount || 0) + 1});
    tx.update(entryRef, {
      slotId: newSlotId,
      updatedAt: admin.firestore.Timestamp.fromDate(now),
    });

    return {status: "SUCCESS", slotId: newSlotId};
  });

  return result;
}

exports.rescheduleEntry = onCall({maxInstances: MAX_INSTANCES}, (request) =>
  rescheduleEntryHandler({auth: request.auth, data: request.data}),
);

exports.escapeHtml = escapeHtml;
exports.stripHeaderNewlines = stripHeaderNewlines;
exports.escapeIcsText = escapeIcsText;
exports.isValidSingleEmail = isValidSingleEmail;
exports.isValidDocId = isValidDocId;
exports.isSafeHttpsUrl = isSafeHttpsUrl;
exports.sanitizeSheetCell = sanitizeSheetCell;
exports.sevaFamily = sevaFamily;
exports.isAdminAuthorizedForSignup = isAdminAuthorizedForSignup;
exports.buildCalendarIcs = buildCalendarIcs;
exports.buildSponsorshipSheetRow = buildSponsorshipSheetRow;
exports.blockedSundaysFromEventDocs = blockedSundaysFromEventDocs;
exports.bookSlotsHandler = bookSlotsHandler;
exports.rescheduleEntryHandler = rescheduleEntryHandler;
exports.cancelEntryHandler = cancelEntryHandler;
exports.updateMyEntryHandler = updateMyEntryHandler;
exports.recoverEntriesHandler = recoverEntriesHandler;
