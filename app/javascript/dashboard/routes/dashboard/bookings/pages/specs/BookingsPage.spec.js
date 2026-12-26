import {
  enableAutoUnmount,
  flushPromises,
  shallowMount,
} from '@vue/test-utils';
import BookingsAPI from 'dashboard/api/bookings';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import BookingStatusActions from 'dashboard/components-next/Bookings/BookingStatusActions.vue';
import BookingsPage from '../BookingsPage.vue';

const { enabledFlags, route, router } = await vi.hoisted(async () => {
  const { reactive, ref } = await import('vue');
  const currentRoute = reactive({
    name: 'bookings_index',
    params: { accountId: '1' },
    query: {},
  });
  return {
    enabledFlags: ref([]),
    route: currentRoute,
    router: {
      replace: vi.fn(({ query }) => {
        currentRoute.query = query;
      }),
    },
  };
});

vi.mock('dashboard/api/bookings', () => ({ default: { list: vi.fn() } }));
vi.mock('dashboard/composables/useAccount', () => ({
  useAccount: () => ({
    isCloudFeatureEnabled: flag => enabledFlags.value.includes(flag),
  }),
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: { value: 'en-GB' } }),
}));
vi.mock('vue-router', () => ({
  useRoute: () => route,
  useRouter: () => router,
}));

// Today in the viewer's time zone (TZ=UTC in the test run).
const TODAY = '2026-11-20T00:00:00.000Z';

const openForm = vi.fn();
const FormStub = {
  name: 'BookingFormDialog',
  props: ['conversationId'],
  emits: ['saved', 'stale'],
  setup(_, { expose }) {
    expose({ open: openForm });
    return () => null;
  },
};

const openPicker = vi.fn();
const PickerStub = {
  name: 'BookingConversationPicker',
  emits: ['selected'],
  setup(_, { expose }) {
    expose({ open: openPicker });
    return () => null;
  },
};

const openDetail = vi.fn();
const DetailStub = {
  name: 'BookingDetailDialog',
  emits: ['conversationOpened'],
  setup(_, { expose }) {
    expose({ open: openDetail });
    return () => null;
  },
};

// The table renders its rows through slots, which shallow stubs leave out.
const tableStubs = {
  BaseTable: {
    props: ['items', 'headers'],
    template: `<div>
      <div v-for="(header, index) in headers" :key="index" class="header">
        <slot :name="'header-' + index" :header="header">{{ header }}</slot>
      </div>
      <slot name="row" :items="items" />
    </div>`,
  },
  BaseTableRow: { template: '<div><slot /></div>' },
  BaseTableCell: { template: '<div><slot /></div>' },
};

const mountPage = () =>
  shallowMount(BookingsPage, {
    global: {
      stubs: {
        RouterLink: true,
        BookingFormDialog: FormStub,
        BookingConversationPicker: PickerStub,
        BookingDetailDialog: DetailStub,
        ...tableStubs,
      },
    },
  });

const lastListParams = () => BookingsAPI.list.mock.lastCall[0];

describe('BookingsPage', () => {
  // The flags are shared, so a page left mounted would fetch when a later example changes them.
  enableAutoUnmount(afterEach);

  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['Date'] });
    vi.setSystemTime(new Date('2026-11-20T10:00:00Z'));
    enabledFlags.value = ['bookings'];
    route.query = {};
    router.replace.mockClear();
    BookingsAPI.list.mockResolvedValue({
      data: { payload: [], meta: { count: 60, current_page: 1 } },
    });
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('loads nothing and says so while the account lacks the bookings feature', async () => {
    enabledFlags.value = [];
    const wrapper = mountPage();
    await flushPromises();

    expect(BookingsAPI.list).not.toHaveBeenCalled();
    expect(wrapper.text()).toContain('BOOKINGS.DISABLED');
  });

  describe('Add booking', () => {
    const addButtons = wrapper =>
      wrapper
        .findAllComponents(Button)
        .filter(button => button.props('label') === 'BOOKINGS.FORM.ADD');

    it('is offered only while the account has the bookings feature, and opens the picker', async () => {
      enabledFlags.value = [];
      const disabled = mountPage();
      await flushPromises();
      expect(addButtons(disabled)).toHaveLength(0);
      disabled.unmount();

      enabledFlags.value = ['bookings'];
      const wrapper = mountPage();
      await flushPromises();
      const [add] = addButtons(wrapper);
      add.vm.$emit('click');
      expect(openPicker).toHaveBeenCalledTimes(1);
    });

    it('opens the form for the conversation chosen in the picker, with the contact name', async () => {
      const wrapper = mountPage();
      await flushPromises();
      const form = wrapper.findComponent(FormStub);
      let conversationAtOpen;
      openForm.mockImplementation(() => {
        conversationAtOpen = form.props('conversationId');
      });

      wrapper
        .findComponent(PickerStub)
        .vm.$emit('selected', { conversationId: 42, customerName: 'Ana' });
      await flushPromises();

      expect(openForm).toHaveBeenCalledWith({ customerName: 'Ana' });
      expect(conversationAtOpen).toBe(42);
    });

    it('loads the list again with the same tab, dates, search, and sort once a new booking is saved', async () => {
      route.query = {
        tab: 'confirmed',
        from: '2026-11-01',
        to: '2026-11-30',
        q: 'B 12',
        sort: '-created_at',
      };
      const wrapper = mountPage();
      await flushPromises();
      expect(BookingsAPI.list).toHaveBeenCalledTimes(1);
      const firstParams = lastListParams();

      wrapper.findComponent(FormStub).vm.$emit('saved', {
        id: 99,
        status: 'confirmed',
        version: 1,
      });
      await flushPromises();

      expect(BookingsAPI.list).toHaveBeenCalledTimes(2);
      expect(lastListParams()).toEqual(firstParams);
      expect(firstParams).toMatchObject({
        status: 'confirmed',
        q: 'B 12',
        sort: '-created_at',
      });
    });
  });

  it('loads the first page of bookings from today on', async () => {
    mountPage();
    await flushPromises();

    expect(BookingsAPI.list).toHaveBeenCalledTimes(1);
    expect(lastListParams()).toEqual({
      from: TODAY,
      to: undefined,
      sort: 'upcoming',
      page: 1,
    });
  });

  it('offers All, the review tabs, then a tab for each status', async () => {
    const wrapper = mountPage();
    await flushPromises();

    expect(wrapper.findComponent(TabBar).props('tabs')).toEqual([
      { value: 'all', label: 'BOOKINGS.FILTERS.ALL' },
      { value: 'unchecked', label: 'BOOKINGS.FILTERS.NOT_CHECKED' },
      { value: 'needs_check', label: 'BOOKINGS.FILTERS.NEEDS_CHECK' },
      { value: 'confirmed', label: 'BOOKINGS.STATUS.CONFIRMED' },
      { value: 'rescheduled', label: 'BOOKINGS.STATUS.RESCHEDULED' },
      { value: 'cancelled', label: 'BOOKINGS.STATUS.CANCELLED' },
    ]);
  });

  it('filters the review tabs by review and the status tabs by status', async () => {
    const wrapper = mountPage();
    await flushPromises();
    const tabBar = wrapper.findComponent(TabBar);

    tabBar.vm.$emit('tabChanged', { value: 'unchecked' });
    await flushPromises();
    expect(lastListParams()).toEqual({
      review: 'unchecked',
      from: TODAY,
      to: undefined,
      sort: 'upcoming',
      page: 1,
    });

    tabBar.vm.$emit('tabChanged', { value: 'needs_check' });
    await flushPromises();
    expect(lastListParams()).toMatchObject({ review: 'needs_check' });

    tabBar.vm.$emit('tabChanged', { value: 'rescheduled' });
    await flushPromises();
    expect(lastListParams()).toEqual({
      status: 'rescheduled',
      from: TODAY,
      to: undefined,
      sort: 'upcoming',
      page: 1,
    });
  });

  it('loads the bookings once the account features arrive after the page', async () => {
    enabledFlags.value = [];
    mountPage();
    await flushPromises();

    enabledFlags.value = ['bookings'];
    await flushPromises();

    expect(BookingsAPI.list).toHaveBeenCalledTimes(1);
  });

  it('goes back to the first page with one request when the status tab changes', async () => {
    const wrapper = mountPage();
    await flushPromises();
    wrapper.findComponent(PaginationFooter).vm.$emit('update:currentPage', 2);
    await flushPromises();
    expect(lastListParams()).toMatchObject({ page: 2 });

    wrapper.findComponent(TabBar).vm.$emit('tabChanged', {
      value: 'confirmed',
    });
    await flushPromises();

    expect(BookingsAPI.list).toHaveBeenCalledTimes(3);
    expect(lastListParams()).toEqual({
      status: 'confirmed',
      from: TODAY,
      to: undefined,
      sort: 'needs_check',
      page: 1,
    });
  });

  it('includes the whole To day by ending the range at the start of the next day', async () => {
    const wrapper = mountPage();
    await flushPromises();

    wrapper
      .findAllComponents(Input)[2]
      .vm.$emit('update:modelValue', '2026-11-30');
    await flushPromises();

    expect(lastListParams()).toMatchObject({
      from: TODAY,
      to: '2026-12-01T00:00:00.000Z',
    });
  });

  it('lists the Booked tab with the bookings to check first, and the Cancel tab with the latest cancelled first', async () => {
    const wrapper = mountPage();
    await flushPromises();
    const tabBar = wrapper.findComponent(TabBar);

    tabBar.vm.$emit('tabChanged', { value: 'confirmed' });
    await flushPromises();
    expect(lastListParams()).toMatchObject({ sort: 'needs_check' });

    tabBar.vm.$emit('tabChanged', { value: 'cancelled' });
    await flushPromises();
    expect(lastListParams()).toMatchObject({ sort: '-updated_at' });
  });

  it('sorts a column by its first order, then its second, then the tab order, on header clicks', async () => {
    const wrapper = mountPage();
    await flushPromises();
    const sortButtons = wrapper.findAll('.header button');
    expect(sortButtons.map(button => button.text())).toEqual([
      'BOOKINGS.TABLE.SCHEDULE',
      'BOOKINGS.TABLE.CREATED',
      'BOOKINGS.TABLE.CUSTOMER',
      'BOOKINGS.TABLE.STATUS',
    ]);
    const createdHeader = sortButtons[1];

    await createdHeader.trigger('click');
    await flushPromises();
    expect(lastListParams()).toMatchObject({ sort: '-created_at', page: 1 });
    await createdHeader.trigger('click');
    await flushPromises();
    expect(lastListParams()).toMatchObject({ sort: 'created_at' });
    await createdHeader.trigger('click');
    await flushPromises();
    expect(lastListParams()).toMatchObject({ sort: 'upcoming' });

    await sortButtons[3].trigger('click');
    await flushPromises();
    expect(lastListParams()).toMatchObject({ sort: 'status' });

    // A tab lists in its own order again.
    wrapper
      .findComponent(TabBar)
      .vm.$emit('tabChanged', { value: 'cancelled' });
    await flushPromises();
    expect(lastListParams()).toMatchObject({ sort: '-updated_at' });
  });

  it('searches the typed text once typing stops, from the first page', async () => {
    // The Date-only fake of beforeEach stays installed when faked again, so swap it for one that also holds the debounce.
    vi.useRealTimers();
    vi.useFakeTimers({ toFake: ['Date', 'setTimeout', 'clearTimeout'] });
    vi.setSystemTime(new Date('2026-11-20T10:00:00Z'));
    const wrapper = mountPage();
    await flushPromises();
    wrapper.findComponent(PaginationFooter).vm.$emit('update:currentPage', 2);
    await flushPromises();
    const search = wrapper.findAllComponents(Input)[0];

    search.vm.$emit('update:modelValue', ' B 12');
    await flushPromises();
    vi.advanceTimersByTime(300);
    search.vm.$emit('update:modelValue', ' B 1234 ');
    await flushPromises();
    vi.advanceTimersByTime(300);
    await flushPromises();
    expect(BookingsAPI.list).toHaveBeenCalledTimes(2);

    vi.advanceTimersByTime(100);
    await flushPromises();
    expect(BookingsAPI.list).toHaveBeenCalledTimes(3);
    expect(lastListParams()).toMatchObject({ q: 'B 1234', page: 1 });
  });

  it('sets From and To to today, tomorrow, or this week from Monday', async () => {
    const wrapper = mountPage();
    await flushPromises();
    const quickRange = label =>
      wrapper
        .findAllComponents(Button)
        .find(button => button.props('label') === label);

    quickRange('BOOKINGS.FILTERS.TOMORROW').vm.$emit('click');
    await flushPromises();
    expect(lastListParams()).toMatchObject({
      from: '2026-11-21T00:00:00.000Z',
      to: '2026-11-22T00:00:00.000Z',
    });
    expect(quickRange('BOOKINGS.FILTERS.TOMORROW').props('variant')).toBe(
      'faded'
    );

    quickRange('BOOKINGS.FILTERS.THIS_WEEK').vm.$emit('click');
    await flushPromises();
    expect(lastListParams()).toMatchObject({
      from: '2026-11-16T00:00:00.000Z',
      to: '2026-11-23T00:00:00.000Z',
    });

    quickRange('BOOKINGS.FILTERS.TODAY').vm.$emit('click');
    await flushPromises();
    expect(lastListParams()).toMatchObject({
      from: TODAY,
      to: '2026-11-21T00:00:00.000Z',
    });
  });

  it('keeps the tab, dates, search, sort, and page in the URL, without the defaults', async () => {
    const wrapper = mountPage();
    await flushPromises();
    expect(router.replace).not.toHaveBeenCalled();

    wrapper
      .findComponent(TabBar)
      .vm.$emit('tabChanged', { value: 'cancelled' });
    await flushPromises();
    expect(route.query).toEqual({ tab: 'cancelled' });

    await wrapper.findAll('.header button')[1].trigger('click');
    wrapper.findAllComponents(Input)[1].vm.$emit('update:modelValue', '');
    wrapper
      .findAllComponents(Input)[2]
      .vm.$emit('update:modelValue', '2026-11-30');
    await flushPromises();
    wrapper.findComponent(PaginationFooter).vm.$emit('update:currentPage', 2);
    await flushPromises();

    expect(route.query).toEqual({
      tab: 'cancelled',
      from: '',
      to: '2026-11-30',
      sort: '-created_at',
      page: '2',
    });
  });

  it('starts from the filters of the URL, as after a refresh, back, or a shared link', async () => {
    route.query = {
      tab: 'cancelled',
      from: '',
      to: '2026-11-30',
      q: 'B 1234',
      sort: '-created_at',
      page: '2',
    };
    const wrapper = mountPage();
    await flushPromises();

    expect(BookingsAPI.list).toHaveBeenCalledTimes(1);
    expect(lastListParams()).toEqual({
      status: 'cancelled',
      from: undefined,
      to: '2026-12-01T00:00:00.000Z',
      q: 'B 1234',
      sort: '-created_at',
      page: 2,
    });
    expect(wrapper.findComponent(TabBar).props('initialActiveTab')).toBe(5);
    expect(wrapper.findAllComponents(Input)[0].props('modelValue')).toBe(
      'B 1234'
    );
    expect(router.replace).not.toHaveBeenCalled();
  });

  it('ignores the filters of the URL it does not know and drops them from the URL', async () => {
    route.query = {
      tab: 'archived',
      from: '2026-20-45',
      to: 'tomorrow',
      sort: 'id',
      page: '-3',
    };
    mountPage();
    await flushPromises();

    expect(lastListParams()).toEqual({
      from: TODAY,
      to: undefined,
      sort: 'upcoming',
      page: 1,
    });
    expect(route.query).toEqual({});
  });

  it('shows only the bookings of the tab chosen last when an earlier list loads later', async () => {
    const listOf = (id, status, name) => ({
      data: {
        payload: [
          {
            id,
            status,
            version: 1,
            review_condition: 'not_applicable',
            scheduled_at: '2026-11-21T03:00:00Z',
            created_at: '2026-11-19T03:00:00Z',
            service: 'Cuci salon',
            customer_name: name,
            details: {},
            contact: { id, name, phone_number: null },
            conversation: { id, display_id: id, inbox_id: 1 },
          },
        ],
        meta: { count: 1 },
      },
    });
    const all = listOf(1, null, 'Budi');
    const cancelled = listOf(2, 'cancelled', 'Sari');
    let firstSignal;
    // Like axios, a request whose signal aborts rejects with CanceledError.
    BookingsAPI.list
      .mockImplementationOnce(
        (_params, { signal }) =>
          new Promise((resolve, reject) => {
            firstSignal = signal;
            signal.addEventListener('abort', () =>
              reject(
                Object.assign(new Error('canceled'), { name: 'CanceledError' })
              )
            );
            setTimeout(() => resolve(all), 1500);
          })
      )
      .mockResolvedValueOnce(cancelled);
    vi.useRealTimers();
    vi.useFakeTimers({ toFake: ['Date', 'setTimeout', 'clearTimeout'] });
    vi.setSystemTime(new Date('2026-11-20T10:00:00Z'));
    const wrapper = mountPage();
    await flushPromises();

    wrapper
      .findComponent(TabBar)
      .vm.$emit('tabChanged', { value: 'cancelled' });
    await flushPromises();
    vi.advanceTimersByTime(1500);
    await flushPromises();

    expect(firstSignal.aborted).toBe(true);
    expect(wrapper.text()).toContain('Sari');
    expect(wrapper.text()).not.toContain('Budi');
    expect(wrapper.text()).not.toContain('BOOKINGS.LOAD_ERROR');
  });

  it('says when the bookings could not be loaded', async () => {
    BookingsAPI.list.mockRejectedValue(new Error('Network Error'));
    const wrapper = mountPage();
    await flushPromises();

    expect(wrapper.text()).toContain('BOOKINGS.LOAD_ERROR');
  });

  describe('with a booking that can still change and a cancelled one', () => {
    const row = (id, status, reviewCondition) => ({
      id,
      status,
      version: 1,
      review_condition: reviewCondition,
      scheduled_at: '2026-11-21T03:00:00Z',
      created_at: '2026-11-19T03:00:00Z',
      service: 'Cuci salon',
      customer_name: 'Budi',
      notes: null,
      details: {},
      contact: { id: 5, name: 'Budi', phone_number: null },
      conversation: { id: 3, display_id: 7, inbox_id: 1 },
    });
    const editable = row(1, null, 'unchecked');
    const cancelled = row(2, 'cancelled', 'not_applicable');

    const buttons = (wrapper, label) =>
      wrapper
        .findAllComponents(Button)
        .filter(button => button.attributes('aria-label') === label);

    beforeEach(() => {
      BookingsAPI.list.mockResolvedValue({
        data: {
          payload: [editable, cancelled],
          meta: { count: 2, current_page: 1 },
        },
      });
    });

    it('edits a booking that can still change, and shows it as saved', async () => {
      const wrapper = mountPage();
      await flushPromises();

      const edits = buttons(wrapper, 'BOOKINGS.FORM.EDIT');
      expect(edits).toHaveLength(1);
      edits[0].vm.$emit('click');
      expect(openForm).toHaveBeenCalledWith({ current: editable });

      wrapper
        .findComponent(FormStub)
        .vm.$emit('saved', { ...editable, service: 'Poles body' });
      await flushPromises();
      expect(wrapper.text()).toContain('Poles body');
    });

    it('shows the details of every booking, the cancelled one too', async () => {
      const wrapper = mountPage();
      await flushPromises();

      const details = buttons(wrapper, 'BOOKINGS.DETAIL.VIEW');
      expect(details).toHaveLength(2);
      details[1].vm.$emit('click');
      expect(openDetail).toHaveBeenCalledWith(cancelled);
    });

    it('lets staff check a booking only once they opened its conversation from the page, for its version', async () => {
      const wrapper = mountPage();
      await flushPromises();
      const canReview = () =>
        wrapper
          .findAllComponents(BookingStatusActions)
          .map(actions => actions.props('canReview'));
      expect(canReview()).toEqual([false, false]);

      const link = wrapper.findAllComponents({ name: 'RouterLink' })[0];
      expect(link.attributes('target')).toBe('_blank');
      await link.trigger('click');
      expect(canReview()).toEqual([true, false]);

      // The AI changed the booking meanwhile: its new version needs another read.
      wrapper
        .findAllComponents(BookingStatusActions)[0]
        .vm.$emit('updated', { ...editable, version: 2 });
      await flushPromises();
      expect(canReview()).toEqual([false, false]);

      wrapper.findComponent(DetailStub).vm.$emit('conversationOpened', {
        ...editable,
        version: 2,
      });
      await flushPromises();
      expect(canReview()).toEqual([true, false]);
    });

    it('keeps the check open after the user edited a booking whose conversation they read', async () => {
      const wrapper = mountPage();
      await flushPromises();
      await wrapper
        .findAllComponents({ name: 'RouterLink' })[0]
        .trigger('click');

      wrapper.findComponent(FormStub).vm.$emit('saved', {
        ...editable,
        version: 2,
        service: 'Poles body',
      });
      await flushPromises();

      expect(
        wrapper.findAllComponents(BookingStatusActions)[0].props('canReview')
      ).toBe(true);
    });

    it('loads the bookings again when one changed since the page loaded it', async () => {
      const wrapper = mountPage();
      await flushPromises();

      wrapper.findAllComponents(BookingStatusActions)[0].vm.$emit('stale');
      await flushPromises();
      expect(BookingsAPI.list).toHaveBeenCalledTimes(2);

      wrapper.findComponent(FormStub).vm.$emit('stale');
      await flushPromises();
      expect(BookingsAPI.list).toHaveBeenCalledTimes(3);
    });

    it('shows the details of a booking as it was last saved', async () => {
      const wrapper = mountPage();
      await flushPromises();
      const saved = { ...editable, service: 'Poles body' };
      wrapper.findComponent(FormStub).vm.$emit('saved', saved);
      await flushPromises();

      buttons(wrapper, 'BOOKINGS.DETAIL.VIEW')[0].vm.$emit('click');
      expect(openDetail).toHaveBeenCalledWith(saved);
    });
  });
});
