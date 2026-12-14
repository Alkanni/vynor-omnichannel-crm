import { flushPromises, mount } from '@vue/test-utils';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAlert } from 'dashboard/composables';
import MoveVariantDialog from '../MoveVariantDialog.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { getProducts: vi.fn(), moveProductVariant: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values = {}) => [key, ...Object.values(values)].join(' '),
  }),
}));

const variant = { id: 6, sku: 'HX-1L', variant_name: '1L', parent_id: 5 };
const parent = {
  id: 5,
  sku: 'HX',
  name: 'Helix Ultra',
  product_type: 'variable',
  description: 'Oli mesin',
  brand: { id: 1, name: 'Shell' },
  category: null,
  variants: [variant],
};
const rimula = {
  id: 8,
  sku: 'RM',
  name: 'Rimula',
  product_type: 'variable',
  description: null,
  brand: { id: 1, name: 'Shell' },
  category: { id: 2, name: 'Diesel' },
  variants: [],
};
const simple = { id: 9, sku: 'ST', name: 'Stabill', product_type: 'simple' };
const close = vi.fn();

const openDialog = async () => {
  const wrapper = mount(MoveVariantDialog, {
    props: { agentId: 7 },
    global: {
      stubs: {
        Spinner: true,
        Dialog: {
          name: 'Dialog',
          props: ['title', 'description', 'disableConfirmButton'],
          emits: ['confirm', 'close'],
          template: '<div><slot /></div>',
          methods: { open: vi.fn(), close },
        },
        ComboBox: {
          name: 'ComboBox',
          props: ['modelValue', 'options'],
          emits: ['update:modelValue'],
          template: '<div />',
        },
      },
    },
  });
  wrapper.vm.open(variant, parent);
  await flushPromises();
  return wrapper;
};
const dialogOf = wrapper => wrapper.findComponent({ name: 'Dialog' });

describe('MoveVariantDialog', () => {
  beforeEach(() => vi.clearAllMocks());

  it('offers the other active variable products and shows what the variant takes from the chosen one before moving it (AC3)', async () => {
    AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
      data: { payload: [simple, rimula, parent] },
    });
    AiAgentKnowledgeAPI.moveProductVariant.mockResolvedValue({
      data: { ...variant, parent_id: 8 },
    });
    const wrapper = await openDialog();

    expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledWith(7, {
      status: 'active',
      signal: expect.any(AbortSignal),
    });
    expect(dialogOf(wrapper).props()).toMatchObject({
      title: 'AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TITLE 1L',
      description: 'AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.DESCRIPTION Helix Ultra',
      disableConfirmButton: true,
    });
    const comboBox = wrapper.findComponent({ name: 'ComboBox' });
    expect(comboBox.props('options')).toEqual([
      {
        value: 8,
        label: 'AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TARGET_OPTION Rimula RM',
      },
    ]);
    expect(wrapper.find('[data-testid="move-impact"]').exists()).toBe(false);

    await comboBox.vm.$emit('update:modelValue', 8);
    const impact = wrapper.find('[data-testid="move-impact"]');
    expect(impact.findAll('li').map(li => li.text())).toEqual([
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.NAME Helix Ultra Rimula',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.DESCRIPTION Oli mesin -',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND Shell Shell',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CATEGORY - Diesel',
    ]);
    expect(impact.find('p').text()).toBe(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.KEEPS 1L HX-1L'
    );
    expect(dialogOf(wrapper).props('disableConfirmButton')).toBe(false);

    await dialogOf(wrapper).vm.$emit('confirm');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.moveProductVariant).toHaveBeenCalledWith(
      7,
      6,
      8
    );
    expect(useAlert).toHaveBeenCalledWith(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.SUCCESS'
    );
    expect(close).toHaveBeenCalled();
    expect(wrapper.emitted('moved')).toEqual([[{ ...variant, parent_id: 8 }]]);
  });

  it('says when there is no other variable product to move to', async () => {
    AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
      data: { payload: [simple, parent] },
    });
    const wrapper = await openDialog();

    expect(wrapper.find('[data-testid="no-targets"]').text()).toBe(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.NO_TARGETS'
    );
    expect(dialogOf(wrapper).props('disableConfirmButton')).toBe(true);
  });

  it('shows the reason the server refuses a move and keeps the dialog open (AC4)', async () => {
    AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
      data: { payload: [rimula] },
    });
    AiAgentKnowledgeAPI.moveProductVariant.mockRejectedValue({
      response: {
        data: { message: 'This is the last active variant of its product' },
      },
    });
    const wrapper = await openDialog();

    await wrapper
      .findComponent({ name: 'ComboBox' })
      .vm.$emit('update:modelValue', 8);
    await dialogOf(wrapper).vm.$emit('confirm');
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith(
      'This is the last active variant of its product'
    );
    expect(close).not.toHaveBeenCalled();
    expect(wrapper.emitted('moved')).toBeUndefined();
  });
});
