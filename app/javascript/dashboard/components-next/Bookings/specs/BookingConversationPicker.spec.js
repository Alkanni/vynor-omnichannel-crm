import { flushPromises, shallowMount } from '@vue/test-utils';
import { computed } from 'vue';
import { useAlert } from 'dashboard/composables';
import ContactAPI from 'dashboard/api/contacts';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import RadioCard from 'dashboard/components-next/radioCard/RadioCard.vue';
import BookingConversationPicker from '../BookingConversationPicker.vue';

vi.mock('dashboard/api/contacts', () => ({
  default: { search: vi.fn(), getConversations: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () =>
    computed(() => id => ({ 1: { name: 'Telegram' }, 2: { name: 'WA' } })[id]),
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, params) => (params ? `${key} ${JSON.stringify(params)}` : key),
  }),
}));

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

const ANA = { id: 5, name: 'Ana', phone_number: '+6281200000001' };
// A Telegram contact has neither an email nor a phone number.
const BUDI = { id: 6, name: 'Budi', phone_number: null, email: null };
const CONVERSATIONS = [
  { id: 31, inbox_id: 2, status: 'open' },
  { id: 12, inbox_id: 1, status: 'resolved' },
];

const deferred = () => {
  let resolve;
  const promise = new Promise(done => {
    resolve = done;
  });
  return { promise, resolve };
};

const mountPicker = async () => {
  const wrapper = shallowMount(BookingConversationPicker, {
    global: { stubs: { Dialog: DialogStub } },
  });
  wrapper.vm.open();
  await flushPromises();
  return wrapper;
};

const type = async (wrapper, text) => {
  wrapper.findComponent(Input).vm.$emit('update:modelValue', text);
  await flushPromises();
  vi.advanceTimersByTime(400);
  await flushPromises();
};

const contactButtons = wrapper => wrapper.findAll('li button');
const foundContacts = wrapper =>
  contactButtons(wrapper).map(button =>
    button.findAll('span').map(span => span.text())
  );

const chooseContact = async (wrapper, name) => {
  await contactButtons(wrapper)
    .find(button => button.text().includes(name))
    .trigger('click');
  await flushPromises();
};

const dialog = wrapper => wrapper.findComponent(DialogStub);

describe('BookingConversationPicker', () => {
  beforeEach(() => {
    // Only the search debounce is faked: flushPromises needs the real setImmediate.
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] });
    ContactAPI.search.mockResolvedValue({ data: { payload: [ANA, BUDI] } });
    ContactAPI.getConversations.mockResolvedValue({
      data: { payload: CONVERSATIONS },
    });
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('searches contacts by the typed text once typing stops, keeping contacts without an email or phone number', async () => {
    const wrapper = await mountPicker();
    await type(wrapper, ' An ');

    expect(ContactAPI.search).toHaveBeenCalledTimes(1);
    expect(ContactAPI.search).toHaveBeenCalledWith('An', 1, 'name', '', {
      signal: expect.any(AbortSignal),
    });
    expect(foundContacts(wrapper)).toEqual([
      ['Ana', '+6281200000001'],
      ['Budi'],
    ]);
  });

  it('waits for two characters before searching', async () => {
    const wrapper = await mountPicker();
    await type(wrapper, 'A');

    expect(ContactAPI.search).not.toHaveBeenCalled();
    expect(wrapper.text()).not.toContain('BOOKINGS.PICKER.NO_CONTACTS');
  });

  it('says when no contact matches', async () => {
    ContactAPI.search.mockResolvedValue({ data: { payload: [] } });
    const wrapper = await mountPicker();
    await type(wrapper, 'Zed');

    expect(wrapper.text()).toContain('BOOKINGS.PICKER.NO_CONTACTS');
  });

  it('cancels a search still running when the text changes, and shows only the latest results', async () => {
    // As axios does, the first request fails once its signal aborts.
    ContactAPI.search
      .mockImplementationOnce(
        (...[, , , , { signal }]) =>
          new Promise((_, reject) => {
            signal.addEventListener('abort', () =>
              reject(
                Object.assign(new Error('canceled'), { name: 'CanceledError' })
              )
            );
          })
      )
      .mockResolvedValueOnce({ data: { payload: [BUDI] } });
    const wrapper = await mountPicker();

    await type(wrapper, 'An');
    await type(wrapper, 'Bu');

    const [firstSearch] = ContactAPI.search.mock.calls;
    expect(firstSearch[4].signal.aborted).toBe(true);
    expect(foundContacts(wrapper)).toEqual([['Budi']]);
    expect(useAlert).not.toHaveBeenCalled();
  });

  it('alerts when the search fails', async () => {
    ContactAPI.search.mockRejectedValue(new Error('boom'));
    const wrapper = await mountPicker();
    await type(wrapper, 'An');

    expect(useAlert).toHaveBeenCalledWith('BOOKINGS.PICKER.SEARCH_ERROR');
  });

  it('lists the conversations of the chosen contact with the newest chosen, and continues with it', async () => {
    const wrapper = await mountPicker();
    await type(wrapper, 'An');
    expect(dialog(wrapper).props('disableConfirmButton')).toBe(true);
    await chooseContact(wrapper, 'Ana');

    expect(ContactAPI.getConversations).toHaveBeenCalledWith(5);
    const cards = wrapper.findAllComponents(RadioCard);
    expect(cards.map(card => card.props('label'))).toEqual([
      'BOOKINGS.PICKER.CONVERSATION {"id":31,"inbox":"WA"}',
      'BOOKINGS.PICKER.CONVERSATION {"id":12,"inbox":"Telegram"}',
    ]);
    expect(cards.map(card => card.props('description'))).toEqual([
      'CHAT_LIST.CHAT_STATUS_FILTER_ITEMS.open.TEXT',
      'CHAT_LIST.CHAT_STATUS_FILTER_ITEMS.resolved.TEXT',
    ]);
    expect(cards.map(card => card.props('isActive'))).toEqual([true, false]);
    expect(dialog(wrapper).props('disableConfirmButton')).toBe(false);

    dialog(wrapper).vm.$emit('confirm');
    expect(wrapper.emitted('selected')).toEqual([
      [{ conversationId: 31, customerName: 'Ana' }],
    ]);
    expect(closeDialog).toHaveBeenCalled();
  });

  it('continues with another conversation the user chose', async () => {
    const wrapper = await mountPicker();
    await type(wrapper, 'An');
    await chooseContact(wrapper, 'Ana');

    wrapper.findAllComponents(RadioCard)[1].vm.$emit('select');
    await flushPromises();
    dialog(wrapper).vm.$emit('confirm');

    expect(wrapper.emitted('selected')).toEqual([
      [{ conversationId: 12, customerName: 'Ana' }],
    ]);
  });

  it('says a contact without a conversation the user can open has none, and does not continue', async () => {
    ContactAPI.getConversations.mockResolvedValue({ data: { payload: [] } });
    const wrapper = await mountPicker();
    await type(wrapper, 'Bu');
    await chooseContact(wrapper, 'Budi');

    expect(wrapper.text()).toContain('BOOKINGS.PICKER.NO_CONVERSATIONS');
    expect(dialog(wrapper).props('disableConfirmButton')).toBe(true);
    dialog(wrapper).vm.$emit('confirm');
    expect(wrapper.emitted('selected')).toBeUndefined();
  });

  it('shows only the conversations of the contact chosen last when an earlier list loads later', async () => {
    const anaConversations = deferred();
    ContactAPI.getConversations
      .mockReturnValueOnce(anaConversations.promise)
      .mockResolvedValueOnce({
        data: { payload: [{ id: 44, inbox_id: 1, status: 'pending' }] },
      });
    const wrapper = await mountPicker();
    await type(wrapper, 'An');
    await chooseContact(wrapper, 'Ana');

    await wrapper
      .findAllComponents(Button)
      .find(
        button => button.props('label') === 'BOOKINGS.PICKER.CHANGE_CONTACT'
      )
      .vm.$emit('click');
    await flushPromises();
    await chooseContact(wrapper, 'Budi');
    anaConversations.resolve({ data: { payload: CONVERSATIONS } });
    await flushPromises();

    const cards = wrapper.findAllComponents(RadioCard);
    expect(cards.map(card => card.props('label'))).toEqual([
      'BOOKINGS.PICKER.CONVERSATION {"id":44,"inbox":"Telegram"}',
    ]);
    dialog(wrapper).vm.$emit('confirm');
    expect(wrapper.emitted('selected')).toEqual([
      [{ conversationId: 44, customerName: 'Budi' }],
    ]);
  });

  it('says when the conversations could not be loaded', async () => {
    ContactAPI.getConversations.mockRejectedValue(new Error('boom'));
    const wrapper = await mountPicker();
    await type(wrapper, 'An');
    await chooseContact(wrapper, 'Ana');

    expect(wrapper.text()).toContain('BOOKINGS.PICKER.CONVERSATIONS_ERROR');
    expect(dialog(wrapper).props('disableConfirmButton')).toBe(true);
  });

  it('starts empty each time it opens', async () => {
    const wrapper = await mountPicker();
    await type(wrapper, 'An');
    await chooseContact(wrapper, 'Ana');

    wrapper.vm.open();
    await flushPromises();

    expect(wrapper.findComponent(Input).props('modelValue')).toBe('');
    expect(contactButtons(wrapper)).toHaveLength(0);
    expect(wrapper.findAllComponents(RadioCard)).toHaveLength(0);
    expect(dialog(wrapper).props('disableConfirmButton')).toBe(true);
  });
});
