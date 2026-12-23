import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import ConversationAction from '../ConversationAction.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
  useTrack: vi.fn(),
}));

vi.mock('dashboard/composables/useAgentsList', () => ({
  useAgentsList: () => ({ agentsList: [] }),
}));

const ana = { id: 1, name: 'Ana' };
const budi = { id: 2, name: 'Budi' };
const sales = { id: 11, name: 'Sales' };
const support = { id: 12, name: 'Support' };

const assignAgent = vi.fn();
const assignTeam = vi.fn();
const assignPriority = vi.fn();

const mountAction = () => {
  const store = createStore({
    state: {
      chat: {
        id: 9,
        priority: 'low',
        meta: { assignee: ana, assignee_type: 'User', team: sales },
      },
    },
    getters: {
      getSelectedChat: state => state.chat,
      getCurrentUser: () => budi,
      'teams/getTeams': () => [sales, support],
    },
    mutations: {
      setAssignee(state, { assignee, assigneeType }) {
        state.chat.meta.assignee = assignee;
        state.chat.meta.assignee_type = assigneeType;
      },
      setTeam(state, team) {
        state.chat.meta.team = team;
      },
      setPriority(state, priority) {
        state.chat.priority = priority;
      },
    },
    actions: {
      setCurrentChatAssignee: ({ commit }, payload) =>
        commit('setAssignee', payload),
      setCurrentChatTeam: ({ commit }, { team }) => commit('setTeam', team),
      setCurrentChatPriority: ({ commit }, { priority }) =>
        commit('setPriority', priority),
      assignAgent,
      assignTeam,
      assignPriority,
    },
  });

  const wrapper = mount(ConversationAction, {
    props: { conversationId: 9 },
    global: {
      plugins: [store],
      mocks: { $t: key => key },
      stubs: {
        ContactDetailsItem: true,
        MultiselectDropdown: { name: 'MultiselectDropdown', template: '<i />' },
        ConversationLabels: true,
        NextButton: true,
      },
    },
  });
  const [agentDropdown, teamDropdown, priorityDropdown] =
    wrapper.findAllComponents({ name: 'MultiselectDropdown' });
  return { store, agentDropdown, teamDropdown, priorityDropdown };
};

describe('ConversationAction', () => {
  beforeEach(() => {
    useAlert.mockClear();
  });

  it('restores the previous assignee and reports the failure', async () => {
    assignAgent.mockRejectedValue(new Error('Forbidden'));
    const { store, agentDropdown } = mountAction();

    agentDropdown.vm.$emit('select', budi);
    expect(store.state.chat.meta.assignee).toEqual(budi);
    await flushPromises();

    expect(assignAgent).toHaveBeenCalledTimes(1);
    expect(store.state.chat.meta.assignee).toEqual(ana);
    expect(store.state.chat.meta.assignee_type).toBe('User');
    expect(useAlert).toHaveBeenCalledWith('CONVERSATION.CHANGE_AGENT_FAILED');
    expect(useAlert).not.toHaveBeenCalledWith('CONVERSATION.CHANGE_AGENT');
  });

  it('restores the previous team and reports the failure', async () => {
    assignTeam.mockRejectedValue(new Error('Forbidden'));
    const { store, teamDropdown } = mountAction();

    teamDropdown.vm.$emit('select', support);
    await flushPromises();

    expect(store.state.chat.meta.team).toEqual(sales);
    expect(useAlert).toHaveBeenCalledWith('CONVERSATION.CHANGE_TEAM_FAILED');
    expect(useAlert).not.toHaveBeenCalledWith('CONVERSATION.CHANGE_TEAM');
  });

  it('restores the previous priority and reports the failure', async () => {
    assignPriority.mockRejectedValue(new Error('Forbidden'));
    const { store, priorityDropdown } = mountAction();

    priorityDropdown.vm.$emit('select', { id: 'urgent', name: 'Urgent' });
    await flushPromises();

    expect(store.state.chat.priority).toBe('low');
    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith(
      'CONVERSATION.PRIORITY.CHANGE_PRIORITY.FAILED'
    );
  });

  it('keeps the new priority and reports success when the server accepts it', async () => {
    assignPriority.mockResolvedValue();
    const { store, priorityDropdown } = mountAction();

    priorityDropdown.vm.$emit('select', { id: 'urgent', name: 'Urgent' });
    await flushPromises();

    expect(store.state.chat.priority).toBe('urgent');
    expect(useAlert).toHaveBeenCalledWith(
      'CONVERSATION.PRIORITY.CHANGE_PRIORITY.SUCCESSFUL'
    );
  });
});
