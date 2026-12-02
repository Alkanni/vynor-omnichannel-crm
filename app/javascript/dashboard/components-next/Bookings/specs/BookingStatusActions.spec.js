import { flushPromises, shallowMount } from '@vue/test-utils';
import { useAlert } from 'dashboard/composables';
import BookingsAPI from 'dashboard/api/bookings';
import Button from 'dashboard/components-next/button/Button.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import BookingStatusActions from '../BookingStatusActions.vue';

vi.mock('dashboard/api/bookings', () => ({
  default: { review: vi.fn(), update: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const booking = {
  id: 7,
  status: null,
  version: 2,
  review_condition: 'unchecked',
  service: 'Cuci salon',
};

const openDialog = vi.fn();
const closeDialog = vi.fn();
const DialogStub = {
  name: 'Dialog',
  props: ['disableConfirmButton'],
  emits: ['confirm'],
  setup(_, { expose }) {
    expose({ open: openDialog, close: closeDialog });
  },
  template: '<div><slot /></div>',
};

const mountActions = (props = {}) =>
  shallowMount(BookingStatusActions, {
    props: { booking, canReview: true, ...props },
    global: { stubs: { Dialog: DialogStub } },
  });

const button = (wrapper, label) =>
  wrapper
    .findAllComponents(Button)
    .find(candidate => candidate.props('label') === label);
const checkButton = wrapper => button(wrapper, 'BOOKINGS.REVIEW.MARK_CHECKED');
const cancelButton = wrapper => button(wrapper, 'BOOKINGS.CANCEL_DIALOG.OPEN');
const badges = wrapper => wrapper.findAll('span').map(badge => badge.text());
// The shallow Button stub keeps disabled as an attribute, written as text.
const isDisabled = candidate => candidate.attributes('disabled') === 'true';

const conflict = {
  response: {
    status: 422,
    data: { message: 'Changed', error_code: 'booking_version_conflict' },
  },
};

const cancelWith = async (wrapper, reason) => {
  cancelButton(wrapper).vm.$emit('click');
  wrapper.findComponent(TextArea).vm.$emit('update:modelValue', reason);
  await flushPromises();
  wrapper.findComponent(DialogStub).vm.$emit('confirm');
  await flushPromises();
};

describe('BookingStatusActions', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('shows no status badge for a new booking, only that it is not checked', () => {
    expect(badges(mountActions())).toEqual(['BOOKINGS.REVIEW.UNCHECKED']);
  });

  it('shows the status and the review condition, each with its colour', () => {
    const wrapper = mountActions({
      booking: {
        ...booking,
        status: 'rescheduled',
        review_condition: 'recheck_required',
      },
    });
    const [status, review] = wrapper.findAll('span');

    expect(status.text()).toBe('BOOKINGS.STATUS.RESCHEDULED');
    expect(status.classes()).toContain('bg-n-iris-3');
    expect(review.text()).toBe('BOOKINGS.REVIEW.RECHECK_REQUIRED');
    expect(review.classes()).toContain('bg-n-amber-3');
  });

  it('shows only the status of a cancelled booking, with no cancel action and the check off', () => {
    const wrapper = mountActions({
      booking: {
        ...booking,
        status: 'cancelled',
        review_condition: 'not_applicable',
      },
    });

    expect(badges(wrapper)).toEqual(['BOOKINGS.STATUS.CANCELLED']);
    expect(cancelButton(wrapper)).toBeUndefined();
    expect(isDisabled(checkButton(wrapper))).toBe(true);
  });

  it('keeps the check off until the page allows it, and for a checked booking', () => {
    expect(isDisabled(checkButton(mountActions({ canReview: false })))).toBe(
      true
    );

    const checked = mountActions({
      booking: { ...booking, status: 'confirmed', review_condition: 'checked' },
    });
    expect(badges(checked)).toEqual([
      'BOOKINGS.STATUS.CONFIRMED',
      'BOOKINGS.REVIEW.CHECKED',
    ]);
    expect(isDisabled(checkButton(checked))).toBe(true);

    expect(isDisabled(checkButton(mountActions()))).toBe(false);
  });

  it('checks the booking at the version it shows and passes on the updated booking', async () => {
    const reviewed = {
      ...booking,
      status: 'confirmed',
      review_condition: 'checked',
    };
    BookingsAPI.review.mockResolvedValue({ data: reviewed });
    const wrapper = mountActions();

    checkButton(wrapper).vm.$emit('click');
    await flushPromises();

    expect(BookingsAPI.review).toHaveBeenCalledWith(7, 2);
    expect(wrapper.emitted('updated')).toEqual([[reviewed]]);
    expect(useAlert).toHaveBeenCalledWith('BOOKINGS.REVIEW.SUCCESS');
  });

  it('names the booking holding the slot when the check is refused for it', async () => {
    BookingsAPI.review.mockRejectedValue({
      response: {
        data: {
          message: 'Booking #3 holds it',
          error_code: 'booking_slot_taken',
        },
      },
    });
    const wrapper = mountActions();

    checkButton(wrapper).vm.$emit('click');
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith('Booking #3 holds it');
    expect(wrapper.emitted('updated')).toBeUndefined();
    expect(wrapper.emitted('stale')).toBeUndefined();
  });

  it('says the booking changed and asks the page to load it again when the version is old', async () => {
    BookingsAPI.review.mockRejectedValue(conflict);
    const wrapper = mountActions();

    checkButton(wrapper).vm.$emit('click');
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith('BOOKINGS.VERSION_CONFLICT');
    expect(wrapper.emitted('stale')).toHaveLength(1);
    expect(wrapper.emitted('updated')).toBeUndefined();
  });

  it('cancels only with a reason, sent trimmed with the version it shows', async () => {
    const cancelled = { ...booking, status: 'cancelled', version: 3 };
    BookingsAPI.update.mockResolvedValue({ data: cancelled });
    const wrapper = mountActions();

    cancelButton(wrapper).vm.$emit('click');
    await flushPromises();
    expect(openDialog).toHaveBeenCalled();
    expect(
      wrapper.findComponent(DialogStub).props('disableConfirmButton')
    ).toBe(true);
    wrapper.findComponent(DialogStub).vm.$emit('confirm');
    await flushPromises();
    expect(BookingsAPI.update).not.toHaveBeenCalled();

    await cancelWith(wrapper, '  Pelanggan sakit  ');

    expect(BookingsAPI.update).toHaveBeenCalledWith(7, {
      status: 'cancelled',
      cancel_reason: 'Pelanggan sakit',
      version: 2,
    });
    expect(closeDialog).toHaveBeenCalled();
    expect(wrapper.emitted('updated')).toEqual([[cancelled]]);
    expect(useAlert).toHaveBeenCalledWith('BOOKINGS.CANCEL_DIALOG.SUCCESS');
  });

  it('asks the page to load the booking again when a cancellation finds it changed', async () => {
    BookingsAPI.update.mockRejectedValue(conflict);
    const wrapper = mountActions();

    await cancelWith(wrapper, 'Pelanggan sakit');

    expect(useAlert).toHaveBeenCalledWith('BOOKINGS.VERSION_CONFLICT');
    expect(wrapper.emitted('stale')).toHaveLength(1);
  });

  it('starts each cancellation with an empty reason', async () => {
    BookingsAPI.update.mockRejectedValue(new Error('Network Error'));
    const wrapper = mountActions();

    await cancelWith(wrapper, 'Pelanggan sakit');
    expect(useAlert).toHaveBeenCalledWith('BOOKINGS.UPDATE_ERROR');

    cancelButton(wrapper).vm.$emit('click');
    await flushPromises();
    expect(wrapper.findComponent(TextArea).props('modelValue')).toBe('');
  });
});
