import { shallowMount } from '@vue/test-utils';
import { createStore } from 'vuex';
import ConversationBox from 'dashboard/components/widgets/conversation/ConversationBox.vue';
import ConversationView from '../ConversationView.vue';

vi.mock('dashboard/composables/useUISettings', async () => {
  const { ref } = await import('vue');
  return {
    useUISettings: () => ({
      uiSettings: ref({}),
      updateUISettings: vi.fn(),
      isOnExpandedLayout: ref(false),
    }),
  };
});
vi.mock('dashboard/composables/useAccount', async () => {
  const { ref } = await import('vue');
  return { useAccount: () => ({ accountId: ref(1) }) };
});

const dispatch = vi.fn(() => Promise.resolve());
const store = createStore({
  state: { route: {} },
  getters: {
    getAllConversations: () => [],
    getSelectedChat: () => ({}),
    'dashboardApps/getRecords': () => [],
  },
});
store.dispatch = dispatch;

const mountTwice = Component => {
  const options = {
    global: { plugins: [store], mocks: { $t: key => key } },
  };
  shallowMount(Component, options).unmount();
  shallowMount(Component, options).unmount();
};

const dispatchedTimes = action =>
  dispatch.mock.calls.filter(([name]) => name === action).length;

describe('the conversation screen on each return to it', () => {
  beforeEach(() => dispatch.mockClear());

  it('loads the agents and the portals once per page load (AC1)', () => {
    mountTwice(ConversationView);

    expect(dispatchedTimes('agents/get')).toBe(1);
    expect(dispatchedTimes('portals/index')).toBe(1);
  });

  it('loads the dashboard apps once per page load (AC1)', () => {
    mountTwice(ConversationBox);

    expect(dispatchedTimes('dashboardApps/get')).toBe(1);
  });
});
