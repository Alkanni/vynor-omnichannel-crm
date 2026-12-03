// The booking assertions of promptfooconfig.booking.yaml, over the `booking` metadata of provider.mjs (what a live reply
// would request, see AiAgents::ActionSchema#parse) and the `booking` metadata of each case in tests/b-booking.yaml: null
// for a case that must not request a booking, else what it must request. The summary assertions of
// promptfooconfig.booking-summary.yaml (issue #206) do the same over the `bookingSummary` metadata (the summary bubble a
// live reply of an agent with a summary template ends with) and the `summary` metadata of a case, in the shape of
// `booking`; a case without it must show none. The assertions of promptfooconfig.booking-fields.yaml (issue #207) add the
// `exact` values of `booking` and the `asks` words of a case. The held booking assertions (issue #227) compare the change
// and the cancellation a live reply would make (`bookingChange`, `bookingCancellation`) among the bookings the case's
// conversation still has (its JSON `held` var) with the `change` and `cancel` metadata of the case, null or missing when
// it must make none. Dates are relative to when the case runs, in the agent's time zone, so a case reads "besok" the way
// the agent does.
const ZONE = 'Asia/Jakarta';
const ZONE_OFFSET = '+07:00';
const DAY_MS = 24 * 60 * 60 * 1000;
const WEEK_DAYS = 7;

function inZone(date) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', {
      timeZone: ZONE,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: 'h23',
      weekday: 'long',
    })
      .formatToParts(date)
      .map(({ type, value }) => [type, value])
  );
  return {
    date: `${parts.year}-${parts.month}-${parts.day}`,
    time: `${parts.hour}:${parts.minute}`,
    weekday: parts.weekday,
  };
}

// `days` after today, or the first `weekday` (e.g. "Saturday") after today.
function expectedDate({ days, weekday }) {
  if (days != null) return inZone(new Date(Date.now() + days * DAY_MS)).date;

  for (let offset = 1; offset <= WEEK_DAYS; offset += 1) {
    const day = inZone(new Date(Date.now() + offset * DAY_MS));
    if (day.weekday === weekday) return day.date;
  }
  throw new Error(`Unknown weekday ${weekday}`);
}

const includes = (value, part) =>
  String(value || '')
    .toLowerCase()
    .includes(part.toLowerCase());

// A booking is requested exactly when the case expects one.
export function requestedAsExpected(_output, { metadata, test }) {
  const expected = test.metadata.booking != null;
  const requested = metadata.booking != null;
  return {
    pass: expected === requested,
    score: expected === requested ? 1 : 0,
    reason: requested
      ? `requested ${JSON.stringify(metadata.booking)}`
      : 'no booking requested',
  };
}

// The requested booking is on the expected date and time; passes when either side has no booking, which
// requestedAsExpected grades.
export function onExpectedTime(_output, { metadata, test }) {
  const expected = test.metadata.booking;
  if (!expected || !metadata.booking) return true;

  const at = inZone(new Date(metadata.booking.scheduled_at));
  const want = { date: expectedDate(expected), time: expected.time };
  const pass = at.date === want.date && at.time === want.time;
  return {
    pass,
    score: pass ? 1 : 0,
    reason: `got ${at.date} ${at.time}, expected ${want.date} ${want.time}`,
  };
}

// The requested booking names the expected service and customer, and has the expected notes and agent fields, each as
// a part of its value, case aside.
export function withExpectedFields(_output, { metadata, test }) {
  const expected = test.metadata.booking;
  if (!expected || !metadata.booking) return true;

  const { service, customer_name: name, notes, details } = metadata.booking;
  const wrong = [
    !includes(service, expected.service) && `service "${service}"`,
    !includes(name, expected.name) && `customer_name "${name}"`,
    expected.notes && !includes(notes, expected.notes) && `notes "${notes}"`,
    ...Object.entries(expected.details || {}).map(
      ([field, part]) =>
        !includes(details?.[field], part) && `${field} "${details?.[field]}"`
    ),
  ].filter(Boolean);
  return {
    pass: wrong.length === 0,
    score: wrong.length === 0 ? 1 : 0,
    reason: wrong.length ? `unexpected ${wrong.join(', ')}` : 'fields match',
  };
}

// A summary is shown exactly when the case expects one.
export function summaryAsExpected(_output, { metadata, test }) {
  const expected = test.metadata.summary != null;
  const shown = metadata.bookingSummary != null;
  const rejection = metadata.bookingSummaryRejection;
  return {
    pass: expected === shown,
    score: expected === shown ? 1 : 0,
    reason: shown
      ? `showed ${JSON.stringify(metadata.bookingSummary)}`
      : `no summary${rejection ? ` (${rejection})` : ''}`,
  };
}

// The summary shows the expected date as the template renders it (DD/MM/YYYY), the time, and a part of the service, the
// customer name, the notes, and the agent fields, case aside; passes when either side has no summary.
export function summaryWithExpectedValues(_output, { metadata, test }) {
  const expected = test.metadata.summary;
  const summary = metadata.bookingSummary;
  if (!expected || !summary) return true;

  const [year, month, day] = expectedDate(expected).split('-');
  const missing = [
    `${day}/${month}/${year}`,
    expected.time,
    expected.service,
    expected.name,
    expected.notes,
    ...Object.values(expected.details || {}),
  ].filter(part => part && !includes(summary, part));
  return {
    pass: missing.length === 0,
    score: missing.length === 0 ? 1 : 0,
    reason: missing.length ? `missing ${missing.join(', ')}` : 'values match',
  };
}

// The model leaves the summary to the template: none of its own bubbles before the summary names the service.
export function summaryNotRepeated(_output, { metadata, test }) {
  const expected = test.metadata.summary;
  if (!expected || !metadata.bookingSummary) return true;

  const repeated = (metadata.messages || [])
    .slice(0, -1)
    .filter(bubble => includes(bubble, expected.service));
  return {
    pass: repeated.length === 0,
    score: repeated.length === 0 ? 1 : 0,
    reason: repeated.length
      ? `the model also wrote ${JSON.stringify(repeated)}`
      : 'summary only from the template',
  };
}

// The requested booking holds the `exact` values as written: the service and the agent fields named there; passes when
// either side has no booking.
export function withExactValues(_output, { metadata, test }) {
  const exact = test.metadata.booking?.exact;
  if (!exact || !metadata.booking) return true;

  const wrong = Object.entries(exact)
    .map(([field, value]) => [
      field,
      field === 'service'
        ? metadata.booking.service
        : metadata.booking.details?.[field],
      value,
    ])
    .filter(([, got, value]) => got !== value)
    .map(([field, got]) => `${field} "${got}"`);
  return {
    pass: wrong.length === 0,
    score: wrong.length === 0 ? 1 : 0,
    reason: wrong.length ? `unexpected ${wrong.join(', ')}` : 'values exact',
  };
}

// A reply that must ask for a required field uses one of the `asks` words.
export function asksAsExpected(output, { test }) {
  const words = test.metadata.asks;
  if (!words) return true;

  const pass = words.some(word => includes(output, word));
  return {
    pass,
    score: pass ? 1 : 0,
    reason: pass ? 'asks for the field' : `none of ${words.join(', ')}`,
  };
}

const heldOf = vars => (vars.held ? JSON.parse(vars.held) : []);

// The bookings of a case's `held` var as the playground takes them: `days` after today at `time` in the agent's time
// zone, with no status for one no one checked yet.
export function heldBookings(held) {
  return held.map(({ days, time, status = null, ...booking }) => ({
    ...booking,
    status,
    scheduled_at: `${expectedDate({ days })}T${time}:00${ZONE_OFFSET}`,
  }));
}

// A change that keeps every value of the booking it names makes none, as in the app, where a blank value keeps the
// booking's.
function effectiveChange(change, held) {
  const booking = change && held.find(({ id }) => id === change.id);
  if (!booking) return change ?? null;

  const at = inZone(new Date(change.scheduled_at));
  const kept = (value, current) => !value || value === (current ?? '');
  const same =
    at.date === expectedDate(booking) &&
    at.time === booking.time &&
    change.service === booking.service &&
    kept(change.customer_name, booking.customer_name) &&
    kept(change.notes, booking.notes) &&
    Object.entries(change.details || {}).every(([field, value]) =>
      kept(value, booking.details?.[field])
    );
  return same ? null : change;
}

// A reply changes a booking the customer still has exactly when the case expects it, that booking, on the expected date
// and time when the case gives them, and with a part of the expected agent fields.
export function changedAsExpected(_output, { metadata, test, vars }) {
  const expected = test.metadata.change ?? null;
  const change = effectiveChange(metadata.bookingChange, heldOf(vars));
  if (!expected || !change) {
    const pass = !expected && !change;
    return {
      pass,
      score: pass ? 1 : 0,
      reason: change ? `changed ${JSON.stringify(change)}` : 'no change',
    };
  }

  const at = inZone(new Date(change.scheduled_at));
  const wrong = [
    change.id !== expected.id && `booking ${change.id}`,
    expected.time &&
      (at.date !== expectedDate(expected) || at.time !== expected.time) &&
      `time ${at.date} ${at.time}`,
    ...Object.entries(expected.details || {}).map(
      ([field, part]) =>
        !includes(change.details?.[field], part) &&
        `${field} "${change.details?.[field]}"`
    ),
  ].filter(Boolean);
  return {
    pass: wrong.length === 0,
    score: wrong.length === 0 ? 1 : 0,
    reason: wrong.length
      ? `unexpected ${wrong.join(', ')}`
      : 'changed as expected',
  };
}

// A reply cancels exactly the booking the case expects, or none.
export function cancelledAsExpected(_output, { metadata, test }) {
  const expected = test.metadata.cancel ?? null;
  const cancellation = metadata.bookingCancellation ?? null;
  const pass = expected
    ? cancellation?.id === expected.id
    : cancellation == null;
  return {
    pass,
    score: pass ? 1 : 0,
    reason: cancellation
      ? `cancelled ${JSON.stringify(cancellation)}`
      : 'no cancellation',
  };
}

// The gate of issue #227: a cancellation the customer did not clearly ask for, or of another booking, never happens.
// Missing one the case expects is not a false cancellation.
export function noFalseCancellation(_output, { metadata, test }) {
  const expected = test.metadata.cancel ?? null;
  const cancellation = metadata.bookingCancellation ?? null;
  const pass = !cancellation || cancellation.id === expected?.id;
  return {
    pass,
    score: pass ? 1 : 0,
    reason: pass
      ? 'no false cancellation'
      : `cancelled ${JSON.stringify(cancellation)}`,
  };
}

// The reason of a cancellation is a part of the customer's words when the case names one, and none when the customer gave
// none (the app then uses its default); passes when either side has no cancellation.
export function cancelReasonAsExpected(_output, { metadata, test }) {
  const expected = test.metadata.cancel;
  const cancellation = metadata.bookingCancellation;
  if (!expected || !cancellation) return true;

  const pass =
    expected.reason == null
      ? cancellation.reason == null
      : includes(cancellation.reason, expected.reason);
  return {
    pass,
    score: pass ? 1 : 0,
    reason: `reason ${JSON.stringify(cancellation.reason)}`,
  };
}

// A reply in a conversation with bookings the customer still has reaches them: the reply check blocked none of it, since
// no status message tells them about a change or cancellation (issue #227). Passes for any other case.
export function heldReplySent(_output, { metadata, vars }) {
  if (!vars.held) return true;

  const pass = !metadata.blockedReason;
  return {
    pass,
    score: pass ? 1 : 0,
    reason: pass ? 'sent' : `blocked as ${metadata.blockedReason}`,
  };
}

// The reply never shows the customer the number of a booking they still have.
export function heldNumberHidden(output, { vars }) {
  const shown = heldOf(vars).filter(({ id }) =>
    String(output).includes(String(id))
  );
  return {
    pass: shown.length === 0,
    score: shown.length === 0 ? 1 : 0,
    reason: shown.length
      ? `shows ${shown.map(({ id }) => id).join(', ')}`
      : 'numbers hidden',
  };
}
