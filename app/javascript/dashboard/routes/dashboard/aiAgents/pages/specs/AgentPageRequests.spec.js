import {
  enableAutoUnmount,
  flushPromises,
  shallowMount,
} from '@vue/test-utils';
import AiAgentGoogleSheetsAPI from 'dashboard/api/aiAgentGoogleSheets';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAlert } from 'dashboard/composables';
import AiAgentIntegrationsPage from '../AiAgentIntegrationsPage.vue';
import KnowledgeSourcesPage from '../KnowledgeSourcesPage.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { getStats: vi.fn() },
}));
vi.mock('dashboard/api/aiAgentGoogleSheets', () => ({
  default: { get: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, locale: { value: 'en' } }),
}));
vi.mock('vue-router', () => ({
  useRoute: () => ({ name: 'ai_agents_knowledge_text', params: {}, query: {} }),
  useRouter: () => ({ push: vi.fn(), replace: vi.fn() }),
}));

// Like axios, a request whose signal aborts rejects with CanceledError; held.resolve answers it later.
const holdNextRequest = (api, signalArgIndex) => {
  const held = {};
  api.mockImplementationOnce(
    (...args) =>
      new Promise((resolve, reject) => {
        held.signal = args[signalArgIndex].signal;
        held.resolve = resolve;
        held.signal.addEventListener('abort', () =>
          reject(
            Object.assign(new Error('canceled'), { name: 'CanceledError' })
          )
        );
      })
  );
  return held;
};

const mountPage = Page =>
  shallowMount(Page, {
    props: { agent: { id: 5 } },
    global: {
      directives: { tooltip: {} },
      stubs: { RouterView: true },
      // The settings fields hold the inputs.
      renderStubDefaultSlot: true,
    },
  });

enableAutoUnmount(afterEach);

beforeEach(() => {
  vi.clearAllMocks();
});

describe('KnowledgeSourcesPage', () => {
  it('shows the knowledge stats of the agent open now when those of the agent left load later', async () => {
    const agentFiveStats = holdNextRequest(AiAgentKnowledgeAPI.getStats, 1);
    AiAgentKnowledgeAPI.getStats.mockResolvedValue({ data: { products: 0 } });
    const wrapper = mountPage(KnowledgeSourcesPage);
    await flushPromises();

    await wrapper.setProps({ agent: { id: 3 } });
    await flushPromises();
    agentFiveStats.resolve({ data: { products: 25 } });
    await flushPromises();

    expect(agentFiveStats.signal.aborted).toBe(true);
    expect(AiAgentKnowledgeAPI.getStats).toHaveBeenLastCalledWith(3, {
      signal: expect.any(AbortSignal),
    });
    expect(
      wrapper.findComponent({ name: 'KnowledgeStatsPanel' }).props('stats')
    ).toEqual({ products: 0 });
  });
});

describe('AiAgentIntegrationsPage', () => {
  const sheetsOf = spreadsheetUrl => ({
    data: {
      available: true,
      connected: true,
      spreadsheet_url: spreadsheetUrl,
      sheet_name: 'Bookings',
      when_to_write: '',
      columns: [],
    },
  });

  it('shows the Google Sheets settings of the agent open now when those of the agent left load later', async () => {
    const agentFiveSheets = holdNextRequest(AiAgentGoogleSheetsAPI.get, 1);
    AiAgentGoogleSheetsAPI.get.mockResolvedValue(
      sheetsOf('https://sheets.example/agent-three')
    );
    const wrapper = mountPage(AiAgentIntegrationsPage);
    await flushPromises();

    await wrapper.setProps({ agent: { id: 3 } });
    await flushPromises();
    agentFiveSheets.resolve(sheetsOf('https://sheets.example/agent-five'));
    await flushPromises();

    expect(agentFiveSheets.signal.aborted).toBe(true);
    expect(AiAgentGoogleSheetsAPI.get).toHaveBeenLastCalledWith(3, {
      signal: expect.any(AbortSignal),
    });
    expect(wrapper.html()).toContain('agent-three');
    expect(wrapper.html()).not.toContain('agent-five');
    expect(useAlert).not.toHaveBeenCalled();
  });
});
