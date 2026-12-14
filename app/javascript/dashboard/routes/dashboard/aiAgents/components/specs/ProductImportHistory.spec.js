import { flushPromises, mount } from '@vue/test-utils';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import ProductImportHistory from '../ProductImportHistory.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { getProductImports: vi.fn(), getProductImport: vi.fn() },
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values = {}) => [key, ...Object.values(values)].join(' '),
    locale: { value: 'en' },
  }),
}));

const productImport = {
  id: 9,
  filename: 'products.csv',
  status: 'completed',
  user: { id: 1, name: 'Admin A' },
  confirmed_at: 1765328400,
  created_at: 1765328000,
  summary: { rows: 2, groups: 2, result: { created: 1, conflict: 1 } },
};

const mountHistory = async () => {
  const wrapper = mount(ProductImportHistory, {
    props: { agentId: 7, currency: 'IDR' },
    global: {
      stubs: {
        Dialog: {
          name: 'Dialog',
          template: '<div><slot /></div>',
          methods: { open: vi.fn(), close: vi.fn() },
        },
      },
    },
  });
  wrapper.vm.open();
  await flushPromises();
  return wrapper;
};

describe('ProductImportHistory', () => {
  beforeEach(() => vi.clearAllMocks());

  it('lists the confirmed imports and opens the result of each row (AC10)', async () => {
    AiAgentKnowledgeAPI.getProductImports.mockResolvedValue({
      data: { payload: [productImport], meta: { count: 1, current_page: 1 } },
    });
    AiAgentKnowledgeAPI.getProductImport.mockResolvedValue({
      data: {
        ...productImport,
        rows: [
          {
            row: 2,
            status: 'create',
            result: 'created',
            group: 0,
            values: { sku: 'FLT-1', name: 'Filter' },
            errors: [],
            changes: [],
          },
          {
            row: 3,
            status: 'update',
            result: 'conflict',
            group: 1,
            values: { sku: 'FLT-2', name: 'Kampas' },
            errors: [],
            changes: [{ field: 'stock', from: 1, to: 2 }],
          },
        ],
        groups: [
          { status: 'valid', result: { status: 'saved' } },
          {
            status: 'valid',
            result: { status: 'conflict', message: 'Changed meanwhile' },
          },
        ],
      },
    });
    const wrapper = await mountHistory();

    expect(AiAgentKnowledgeAPI.getProductImports).toHaveBeenCalledWith(
      7,
      expect.objectContaining({ page: 1 })
    );
    const entry = wrapper.find('[data-testid="import-entry"]');
    expect(entry.text()).toContain('products.csv');
    expect(entry.text()).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.BY Admin A'
    );
    expect(entry.text()).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.STATUSES.COMPLETED'
    );
    expect(entry.text()).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.COUNT AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.CONFLICT 1'
    );

    await entry.trigger('click');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getProductImport).toHaveBeenCalledWith(
      7,
      9,
      expect.any(Object)
    );
    const detailRows = wrapper.findAll('[data-testid="import-row"]');
    expect(detailRows).toHaveLength(2);
    expect(detailRows[1].text()).toContain('Changed meanwhile');
    expect(detailRows[1].text()).not.toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FIELD_CHANGE'
    );
  });

  it('tells when there are no imports yet', async () => {
    AiAgentKnowledgeAPI.getProductImports.mockResolvedValue({
      data: { payload: [], meta: { count: 0, current_page: 1 } },
    });
    const wrapper = await mountHistory();

    expect(wrapper.text()).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.EMPTY'
    );
  });
});
