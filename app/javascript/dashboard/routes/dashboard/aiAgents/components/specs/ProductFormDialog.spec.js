import { flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import ProductFormDialog from '../ProductFormDialog.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: {
    getProductOptions: vi.fn(),
    createProductOption: vi.fn(),
    createProduct: vi.fn(),
    updateProduct: vi.fn(),
  },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

// The labels do not matter here, so missing keys stay quiet.
const i18n = createI18n({
  legacy: false,
  locale: 'en',
  messages: { en: {} },
  missingWarn: false,
});

const fieldStub = tag => ({
  props: ['modelValue', 'disabled'],
  emits: ['update:modelValue'],
  template: `<${tag} :value="modelValue" :disabled="disabled" @input="$emit('update:modelValue', $event.target.value)" />`,
});

const mountDialog = () =>
  mount(ProductFormDialog, {
    props: { agentId: 7, currency: 'IDR' },
    global: {
      plugins: [i18n],
      stubs: {
        Dialog: {
          name: 'Dialog',
          props: ['disableConfirmButton'],
          emits: ['confirm'],
          template:
            '<div><slot /><button data-test="confirm" :disabled="disableConfirmButton" @click="$emit(\'confirm\')" /></div>',
          methods: { open() {}, close() {} },
        },
        Input: fieldStub('input'),
        TextArea: fieldStub('textarea'),
        Select: {
          name: 'Select',
          props: ['modelValue', 'options'],
          emits: ['update:modelValue'],
          template: '<div />',
        },
        ProductOptionSelect: {
          name: 'ProductOptionSelect',
          props: ['modelValue', 'options', 'label'],
          emits: ['update:modelValue', 'create', 'manage'],
          template: '<div />',
        },
        ManageProductOptionsDialog: true,
        Button: true,
        Icon: true,
      },
    },
  });

const sentFields = mock => Object.fromEntries(mock.mock.calls[0].at(-1));

describe('ProductFormDialog', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    AiAgentKnowledgeAPI.getProductOptions.mockResolvedValue({
      data: {
        payload: [
          { id: 1, kind: 'brand', name: 'Shell' },
          { id: 2, kind: 'price_unit', name: 'Liter' },
        ],
      },
    });
  });

  it('asks for a SKU, blank to generate one, and sends the catalog fields of a new product without weight', async () => {
    AiAgentKnowledgeAPI.createProduct.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open();
    await flushPromises();

    const [brand, , unit] = wrapper.findAllComponents({
      name: 'ProductOptionSelect',
    });
    expect(brand.props('options')).toEqual([
      { id: 1, kind: 'brand', name: 'Shell' },
    ]);
    expect(unit.props('options')).toEqual([
      { id: 2, kind: 'price_unit', name: 'Liter' },
    ]);

    const confirm = wrapper.find('[data-test="confirm"]');
    await wrapper.find('#ai-agent-product-sku').setValue(' oli-1 ');
    await wrapper.find('#ai-agent-product-name').setValue('Helix');
    expect(confirm.element.disabled).toBe(true);
    await wrapper.find('#ai-agent-product-price').setValue('150000');
    expect(confirm.element.disabled).toBe(false);
    await brand.vm.$emit('update:modelValue', 1);
    await unit.vm.$emit('update:modelValue', 2);
    await wrapper.find('#ai-agent-product-bonus').setValue('Gratis pasang');

    await confirm.trigger('click');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.createProduct).toHaveBeenCalledWith(
      7,
      expect.any(FormData)
    );
    expect(sentFields(AiAgentKnowledgeAPI.createProduct)).toEqual({
      sku: 'oli-1',
      name: 'Helix',
      description: '',
      brand_id: '1',
      category_id: '',
      price_type: 'fixed',
      price: '150000',
      price_unit_id: '2',
      stock: '',
      bonus: 'Gratis pasang',
    });
  });

  it('shows the SKU of a product without an input, and sends only the fields that changed', async () => {
    AiAgentKnowledgeAPI.updateProduct.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open({
      id: 5,
      sku: 'PRD-000005',
      name: 'Roti',
      description: null,
      price: 25000,
      price_type: null,
      stock: 0,
      bonus: null,
      brand: { id: 1, kind: 'brand', name: 'Shell' },
    });
    await flushPromises();

    expect(wrapper.find('#ai-agent-product-sku').exists()).toBe(false);
    expect(wrapper.find('[data-testid="product-sku"]').exists()).toBe(true);
    const confirm = wrapper.find('[data-test="confirm"]');
    await confirm.trigger('click');
    await flushPromises();
    expect(AiAgentKnowledgeAPI.updateProduct.mock.calls[0][1]).toBe(5);
    expect(sentFields(AiAgentKnowledgeAPI.updateProduct)).toEqual({});

    await wrapper.find('#ai-agent-product-stock').setValue('5');
    await confirm.trigger('click');
    await flushPromises();
    expect(
      Object.fromEntries(AiAgentKnowledgeAPI.updateProduct.mock.calls[1][2])
    ).toEqual({ stock: '5' });
  });

  it('clears and disables the price for Contact for price', async () => {
    AiAgentKnowledgeAPI.updateProduct.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open({ id: 5, sku: 'PRD-1', name: 'Roti', price: 25000 });
    await flushPromises();

    await wrapper
      .findComponent({ name: 'Select' })
      .vm.$emit('update:modelValue', 'contact_for_price');
    expect(wrapper.find('#ai-agent-product-price').element.disabled).toBe(true);
    await wrapper.find('[data-test="confirm"]').trigger('click');
    await flushPromises();

    expect(sentFields(AiAgentKnowledgeAPI.updateProduct)).toEqual({
      price_type: 'contact_for_price',
      price: '',
    });
  });

  it('creates an option typed in a picker and picks it', async () => {
    AiAgentKnowledgeAPI.createProductOption.mockResolvedValue({
      data: { id: 9, kind: 'category', name: 'Oli Mesin' },
    });
    const wrapper = mountDialog();
    wrapper.vm.open();
    await flushPromises();

    const category = wrapper.findAllComponents({
      name: 'ProductOptionSelect',
    })[1];
    await category.vm.$emit('create', 'Oli Mesin');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.createProductOption).toHaveBeenCalledWith(7, {
      kind: 'category',
      name: 'Oli Mesin',
    });
    expect(category.props('options')).toEqual([
      { id: 9, kind: 'category', name: 'Oli Mesin' },
    ]);
    expect(category.props('modelValue')).toBe(9);
  });
});
