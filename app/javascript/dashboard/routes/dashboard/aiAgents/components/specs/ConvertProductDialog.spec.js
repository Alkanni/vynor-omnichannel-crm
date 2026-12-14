import { flushPromises, mount } from '@vue/test-utils';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAlert } from 'dashboard/composables';
import ConvertProductDialog from '../ConvertProductDialog.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { convertProduct: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values = {}) => [key, ...Object.values(values)].join(' '),
  }),
}));

const product = {
  id: 3,
  name: 'Helix',
  sku: 'OLI-001',
  product_type: 'simple',
};
const close = vi.fn();

const openDialog = async () => {
  const wrapper = mount(ConvertProductDialog, {
    props: { agentId: 7 },
    global: {
      stubs: {
        Dialog: {
          name: 'Dialog',
          props: ['title', 'disableConfirmButton', 'isLoading'],
          emits: ['confirm'],
          template: '<div><slot /></div>',
          methods: { open: vi.fn(), close },
        },
        Input: {
          name: 'Input',
          props: ['modelValue', 'label'],
          emits: ['update:modelValue'],
          template: '<input />',
        },
      },
    },
  });
  wrapper.vm.open(product);
  await flushPromises();
  return wrapper;
};
const dialogOf = wrapper => wrapper.findComponent({ name: 'Dialog' });
const fill = async (wrapper, variantName, sku) => {
  const [name, code] = wrapper.findAllComponents({ name: 'Input' });
  await name.vm.$emit('update:modelValue', variantName);
  await code.vm.$emit('update:modelValue', sku);
};

describe('ConvertProductDialog', () => {
  beforeEach(() => vi.clearAllMocks());

  it('asks for the first variant and summarizes what the product keeps and what moves to the variant before converting (AC1)', async () => {
    const converted = { ...product, product_type: 'variable', variants: [] };
    AiAgentKnowledgeAPI.convertProduct.mockResolvedValue({ data: converted });
    const wrapper = await openDialog();

    expect(dialogOf(wrapper).props('title')).toBe(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.TITLE Helix'
    );
    expect(
      wrapper.findAll('[data-testid="convert-impact"] li').map(li => li.text())
    ).toEqual([
      'AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.KEEPS Helix OLI-001',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.MOVES',
      'AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.ONE_WAY',
    ]);
    expect(dialogOf(wrapper).props('disableConfirmButton')).toBe(true);

    await fill(wrapper, ' 1L ', ' OLI-001-1L ');
    expect(dialogOf(wrapper).props('disableConfirmButton')).toBe(false);
    await dialogOf(wrapper).vm.$emit('confirm');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.convertProduct).toHaveBeenCalledWith(7, 3, {
      variantName: '1L',
      sku: 'OLI-001-1L',
    });
    expect(useAlert).toHaveBeenCalledWith(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.SUCCESS'
    );
    expect(close).toHaveBeenCalled();
    expect(wrapper.emitted('converted')).toEqual([[converted]]);
  });

  it('shows the reason the server refuses a convert and keeps the dialog open (AC2)', async () => {
    AiAgentKnowledgeAPI.convertProduct.mockRejectedValue({
      response: { data: { message: 'Sku has already been taken' } },
    });
    const wrapper = await openDialog();

    await fill(wrapper, '1L', 'TAKEN');
    await dialogOf(wrapper).vm.$emit('confirm');
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith('Sku has already been taken');
    expect(close).not.toHaveBeenCalled();
    expect(wrapper.emitted('converted')).toBeUndefined();
  });
});
