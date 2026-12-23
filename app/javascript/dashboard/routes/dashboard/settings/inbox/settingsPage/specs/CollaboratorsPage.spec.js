import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import CollaboratorsPage from '../CollaboratorsPage.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
}));

vi.mock('dashboard/composables/useConfig', () => ({
  useConfig: () => ({ isEnterprise: false }),
}));

vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key }),
}));

vi.mock('vue-router', () => ({
  useRoute: () => ({ params: { accountId: '1' } }),
  useRouter: () => ({ push: vi.fn() }),
}));

const LOAD_ERROR = 'INBOX_MGMT.SETTINGS_POPUP.INBOX_AGENTS_LOAD_ERROR';
const SAVE_SUCCESS = 'AGENT_MGMT.EDIT.API.SUCCESS_MESSAGE';

const agents = [
  { id: 1, name: 'Ana' },
  { id: 2, name: 'Budi' },
  { id: 3, name: 'Citra' },
];

const membersResponse = ids => ({
  data: { payload: ids.map(id => ({ id })) },
});

const getMembers = vi.fn();
const createMembers = vi.fn();

const mountPage = inbox =>
  mount(CollaboratorsPage, {
    props: { inbox },
    global: {
      plugins: [
        createStore({
          getters: {
            'agents/getAgents': () => agents,
            'accounts/isFeatureEnabledonAccount': () => () => false,
          },
          actions: {
            'inboxMembers/get': getMembers,
            'inboxMembers/create': createMembers,
            'inboxes/updateInbox': vi.fn(),
          },
        }),
      ],
      mocks: { $t: key => key },
      stubs: {
        SettingsFieldSection: {
          template: '<section><slot /><slot name="extra" /></section>',
        },
        SettingsAccordion: true,
        TagInput: {
          name: 'TagInput',
          props: ['modelValue'],
          emits: ['add', 'remove'],
          template: '<p class="agent-names">{{ modelValue.join(",") }}</p>',
        },
        'woot-modal': true,
        'woot-input': true,
      },
    },
  });

const agentNames = wrapper => wrapper.find('.agent-names').text();
const updateButton = wrapper => wrapper.find('button');

describe('CollaboratorsPage', () => {
  beforeEach(() => {
    getMembers.mockReset();
    createMembers.mockReset();
    useAlert.mockClear();
  });

  it('shows an error and blocks saving when the member list fails to load', async () => {
    getMembers.mockRejectedValue(new Error('network'));

    const wrapper = mountPage({ id: 7 });
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith(LOAD_ERROR);
    expect(updateButton(wrapper).attributes('disabled')).toBeDefined();

    await updateButton(wrapper).trigger('click');
    await flushPromises();

    expect(createMembers).not.toHaveBeenCalled();
  });

  it('clears the list and blocks saving until the new inbox has loaded', async () => {
    const inboxB = Promise.withResolvers();
    getMembers.mockImplementation((_, { inboxId }) =>
      inboxId === 7 ? membersResponse([1, 2]) : inboxB.promise
    );

    const wrapper = mountPage({ id: 7 });
    await flushPromises();
    expect(agentNames(wrapper)).toBe('Ana,Budi');
    expect(updateButton(wrapper).attributes('disabled')).toBeUndefined();

    await wrapper.setProps({ inbox: { id: 8 } });

    expect(agentNames(wrapper)).toBe('');
    expect(updateButton(wrapper).attributes('disabled')).toBeDefined();

    inboxB.resolve(membersResponse([3]));
    await flushPromises();

    expect(agentNames(wrapper)).toBe('Citra');
    expect(updateButton(wrapper).attributes('disabled')).toBeUndefined();
  });

  it('ignores a response or error that arrives after the inbox changed', async () => {
    const inboxA = Promise.withResolvers();
    const inboxB = Promise.withResolvers();
    getMembers.mockImplementation((_, { inboxId }) =>
      inboxId === 7 ? inboxA.promise : inboxB.promise
    );

    const wrapper = mountPage({ id: 7 });
    await wrapper.setProps({ inbox: { id: 8 } });

    inboxA.resolve(membersResponse([1, 2]));
    await flushPromises();

    expect(agentNames(wrapper)).toBe('');
    expect(updateButton(wrapper).attributes('disabled')).toBeDefined();

    inboxB.resolve(membersResponse([3]));
    await flushPromises();

    expect(agentNames(wrapper)).toBe('Citra');

    await updateButton(wrapper).trigger('click');
    await flushPromises();

    expect(createMembers).toHaveBeenCalledTimes(1);
    expect(createMembers).toHaveBeenCalledWith(expect.anything(), {
      inboxId: 8,
      agentList: [3],
    });
  });

  it('ignores a late failure of the previous inbox', async () => {
    const inboxA = Promise.withResolvers();
    getMembers.mockImplementation((_, { inboxId }) =>
      inboxId === 7 ? inboxA.promise : membersResponse([3])
    );

    const wrapper = mountPage({ id: 7 });
    await wrapper.setProps({ inbox: { id: 8 } });
    await flushPromises();

    inboxA.reject(new Error('network'));
    await flushPromises();

    expect(useAlert).not.toHaveBeenCalled();
    expect(agentNames(wrapper)).toBe('Citra');
    expect(updateButton(wrapper).attributes('disabled')).toBeUndefined();
  });

  it('still saves an empty list when the user removes every agent', async () => {
    getMembers.mockResolvedValue(membersResponse([1, 2]));
    createMembers.mockResolvedValue({});

    const wrapper = mountPage({ id: 7 });
    await flushPromises();

    const tagInput = wrapper.findComponent({ name: 'TagInput' });
    tagInput.vm.$emit('remove', 1);
    tagInput.vm.$emit('remove', 0);
    await updateButton(wrapper).trigger('click');
    await flushPromises();

    expect(createMembers).toHaveBeenCalledTimes(1);
    expect(createMembers).toHaveBeenCalledWith(expect.anything(), {
      inboxId: 7,
      agentList: [],
    });
    expect(useAlert).toHaveBeenCalledWith(SAVE_SUCCESS);
  });

  it('saves added agents and reports success', async () => {
    getMembers.mockResolvedValue(membersResponse([1]));
    createMembers.mockResolvedValue({});

    const wrapper = mountPage({ id: 7 });
    await flushPromises();

    wrapper.findComponent({ name: 'TagInput' }).vm.$emit('add', { value: 3 });
    await updateButton(wrapper).trigger('click');
    await flushPromises();

    expect(createMembers).toHaveBeenCalledTimes(1);
    expect(createMembers).toHaveBeenCalledWith(expect.anything(), {
      inboxId: 7,
      agentList: [1, 3],
    });
    expect(useAlert).toHaveBeenCalledWith(SAVE_SUCCESS);
  });
});
