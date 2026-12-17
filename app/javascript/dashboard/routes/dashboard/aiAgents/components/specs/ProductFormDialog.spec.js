import { flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import ProductFormDialog from '../ProductFormDialog.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: {
    getProductOptions: vi.fn(),
    createProductOption: vi.fn(),
    createProduct: vi.fn(),
    createProductVariant: vi.fn(),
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
// The form data sent, in order, for fields sent more than once.
const sentEntries = mock => [...mock.mock.calls[0].at(-1).entries()];
const selectOf = (wrapper, testId) =>
  wrapper
    .findAllComponents({ name: 'Select' })
    .find(select => select.attributes('data-testid') === testId);
const parent = { id: 3, name: 'Helix Ultra', image_url: 'helix.png' };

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

  it('asks for a SKU, blank to generate one, and sends the catalog fields of a new product', async () => {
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
      product_type: 'simple',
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

  it('starts a new product in the category it is given, which the form can still change (#321 AC6)', async () => {
    AiAgentKnowledgeAPI.getProductOptions.mockResolvedValue({
      data: {
        payload: [
          { id: 4, kind: 'category', name: 'Layanan' },
          { id: 5, kind: 'category', name: 'Oli' },
        ],
      },
    });
    AiAgentKnowledgeAPI.createProduct.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open(null, { categoryId: 4 });
    await flushPromises();

    const category = wrapper.findAllComponents({
      name: 'ProductOptionSelect',
    })[1];
    expect(category.props('modelValue')).toBe(4);
    await wrapper.find('#ai-agent-product-name').setValue('Ganti Oli');
    await wrapper.find('#ai-agent-product-price').setValue('50000');
    await wrapper.find('[data-test="confirm"]').trigger('click');
    await flushPromises();
    expect(sentFields(AiAgentKnowledgeAPI.createProduct)).toMatchObject({
      name: 'Ganti Oli',
      category_id: '4',
    });

    wrapper.vm.open(null, { categoryId: 4 });
    await flushPromises();
    await category.vm.$emit('update:modelValue', 5);
    expect(category.props('modelValue')).toBe(5);

    wrapper.vm.open({ id: 1, name: 'Helix', category: null });
    await flushPromises();
    expect(category.props('modelValue')).toBe('');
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

  it('creates a variable product with its variants in one request, each priced on its own', async () => {
    AiAgentKnowledgeAPI.createProduct.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open();
    await flushPromises();

    await selectOf(wrapper, 'product-type').vm.$emit(
      'update:modelValue',
      'variable'
    );
    expect(wrapper.find('#ai-agent-product-price').exists()).toBe(false);
    await wrapper.find('#ai-agent-product-name').setValue('Helix Ultra');
    const confirm = wrapper.find('[data-test="confirm"]');
    let rows = wrapper.findAll('[data-testid="variant-row"]');
    expect(rows).toHaveLength(1);
    await rows[0].find('input[id$="-name"]').setValue(' 5W-30 / 1L ');
    await rows[0].find('input[id$="-sku"]').setValue('hx-1l');
    await rows[0].find('input[id$="-price"]').setValue('150000');
    await rows[0].find('input[id$="-stock"]').setValue('20');

    const addButton = wrapper
      .findAllComponents({ name: 'Button' })
      .find(button => button.attributes('icon') === 'i-lucide-plus');
    await addButton.vm.$emit('click');
    rows = wrapper.findAll('[data-testid="variant-row"]');
    expect(rows).toHaveLength(2);
    await rows[1].find('input[id$="-name"]').setValue('5W-30 / 4L');
    expect(confirm.element.disabled).toBe(true);
    await rows[1]
      .findComponent({ name: 'Select' })
      .vm.$emit('update:modelValue', 'contact_for_price');
    expect(confirm.element.disabled).toBe(false);

    await confirm.trigger('click');
    await flushPromises();

    const variantEntries = (name, sku, priceType, price, stock) => [
      ['variants[][variant_name]', name],
      ['variants[][sku]', sku],
      ['variants[][price_type]', priceType],
      ['variants[][price]', price],
      ['variants[][price_unit_id]', ''],
      ['variants[][stock]', stock],
      ['variants[][bonus]', ''],
    ];
    expect(sentEntries(AiAgentKnowledgeAPI.createProduct)).toEqual([
      ['sku', ''],
      ['product_type', 'variable'],
      ['name', 'Helix Ultra'],
      ['description', ''],
      ['brand_id', ''],
      ['category_id', ''],
      ...variantEntries('5W-30 / 1L', 'hx-1l', 'fixed', '150000', '20'),
      ...variantEntries('5W-30 / 4L', '', 'contact_for_price', '', ''),
    ]);
  });

  it('adds a variant to a variable product, showing the image of the product until it has its own', async () => {
    AiAgentKnowledgeAPI.createProductVariant.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open(null, { parent });
    await flushPromises();

    expect(wrapper.find('img').attributes('src')).toBe('helix.png');
    expect(wrapper.find('#ai-agent-product-name').exists()).toBe(false);
    expect(selectOf(wrapper, 'product-type')).toBeUndefined();
    const confirm = wrapper.find('[data-test="confirm"]');
    await wrapper.find('#ai-agent-product-price').setValue('550000');
    expect(confirm.element.disabled).toBe(true);
    await wrapper.find('#ai-agent-product-variant-name').setValue('5W-30 / 4L');
    await confirm.trigger('click');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.createProductVariant.mock.calls[0][0]).toBe(7);
    expect(AiAgentKnowledgeAPI.createProductVariant.mock.calls[0][1]).toBe(3);
    expect(sentFields(AiAgentKnowledgeAPI.createProductVariant)).toEqual({
      sku: '',
      variant_name: '5W-30 / 4L',
      price_type: 'fixed',
      price: '550000',
      price_unit_id: '',
      stock: '',
      bonus: '',
    });
  });

  it('edits a variant, sending only what changed', async () => {
    AiAgentKnowledgeAPI.updateProduct.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open(
      {
        id: 11,
        sku: 'HX-1L',
        product_type: 'variant',
        variant_name: '5W-30 / 1L',
        price: 150000,
        price_type: null,
        stock: 20,
        bonus: null,
        image_url: '',
      },
      { parent }
    );
    await flushPromises();

    expect(wrapper.find('[data-testid="product-sku"]').exists()).toBe(true);
    await wrapper.find('#ai-agent-product-stock').setValue('18');
    await wrapper.find('[data-test="confirm"]').trigger('click');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.updateProduct.mock.calls[0][1]).toBe(11);
    expect(sentFields(AiAgentKnowledgeAPI.updateProduct)).toEqual({
      stock: '18',
    });
  });

  it('edits what the variants of a variable product share, without prices', async () => {
    AiAgentKnowledgeAPI.updateProduct.mockResolvedValue({});
    const wrapper = mountDialog();
    wrapper.vm.open({
      id: 3,
      sku: 'HX',
      product_type: 'variable',
      name: 'Helix Ultra',
      description: null,
      price: null,
      stock: null,
      variants: [{ id: 11, variant_name: '5W-30 / 1L' }],
    });
    await flushPromises();

    expect(wrapper.find('#ai-agent-product-price').exists()).toBe(false);
    expect(wrapper.find('[data-testid="variant-row"]').exists()).toBe(false);
    expect(wrapper.find('[data-testid="variants-hint"]').exists()).toBe(true);
    await wrapper.find('#ai-agent-product-name').setValue('Helix Ultra Pro');
    await wrapper.find('[data-test="confirm"]').trigger('click');
    await flushPromises();

    expect(sentFields(AiAgentKnowledgeAPI.updateProduct)).toEqual({
      name: 'Helix Ultra Pro',
    });
  });
});
