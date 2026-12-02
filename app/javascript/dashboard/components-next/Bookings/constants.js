// The statuses of a booking (see Booking#status), shown as Booked, Reschedule, and Cancel. A new booking has none until
// staff check it.
export const BOOKING_STATUSES = Object.freeze([
  'confirmed',
  'rescheduled',
  'cancelled',
]);

// The status a booking never leaves, which needs a reason (see Booking#cancel!).
export const BOOKING_CANCELLED_STATUS = 'cancelled';

export const BOOKING_STATUS_LABELS = Object.freeze({
  confirmed: 'BOOKINGS.STATUS.CONFIRMED',
  rescheduled: 'BOOKINGS.STATUS.RESCHEDULED',
  cancelled: 'BOOKINGS.STATUS.CANCELLED',
});

export const BOOKING_STATUS_CLASSES = Object.freeze({
  confirmed: 'bg-n-teal-3 text-n-teal-11',
  rescheduled: 'bg-n-iris-3 text-n-iris-11',
  cancelled: 'bg-n-slate-3 text-n-slate-11',
});

// Whether staff checked a booking's latest version (see Booking#review_condition); a cancelled booking's is
// not_applicable, which shows nothing.
export const BOOKING_REVIEW_CONDITIONS = Object.freeze({
  unchecked: 'unchecked',
  checked: 'checked',
  recheckRequired: 'recheck_required',
  notApplicable: 'not_applicable',
});

export const BOOKING_REVIEW_LABELS = Object.freeze({
  unchecked: 'BOOKINGS.REVIEW.UNCHECKED',
  checked: 'BOOKINGS.REVIEW.CHECKED',
  recheck_required: 'BOOKINGS.REVIEW.RECHECK_REQUIRED',
});

export const BOOKING_REVIEW_CLASSES = Object.freeze({
  unchecked: 'bg-n-slate-3 text-n-slate-11',
  checked: 'bg-n-teal-3 text-n-teal-11',
  recheck_required: 'bg-n-amber-3 text-n-amber-11',
});

// The longest reason a cancellation takes (see Booking::CANCEL_REASON_MAX_LENGTH).
export const BOOKING_CANCEL_REASON_MAX_LENGTH = 1000;

// The error_code of the 422 the bookings API returns when a confirmed booking holds the slot already (see
// CustomExceptions::Booking::SlotTaken); its message names that booking.
export const BOOKING_SLOT_TAKEN_ERROR = 'booking_slot_taken';

// The error_code of the 422 the bookings API returns when the booking changed after the page loaded it (see
// CustomExceptions::Booking::VersionConflict), so the page loads it again.
export const BOOKING_VERSION_CONFLICT_ERROR = 'booking_version_conflict';
