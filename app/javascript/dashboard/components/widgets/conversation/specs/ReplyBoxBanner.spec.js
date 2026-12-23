import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import ReplyBoxBanner from '../ReplyBoxBanner.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
}));

vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key }),
}));

const ana = { id: 1, name: 'Ana' };
const me = { id: 2, name: 'Budi', avatar_url: 'budi.png' };

const assignAgent = vi.fn();

const mountBanner = () => {
  const store = createStore({
    state: {
      chat: {
        id: 9,
        status: 'open',
        meta: { assignee: ana, assignee_type: 'User' },
      },
    },
    getters: {
      getSelectedChat: state => state.chat,
      getCurrentUser: () => me,
    },
    mutations: {
      setAssignee(state, { assignee, assigneeType }) {
        state.chat.meta.assignee = assignee;
        state.chat.meta.assignee_type = assigneeType;
      },
    },
    actions: {
      setCurrentChatAssignee: ({ commit }, payload) =>
        commit('setAssignee', payload),
      assignAgent,
    },
  });

  const wrapper = mount(ReplyBoxBanner, {
    props: { message: 'Hello' },
    global: {
      plugins: [store],
      mocks: { $t: key => key },
      stubs: { Banner: { name: 'Banner', template: '<div />' } },
    },
  });
  return { store, banner: wrapper.findComponent({ name: 'Banner' }) };
};

describe('ReplyBoxBanner', () => {
  beforeEach(() => {
    useAlert.mockClear();
  });

  it('assigns the conversation to the current user', async () => {
    assignAgent.mockResolvedValue();
    const { store, banner } = mountBanner();

    banner.vm.$emit('primaryAction');
    await flushPromises();

    expect(assignAgent).toHaveBeenCalledWith(expect.anything(), {
      conversationId: 9,
      agentId: 2,
    });
    expect(store.state.chat.meta.assignee).toEqual({
      id: 2,
      name: 'Budi',
      thumbnail: 'budi.png',
    });
    expect(useAlert).toHaveBeenCalledWith('CONVERSATION.CHANGE_AGENT');
  });

  it('restores the previous assignee and reports the failure', async () => {
    assignAgent.mockRejectedValue(new Error('Forbidden'));
    const { store, banner } = mountBanner();

    banner.vm.$emit('primaryAction');
    await flushPromises();

    expect(store.state.chat.meta.assignee).toEqual(ana);
    expect(store.state.chat.meta.assignee_type).toBe('User');
    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith('CONVERSATION.CHANGE_AGENT_FAILED');
  });
});
