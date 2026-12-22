import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAlert } from 'dashboard/composables';
import KnowledgePromotionsPage from '../KnowledgePromotionsPage.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { getPromotions: vi.fn(), bulkDeletePromotions: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
const { route, router } = await vi.hoisted(async () => {
  const { reactive } = await import('vue');
  const currentRoute = reactive({
    name: 'ai_agents_knowledge_promotions',
    query: {},
  });
  return {
    route: currentRoute,
    router: {
      replace: vi.fn(({ query }) => {
        currentRoute.query = query;
      }),
    },
  };
});
vi.mock('vue-router', () => ({
  useRoute: () => route,
  useRouter: () => router,
}));

const i18n = createI18n({
  legacy: false,
  locale: 'en',
  messages: {
    en: {
      AI_AGENTS: {
        KNOWLEDGE: {
          PROMOTION: {
            FILTERS: { ALL: 'All' },
            STATUS: {
              ACTIVE: 'Active',
              SCHEDULED: 'Scheduled',
              ARCHIVED: 'Archived',
            },
            PERIOD: {
              RANGE: '{from} to {to}',
              FROM: 'From {from}, no end date',
              UNTIL: 'Until {to}',
              ALWAYS: 'No end date',
            },
            APPLIES_TO: 'Applies to: {products}',
          },
        },
      },
    },
  },
});

const PROMOTIONS = [
  {
    id: 3,
    title: 'Diskon November',
    description: 'Stabill Rp80.000',
    starts_on: '2026-11-01',
    ends_on: '2026-11-30',
    status: 'active',
    products: [
      { id: 1, name: 'Stabill' },
      { id: 2, name: 'Oli Mesin' },
    ],
  },
  {
    id: 2,
    title: 'Akhir tahun',
    description: 'Diskon 10%',
    starts_on: '2026-12-20',
    ends_on: null,
    status: 'scheduled',
    products: [],
  },
  {
    id: 1,
    title: 'Gratis cuci',
    description: 'Untuk servis besar',
    starts_on: null,
    ends_on: null,
    status: 'active',
    products: [],
  },
];

const mountPage = () =>
  mount(KnowledgePromotionsPage, {
    props: { agent: { id: 7, timezone: 'Asia/Jakarta' } },
    global: {
      plugins: [i18n],
      directives: { tooltip: {} },
      stubs: {
        Button: true,
        Checkbox: true,
        Input: true,
        Icon: true,
        Spinner: true,
        TabBar: true,
        ConfirmDeleteDialog: {
          name: 'ConfirmDeleteDialog',
          template: '<div />',
          methods: { open() {}, close() {} },
        },
        PromotionFormDialog: true,
      },
    },
  });

describe('KnowledgePromotionsPage', () => {
  // A page left mounted would write its filters back into the shared route of the next example.
  enableAutoUnmount(afterEach);

  beforeEach(() => {
    vi.clearAllMocks();
    route.query = {};
    AiAgentKnowledgeAPI.getPromotions.mockResolvedValue({
      data: { payload: PROMOTIONS },
    });
  });

  it('shows each promotion with its status, its period as calendar days, and the products it applies to', async () => {
    const wrapper = mountPage();
    await flushPromises();

    // The text of each span without spans inside it, in order.
    const rows = wrapper.findAll('li').map(row =>
      row
        .findAll('span')
        .filter(span => !span.find('span').exists())
        .map(span => span.text())
    );
    expect(rows).toEqual([
      [
        'Diskon November',
        'Active',
        'Stabill Rp80.000',
        'Applies to: Stabill, Oli Mesin',
        'Nov 1, 2026 to Nov 30, 2026',
      ],
      [
        'Akhir tahun',
        'Scheduled',
        'Diskon 10%',
        'From Dec 20, 2026, no end date',
      ],
      ['Gratis cuci', 'Active', 'Untuk servis besar', 'No end date'],
    ]);
    expect(
      wrapper.findComponent({ name: 'PromotionFormDialog' }).props()
    ).toMatchObject({ agentId: 7, timezone: 'Asia/Jakarta' });
  });

  it('loads the promotions of the status tab', async () => {
    const wrapper = mountPage();
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getPromotions).toHaveBeenLastCalledWith(7, {
      signal: expect.any(AbortSignal),
      query: '',
      status: '',
    });
    expect(
      wrapper
        .findComponent({ name: 'TabBar' })
        .props('tabs')
        .map(tab => tab.label)
    ).toEqual(['All', 'Active', 'Scheduled', 'Archived']);

    wrapper
      .findComponent({ name: 'TabBar' })
      .vm.$emit('tabChanged', { value: 'archived' });
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getPromotions).toHaveBeenLastCalledWith(7, {
      signal: expect.any(AbortSignal),
      query: '',
      status: 'archived',
    });
  });

  it('never shows the promotions of an agent left before they loaded', async () => {
    let held;
    // Like axios, a request whose signal aborts rejects with CanceledError.
    AiAgentKnowledgeAPI.getPromotions.mockImplementationOnce(
      (_agentId, { signal }) =>
        new Promise((resolve, reject) => {
          held = { signal, resolve };
          signal.addEventListener('abort', () =>
            reject(
              Object.assign(new Error('canceled'), { name: 'CanceledError' })
            )
          );
        })
    );
    AiAgentKnowledgeAPI.getPromotions.mockResolvedValue({
      data: { payload: [] },
    });
    const wrapper = mountPage();
    await flushPromises();

    await wrapper.setProps({ agent: { id: 3, timezone: 'Asia/Jakarta' } });
    await flushPromises();
    held.resolve({ data: { payload: PROMOTIONS } });
    await flushPromises();

    expect(held.signal.aborted).toBe(true);
    expect(AiAgentKnowledgeAPI.getPromotions).toHaveBeenLastCalledWith(3, {
      signal: expect.any(AbortSignal),
      query: '',
      status: '',
    });
    expect(wrapper.text()).not.toContain('Diskon November');
    expect(useAlert).not.toHaveBeenCalled();
  });

  it('keeps the status tab and the search in the URL', async () => {
    vi.useFakeTimers();
    const wrapper = mountPage();
    await flushPromises();
    expect(router.replace).not.toHaveBeenCalled();

    wrapper
      .findComponent({ name: 'TabBar' })
      .vm.$emit('tabChanged', { value: 'scheduled' });
    await wrapper
      .findComponent({ name: 'Input' })
      .vm.$emit('update:modelValue', ' cuci ');
    vi.advanceTimersByTime(300);
    await flushPromises();
    vi.useRealTimers();

    expect(route.query).toEqual({ status: 'scheduled', q: 'cuci' });
    expect(AiAgentKnowledgeAPI.getPromotions).toHaveBeenLastCalledWith(7, {
      signal: expect.any(AbortSignal),
      query: 'cuci',
      status: 'scheduled',
    });
  });

  it('starts from the status tab and the search of the URL, and ignores a status it does not know', async () => {
    route.query = { status: 'archived', q: 'cuci' };
    const wrapper = mountPage();
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getPromotions).toHaveBeenCalledTimes(1);
    expect(AiAgentKnowledgeAPI.getPromotions).toHaveBeenLastCalledWith(7, {
      signal: expect.any(AbortSignal),
      query: 'cuci',
      status: 'archived',
    });
    expect(
      wrapper.findComponent({ name: 'TabBar' }).props('initialActiveTab')
    ).toBe(3);
    expect(router.replace).not.toHaveBeenCalled();

    wrapper.unmount();
    route.query = { status: 'expired' };
    mountPage();
    await flushPromises();
    expect(AiAgentKnowledgeAPI.getPromotions).toHaveBeenLastCalledWith(7, {
      signal: expect.any(AbortSignal),
      query: '',
      status: '',
    });
    expect(route.query).toEqual({});
  });

  it('deletes the selected promotions together', async () => {
    AiAgentKnowledgeAPI.bulkDeletePromotions.mockResolvedValue({});
    const wrapper = mountPage();
    await flushPromises();

    const [selectAll] = wrapper.findAllComponents({ name: 'Checkbox' });
    selectAll.vm.$emit('update:modelValue', true);
    await flushPromises();
    wrapper
      .findAllComponents({ name: 'Button' })
      .find(button => button.props('color') === 'ruby')
      .vm.$emit('click');
    wrapper.findComponent({ name: 'ConfirmDeleteDialog' }).vm.$emit('confirm');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.bulkDeletePromotions).toHaveBeenCalledWith(
      7,
      [3, 2, 1]
    );
    expect(wrapper.emitted('knowledgeChanged')).toHaveLength(1);
  });
});
