import {
  enableAutoUnmount,
  flushPromises,
  shallowMount,
} from '@vue/test-utils';
import { useAlert } from 'dashboard/composables';
import AiAgentDetailPage from '../AiAgentDetailPage.vue';

const { route, dispatch } = await vi.hoisted(async () => {
  const { reactive } = await import('vue');
  return {
    route: reactive({
      name: 'ai_agents_general',
      params: { accountId: '1', agentId: '5' },
      matched: [],
    }),
    dispatch: vi.fn(() => Promise.resolve({})),
  };
});

vi.mock('vue-router', () => ({
  useRoute: () => route,
  useRouter: () => ({ push: vi.fn() }),
}));
vi.mock('vuex', () => ({ useStore: () => ({ dispatch }) }));
vi.mock('dashboard/composables/store', async () => {
  const { ref } = await import('vue');
  return {
    useMapGetter: () => ref(id => ({ id, name: `Agent ${id}` })),
  };
});
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

const shows = () =>
  dispatch.mock.calls.filter(([action]) => action === 'aiAgents/show');

describe('AiAgentDetailPage', () => {
  // A page left mounted would load agents for the route changes of the next example.
  enableAutoUnmount(afterEach);

  beforeEach(() => {
    dispatch.mockClear();
    useAlert.mockClear();
    route.name = 'ai_agents_general';
    route.params = { accountId: '1', agentId: '5' };
  });

  it('loads the agent once when it opens (AC8)', async () => {
    shallowMount(AiAgentDetailPage);
    await flushPromises();

    expect(shows()).toEqual([['aiAgents/show', 5]]);
  });

  it('loads the agent again for its training time when the user returns to General', async () => {
    shallowMount(AiAgentDetailPage);
    await flushPromises();

    route.name = 'ai_agents_knowledge_products';
    await flushPromises();
    expect(shows()).toHaveLength(1);

    route.name = 'ai_agents_general';
    await flushPromises();
    expect(shows()).toEqual([
      ['aiAgents/show', 5],
      ['aiAgents/show', 5],
    ]);
  });

  it('keeps the agent shown when its refresh on the return to General fails', async () => {
    const wrapper = shallowMount(AiAgentDetailPage);
    await flushPromises();
    route.name = 'ai_agents_knowledge_text';
    await flushPromises();

    dispatch.mockRejectedValueOnce(new Error('Network Error'));
    route.name = 'ai_agents_general';
    await flushPromises();

    expect(shows()).toHaveLength(2);
    expect(wrapper.text()).not.toContain('AI_AGENTS.DETAIL.NOT_FOUND');
    expect(useAlert).toHaveBeenCalledWith('AI_AGENTS.DETAIL.REFRESH_FAILED');
  });

  it('says the agent does not exist when the server answers 404', async () => {
    dispatch.mockRejectedValueOnce({ response: { status: 404 } });
    const wrapper = shallowMount(AiAgentDetailPage);
    await flushPromises();

    expect(wrapper.text()).toContain('AI_AGENTS.DETAIL.NOT_FOUND');
    expect(wrapper.text()).not.toContain('AI_AGENTS.DETAIL.LOAD_FAILED');
  });

  it('offers a retry instead of "not found" when the load fails for another reason', async () => {
    dispatch.mockRejectedValueOnce({ response: { status: 500 } });
    const wrapper = shallowMount(AiAgentDetailPage, {
      global: {
        stubs: {
          Button: {
            props: ['label'],
            emits: ['click'],
            template: '<button @click="$emit(\'click\')">{{ label }}</button>',
          },
        },
      },
    });
    await flushPromises();

    expect(wrapper.text()).toContain('AI_AGENTS.DETAIL.LOAD_FAILED');
    expect(wrapper.text()).not.toContain('AI_AGENTS.DETAIL.NOT_FOUND');

    const retry = wrapper
      .findAll('button')
      .find(button => button.text() === 'AI_AGENTS.DETAIL.RETRY');
    await retry.trigger('click');
    await flushPromises();

    expect(shows()).toHaveLength(2);
    expect(wrapper.text()).not.toContain('AI_AGENTS.DETAIL.LOAD_FAILED');
  });

  it('loads another agent once when the user switches to it', async () => {
    shallowMount(AiAgentDetailPage);
    await flushPromises();

    route.params = { accountId: '1', agentId: '3' };
    await flushPromises();

    expect(shows()).toEqual([
      ['aiAgents/show', 5],
      ['aiAgents/show', 3],
    ]);
  });
});
