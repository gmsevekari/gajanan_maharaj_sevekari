const admin = require("firebase-admin");

// Initialize Firebase Admin once at the entry point
admin.initializeApp();

/**
 * Re-export functions from modular files.
 * This keeps index.js clean while maintaining the same deployment interface.
 */

const parayan = require("./parayan");
const notifications = require("./notifications");
const namjap = require("./namjap");
const vaari = require("./vaari");
const signups = require("./signups");
const signupReminders = require("./signupReminders");
const sponsorship = require("./sponsorship");

// Parayan Management
exports.updateParayanStatuses = parayan.updateParayanStatuses;
exports.allocateParayanAdhyays = parayan.allocateParayanAdhyays;
exports.adminAddParticipants = parayan.adminAddParticipants;
exports.claimParayanAllocation = parayan.claimParayanAllocation;

// Group Namjap Management
exports.updateNamjapStatuses = namjap.updateNamjapStatuses;

// Vaari Event Management
exports.updateVaariStatuses = vaari.updateVaariStatuses;

// Sign-Up Management
exports.claimSignupEntries = signups.claimSignupEntries;
exports.updateSignupStatuses = signups.updateSignupStatuses;
exports.bookSlots = sponsorship.bookSlots;
exports.cancelEntry = sponsorship.cancelEntry;
exports.rescheduleEntry = sponsorship.rescheduleEntry;
exports.updateMyEntry = sponsorship.updateMyEntry;
exports.recoverEntries = sponsorship.recoverEntries;
exports.onSignupEmailEvent = sponsorship.onSignupEmailEvent;

// Notifications & Reminders
exports.sendTempleNotification = notifications.sendTempleNotification;
exports.sendParayanReminders = notifications.sendParayanReminders;
exports.onTypoReportCreated = notifications.onTypoReportCreated;
exports.sendSignupReminders = signupReminders.sendSignupReminders;
