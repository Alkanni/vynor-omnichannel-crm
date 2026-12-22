import {
  enableAutoUnmount,
  flushPromises,
  shallowMount,
} from '@vue/test-utils';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAlert } from 'dashboard/composables';
import KnowledgeFilePage from '../KnowledgeFilePage.vue';
import KnowledgeTextPage from '../KnowledgeTextPage.vue';
import KnowledgeWebsitePage from '../KnowledgeWebsitePage.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { getSources: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: { value: 'en' } }),
}));

// A source of the agent left, which none of the pages may show once another agent is open.
const STALE_SOURCE = {
  id: 1,
  title: 'Agent five source',
  content: 'Agent five content',
  external_url: 'https://five.example',
  status: 'completed',
  characters: 18,
};

enableAutoUnmount(afterEach);

describe.each([
  ['KnowledgeTextPage', KnowledgeTextPage, 'text'],
  ['KnowledgeFilePage', KnowledgeFilePage, 'file'],
  ['KnowledgeWebsitePage', KnowledgeWebsitePage, 'website'],
])('%s', (_name, Page, sourceType) => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('never shows the sources of an agent left before they loaded', async () => {
    let held;
    // Like axios, a request whose signal aborts rejects with CanceledError.
    AiAgentKnowledgeAPI.getSources.mockImplementationOnce(
      (_agentId, _sourceType, { signal }) =>
        new Promise((resolve, reject) => {
          held = { signal, resolve };
          signal.addEventListener('abort', () =>
            reject(
              Object.assign(new Error('canceled'), { name: 'CanceledError' })
            )
          );
        })
    );
    AiAgentKnowledgeAPI.getSources.mockResolvedValue({ data: { payload: [] } });
    const wrapper = shallowMount(Page, {
      props: { agent: { id: 5 } },
      global: { directives: { tooltip: {} } },
    });
    await flushPromises();

    await wrapper.setProps({ agent: { id: 3 } });
    await flushPromises();
    held.resolve({ data: { payload: [STALE_SOURCE] } });
    await flushPromises();

    expect(held.signal.aborted).toBe(true);
    expect(AiAgentKnowledgeAPI.getSources).toHaveBeenLastCalledWith(
      3,
      sourceType,
      { signal: expect.any(AbortSignal) }
    );
    expect(wrapper.html()).not.toContain('Agent five');
    expect(useAlert).not.toHaveBeenCalled();
  });
});
