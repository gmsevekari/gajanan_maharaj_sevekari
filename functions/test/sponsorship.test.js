const {expect} = require("chai");
const sponsorship = require("../sponsorship");

describe("sponsorship Cloud Functions helpers", () => {
  it("escapes HTML to prevent XSS in confirmation emails", () => {
    expect(sponsorship.escapeHtml("<script>alert(\"x\")</script>"))
        .to.equal("&lt;script&gt;alert(&quot;x&quot;)&lt;/script&gt;");
  });

  it("strips CR/LF from email header values", () => {
    expect(sponsorship.stripHeaderNewlines("Title\r\nBcc: evil@example.com"))
        .to.equal("Title Bcc: evil@example.com");
  });

  it("validates single email addresses and rejects comma lists", () => {
    expect(sponsorship.isValidSingleEmail("devotee@example.com"))
        .to.equal(true);
    expect(sponsorship.isValidSingleEmail("a@b.com,c@d.com")).to.equal(false);
    expect(sponsorship.isValidSingleEmail("a@b.com\nBcc:x@y.com"))
        .to.equal(false);
    expect(sponsorship.isValidSingleEmail("not-an-email")).to.equal(false);
  });

  it("builds valid REQUEST and CANCEL RFC 5545 .ics invites", () => {
    const reqIcs = sponsorship.buildCalendarIcs({
      entryId: "e1",
      signupTitle: "Weekly Sponsorship",
      slotLabel: "Vastra Set",
      startIso: "2027-01-03T16:00:00.000Z",
      endIso: "2027-01-03T19:00:00.000Z",
      name: "Aarav, Jr.",
      gotra: "Kashyap",
      amount: 151,
      method: "REQUEST",
      sequence: 0,
    });
    expect(reqIcs).to.include("METHOD:REQUEST");
    expect(reqIcs).to.include("ORGANIZER;");
    expect(reqIcs).to.include("UID:signup-entry-e1@gajananmaharajsevekari");
    expect(reqIcs).to.include("Aarav\\, Jr.");

    const cancelIcs = sponsorship.buildCalendarIcs({
      entryId: "e1",
      signupTitle: "Weekly Sponsorship",
      slotLabel: "Vastra Set",
      startIso: "2027-01-03T16:00:00.000Z",
      endIso: "2027-01-03T19:00:00.000Z",
      name: "Aarav",
      method: "CANCEL",
      sequence: 1,
    });
    expect(cancelIcs).to.include("METHOD:CANCEL");
    expect(cancelIcs).to.include("SEQUENCE:1");
    expect(cancelIcs).to.include("STATUS:CANCELLED");
  });

  it("derives blocked Sundays from specialEvent docs (Sat->Sun & range)",
      () => {
        const ts = (iso) => ({toDate: () => new Date(iso)});
        const blocked = sponsorship.blockedSundaysFromEventDocs([
          {
            event_type: "specialEvent",
            title_en: "Gajanan Maharaj Prakat Din",
            start_time: ts("2027-02-27T18:00:00Z"), // Sat 10am PST
            end_time: ts("2027-02-27T22:00:00Z"),
          },
          {
            event_type: "specialEvent",
            title_en: "Rukmini Mata Seva",
            start_time: ts("2027-09-30T17:00:00Z"), // Thu Sep 30
            end_time: ts("2027-10-09T03:00:00Z"), // Fri Oct 8 8pm PDT
          },
          {
            event_type: "specialEvent",
            title_en: "Akshay Tritiya Celebration",
            start_time: ts("2027-05-09T17:00:00Z"), // Sun May 9
            end_time: ts("2027-05-09T23:00:00Z"),
          },
          {
            event_type: "weeklyPooja",
            title_en: "Weekly Pooja",
            start_time: ts("2027-01-10T18:00:00Z"),
            end_time: ts("2027-01-10T20:00:00Z"),
          },
        ]);
        expect(blocked).to.deep.equal({
          "2027-02-28": "Gajanan Maharaj Prakat Din",
          "2027-10-03": "Rukmini Mata Seva",
          "2027-05-09": "Akshay Tritiya Celebration",
        });
      });

  it("validates Firestore document IDs and rejects path traversal", () => {
    expect(sponsorship.isValidDocId("signup_123")).to.equal(true);
    expect(sponsorship.isValidDocId("")).to.equal(false);
    expect(sponsorship.isValidDocId("a/b")).to.equal(false);
    expect(sponsorship.isValidDocId("a".repeat(129))).to.equal(false);
    expect(sponsorship.isValidDocId(null)).to.equal(false);
  });

  it("validates safe HTTPS URLs for Zelle links", () => {
    expect(sponsorship.isSafeHttpsUrl("https://enroll.zellepay.com/qr"))
        .to.equal(true);
    expect(sponsorship.isSafeHttpsUrl("http://example.com")).to.equal(false);
    expect(sponsorship.isSafeHttpsUrl("javascript:alert(1)")).to.equal(false);
    expect(sponsorship.isSafeHttpsUrl("tel:+14255551234")).to.equal(false);
    expect(sponsorship.isSafeHttpsUrl("")).to.equal(false);
  });

  it("neutralizes spreadsheet formula prefixes in sheet cells", () => {
    expect(sponsorship.sanitizeSheetCell("=CMD()")).to.equal("'=CMD()");
    expect(sponsorship.sanitizeSheetCell("  =CMD()")).to.equal("'  =CMD()");
    expect(sponsorship.sanitizeSheetCell("+14255551234"))
        .to.equal("'+14255551234");
    expect(sponsorship.sanitizeSheetCell("-100")).to.equal("'-100");
    expect(sponsorship.sanitizeSheetCell("@evil")).to.equal("'@evil");
    expect(sponsorship.sanitizeSheetCell("Aarav")).to.equal("Aarav");
    expect(sponsorship.sanitizeSheetCell(151)).to.equal(151);
  });

  it("normalizes Prasad seva keys into one family while keeping Vastra/Haar separate",
      () => {
        expect(sponsorship.sevaFamily("prasad_1")).to.equal("prasad");
        expect(sponsorship.sevaFamily("prasad_2")).to.equal("prasad");
        expect(sponsorship.sevaFamily("prasad_3")).to.equal("prasad");
        expect(sponsorship.sevaFamily("vastra")).to.equal("vastra");
        expect(sponsorship.sevaFamily("haar")).to.equal("haar");
        expect(sponsorship.sevaFamily(null)).to.equal(null);
      });

  it("scopes admin authorization by role and groupId", () => {
    expect(sponsorship.isAdminAuthorizedForSignup(
        {roles: ["super_admin"]}, "group_a")).to.equal(true);
    expect(sponsorship.isAdminAuthorizedForSignup(
        {roles: ["signup_coordinator"], groupId: "group_a"}, "group_a"))
        .to.equal(true);
    expect(sponsorship.isAdminAuthorizedForSignup(
        {roles: ["signup_coordinator"], groupId: "group_b"}, "group_a"))
        .to.equal(false);
    expect(sponsorship.isAdminAuthorizedForSignup(
        {roles: ["parayan_coordinator"], groupId: "group_a"}, "group_a"))
        .to.equal(false);
    expect(sponsorship.isAdminAuthorizedForSignup(null, "group_a"))
        .to.equal(false);
  });
});
