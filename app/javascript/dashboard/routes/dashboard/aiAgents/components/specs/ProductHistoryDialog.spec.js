import { flushPromises, mount } from '@vue/test-utils';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import ProductHistoryDialog from '../ProductHistoryDialog.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { getProductHistory: vi.fn() },
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values = {}) => [key, ...Object.values(values)].join(' '),
    locale: { value: 'en-US' },
  }),
}));

const admin = { type: 'User', id: 5, name: 'Sari' };
const product = { id: 1, name: 'Helix Ultra', sku: 'HX' };
const variant = { id: 2, sku: 'HX-4L', variant_name: '4L' };
const entries = [
  {
    id: 10,
    action: 'create',
    target: { id: 1, sku: 'HX', variant_name: null },
    actor: admin,
    changes: [
      { field: 'sku', from: null, to: 'HX' },
      { field: 'product_type', from: null, to: 'variable' },
      { field: 'name', from: null, to: 'Helix <b>Ultra</b>' },
      { field: 'brand_id', from: null, to: 'Shell' },
      { field: 'category_id', from: null, to: null },
      { field: 'bonus', from: null, to: '' },
    ],
    comment: null,
    created_at: '2026-12-04T03:00:00Z',
  },
  {
    id: 11,
    action: 'update',
    target: variant,
    actor: admin,
    changes: [
      { field: 'price', from: '550000.0', to: '560000.0' },
      { field: 'price_type', from: null, to: 'starting_from' },
      { field: 'stock', from: 3, to: null },
    ],
    comment: null,
    created_at: '2026-12-04T03:05:00Z',
  },
  {
    id: 12,
    action: 'update',
    target: variant,
    actor: null,
    changes: [{ field: 'archived_at', from: null, to: '2026-12-04T03:10:00Z' }],
    comment: 'archive',
    created_at: '2026-12-04T03:10:00Z',
  },
  {
    id: 13,
    action: 'update',
    target: { id: 1, sku: 'HX', variant_name: null },
    actor: admin,
    changes: [{ field: 'archived_at', from: '2026-12-04T03:20:00Z', to: null }],
    comment: 'restore',
    created_at: '2026-12-04T03:30:00Z',
  },
];

const openHistory = async response => {
  AiAgentKnowledgeAPI.getProductHistory.mockImplementation(response);
  const wrapper = mount(ProductHistoryDialog, {
    props: { agentId: 7, currency: 'IDR' },
    global: {
      stubs: {
        Spinner: true,
        Dialog: {
          name: 'Dialog',
          props: ['title'],
          template: '<div><slot /></div>',
          methods: { open: vi.fn() },
        },
      },
    },
  });
  await wrapper.vm.open(product);
  await flushPromises();
  return wrapper;
};

describe('ProductHistoryDialog', () => {
  it('lists who added, changed, archived, and restored the product and its variants, each change with its values (AC6)', async () => {
    const wrapper = await openHistory(() =>
      Promise.resolve({ data: { payload: entries } })
    );

    expect(AiAgentKnowledgeAPI.getProductHistory).toHaveBeenCalledWith(
      7,
      1,
      expect.objectContaining({ signal: expect.any(AbortSignal) })
    );
    expect(wrapper.findComponent({ name: 'Dialog' }).props('title')).toBe(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.TITLE Helix Ultra'
    );
    const items = wrapper.findAll('[data-testid="history-entry"]');
    expect(items.map(item => item.find('span').text())).toEqual([
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.CREATED Sari AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.THE_PRODUCT',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.UPDATED Sari AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.VARIANT_TARGET 4L HX-4L',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.ARCHIVED AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.UNKNOWN_ACTOR AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.VARIANT_TARGET 4L HX-4L',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.RESTORED Sari AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.THE_PRODUCT',
    ]);
    const lines = items.map(item =>
      item.findAll('li').map(line => line.text().replace(/\s/g, ' '))
    );
    expect(lines[0]).toEqual([
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_VALUE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU HX',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_VALUE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.NAME Helix <b>Ultra</b>',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_VALUE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND Shell',
    ]);
    expect(lines[1]).toEqual([
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE IDR 550,000 IDR 560,000',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPE - AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.STARTING_FROM',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.STOCK 3 -',
    ]);
    expect(lines.slice(2)).toEqual([[], []]);
    expect(wrapper.find('b').exists()).toBe(false);
  });

  it('names a convert and a move with the product type and the variable product before and after, and never on create (#239)', async () => {
    const wrapper = await openHistory(() =>
      Promise.resolve({
        data: {
          payload: [
            {
              id: 20,
              action: 'update',
              target: { id: 1, sku: 'HX', variant_name: null },
              actor: admin,
              changes: [
                { field: 'product_type', from: 'simple', to: 'variable' },
                { field: 'price', from: '150000.0', to: null },
                { field: 'stock', from: 12, to: null },
              ],
              comment: 'convert',
              created_at: '2026-12-08T03:00:00Z',
            },
            {
              id: 21,
              action: 'create',
              target: variant,
              actor: admin,
              changes: [
                { field: 'sku', from: null, to: 'HX-4L' },
                { field: 'product_type', from: null, to: 'variant' },
                { field: 'parent_id', from: null, to: 'Helix Ultra' },
                { field: 'variant_name', from: null, to: '4L' },
              ],
              comment: null,
              created_at: '2026-12-08T03:00:00Z',
            },
            {
              id: 22,
              action: 'update',
              target: variant,
              actor: admin,
              changes: [
                { field: 'parent_id', from: 'Helix Ultra', to: 'Rimula' },
              ],
              comment: 'move',
              created_at: '2026-12-08T03:10:00Z',
            },
          ],
        },
      })
    );

    const items = wrapper.findAll('[data-testid="history-entry"]');
    expect(items.map(item => item.find('span').text())).toEqual([
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.CONVERTED Sari AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.THE_PRODUCT',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.CREATED Sari AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.VARIANT_TARGET 4L HX-4L',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.MOVED Sari AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.VARIANT_TARGET 4L HX-4L',
    ]);
    expect(
      items.map(item =>
        item.findAll('li').map(line => line.text().replace(/\s/g, ' '))
      )
    ).toEqual([
      [
        'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPES.SIMPLE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPES.VARIABLE',
        'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE IDR 150,000 -',
        'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.STOCK 12 -',
      ],
      [
        'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_VALUE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU HX-4L',
        'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_VALUE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME 4L',
      ],
      [
        'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.PARENT Helix Ultra Rimula',
      ],
    ]);
  });

  it('says when the history cannot be loaded', async () => {
    const wrapper = await openHistory(() => Promise.reject(new Error('500')));

    expect(wrapper.text()).toBe(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.LOAD_ERROR'
    );
  });
});
