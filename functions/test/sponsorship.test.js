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
});
