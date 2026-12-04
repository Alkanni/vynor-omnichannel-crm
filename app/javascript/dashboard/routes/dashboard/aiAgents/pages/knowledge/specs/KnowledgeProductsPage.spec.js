import { flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import KnowledgeProductsPage from '../KnowledgeProductsPage.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: { getProducts: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

const i18n = createI18n({
  legacy: false,
  locale: 'en',
  messages: {
    en: {
      AI_AGENTS: {
        KNOWLEDGE: {
          PRODUCT: {
            SKU: 'SKU:',
            BRAND: 'Brand:',
            CATEGORY: 'Category:',
            STOCK: 'Stock:',
            PRICE: 'Price:',
            PRICE_PER_UNIT: '{price} / {unit}',
            PRICE_STARTING_FROM: 'From {price}',
            PRICE_NEGOTIABLE: '{price}, negotiable',
            PRICE_CONTACT: 'Contact for price',
            VARIANTS: 'Variants:',
            VARIANT_COUNT: '{count} variant | {count} variants',
          },
        },
      },
    },
  },
});

const mountPage = (stubs = {}) =>
  mount(KnowledgeProductsPage, {
    props: { agent: { id: 7 } },
    global: {
      plugins: [i18n],
      directives: { tooltip: {} },
      stubs: {
        Button: true,
        Checkbox: true,
        Input: true,
        Icon: true,
        Spinner: true,
        ConfirmDeleteDialog: true,
        ProductFormDialog: true,
        PaginationFooter: {
          name: 'PaginationFooter',
          props: ['currentPage', 'totalItems', 'itemsPerPage'],
          emits: ['update:currentPage'],
          template: '<div />',
        },
        ...stubs,
      },
    },
  });

const product = attributes => ({
  sku: 'PRD-000001',
  brand: null,
  category: null,
  price: 25000,
  price_type: null,
  price_unit: null,
  stock: null,
  ...attributes,
});

describe('KnowledgeProductsPage', () => {
  beforeEach(() => vi.clearAllMocks());

  it('shows the SKU, brand, category, recorded stock (0 too), and the price by its type and unit in the currency of the list', async () => {
    AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
      data: {
        currency: 'IDR',
        meta: { count: 5, current_page: 1 },
        payload: [
          product({
            id: 1,
            name: 'Helix',
            sku: 'OLI-1',
            brand: { id: 1, name: 'Shell' },
            category: { id: 2, name: 'Oli' },
            price_unit: { id: 3, name: 'Liter' },
            stock: 0,
          }),
          product({ id: 2, name: 'Servis', price_type: 'starting_from' }),
          product({ id: 3, name: 'Mobil', price_type: 'negotiable' }),
          product({
            id: 4,
            name: 'Konsultasi',
            price: null,
            price_type: 'contact_for_price',
          }),
        ],
      },
    });

    const wrapper = mountPage();
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledWith(7, {
      query: '',
      page: 1,
    });
    const identities = wrapper
      .findAll('[data-testid="product-identity"]')
      .map(item =>
        item
          .findAll(':scope > span')
          .map(part => part.text().replace(/\s+/g, ' '))
      );
    expect(identities).toEqual([
      ['SKU: OLI-1', 'Brand: Shell', 'Category: Oli'],
      ['SKU: PRD-000001'],
      ['SKU: PRD-000001'],
      ['SKU: PRD-000001'],
    ]);
    const [full, ...others] = wrapper.findAll('dl');
    expect(full.findAll('dt').map(item => item.text())).toEqual([
      'Stock:',
      'Price:',
    ]);
    expect(
      full.findAll('dd').map(item => item.text().replace(/\s/g, ' '))
    ).toEqual(['0', 'IDR 25,000 / Liter']);
    expect(others[0].findAll('dt').map(item => item.text())).toEqual([
      'Price:',
    ]);
    expect(
      others.map(list => list.find('dd').text().replace(/\s/g, ' '))
    ).toEqual([
      'From IDR 25,000',
      'IDR 25,000, negotiable',
      'Contact for price',
    ]);
    expect(
      wrapper.findComponent({ name: 'ProductFormDialog' }).props()
    ).toMatchObject({ currency: 'IDR' });
    expect(wrapper.findComponent({ name: 'PaginationFooter' }).exists()).toBe(
      false
    );
  });

  it('pages through the products 25 at a time', async () => {
    AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
      data: {
        currency: 'IDR',
        meta: { count: 30, current_page: 1 },
        payload: [product({ id: 1, name: 'Helix' })],
      },
    });

    const wrapper = mountPage();
    await flushPromises();

    const pagination = wrapper.findComponent({ name: 'PaginationFooter' });
    expect(pagination.props()).toMatchObject({
      currentPage: 1,
      totalItems: 30,
      itemsPerPage: 25,
    });
    await pagination.vm.$emit('update:currentPage', 2);
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenLastCalledWith(7, {
      query: '',
      page: 2,
    });
  });

  describe('variable products', () => {
    const variable = product({
      id: 5,
      sku: 'HX',
      name: 'Helix Ultra',
      product_type: 'variable',
      price: null,
      image_url: 'helix.png',
      variants: [
        product({
          id: 6,
          sku: 'HX-1L',
          product_type: 'variant',
          variant_name: '5W-30 / 1L',
          price: 150000,
          stock: 20,
          image_url: '',
        }),
        product({
          id: 7,
          sku: 'HX-4L',
          product_type: 'variant',
          variant_name: '5W-30 / 4L',
          price: 550000,
          price_type: 'starting_from',
          image_url: '4l.png',
        }),
      ],
    });
    const open = vi.fn();
    const formDialog = {
      ProductFormDialog: {
        name: 'ProductFormDialog',
        props: ['agentId', 'currency'],
        template: '<div />',
        methods: { open },
      },
    };
    const buttonOf = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'Button' })
        .find(button => button.attributes('data-testid') === testId);

    beforeEach(() => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
        data: {
          currency: 'IDR',
          meta: { count: 1, current_page: 1 },
          payload: [variable],
        },
      });
    });

    it('counts the variants and shows them on demand, those without an image with the image of the product', async () => {
      const wrapper = mountPage(formDialog);
      await flushPromises();

      const count = wrapper.find('dl');
      expect([count.find('dt').text(), count.find('dd').text()]).toEqual([
        'Variants:',
        '2 variants',
      ]);
      expect(wrapper.findAll('[data-testid="variant-row"]')).toHaveLength(0);

      await buttonOf(wrapper, 'toggle-variants').vm.$emit('click');
      const rows = wrapper.findAll('[data-testid="variant-row"]');
      expect(rows.map(row => row.find('img').attributes('src'))).toEqual([
        'helix.png',
        '4l.png',
      ]);
      expect(
        rows.map(row =>
          row
            .findAll('dt, dd')
            .map(item => item.text().replace(/\s/g, ' '))
            .join(' ')
        )
      ).toEqual(['Stock: 20 Price: IDR 150,000', 'Price: From IDR 550,000']);

      await buttonOf(wrapper, 'toggle-variants').vm.$emit('click');
      expect(wrapper.findAll('[data-testid="variant-row"]')).toHaveLength(0);
    });

    it('edits a variant and adds one with its product', async () => {
      const wrapper = mountPage(formDialog);
      await flushPromises();

      await buttonOf(wrapper, 'toggle-variants').vm.$emit('click');
      await wrapper
        .findAll('[data-testid="variant-row"]')[1]
        .find('button')
        .trigger('click');
      expect(open).toHaveBeenLastCalledWith(variable.variants[1], {
        parent: variable,
      });

      await buttonOf(wrapper, 'add-variant').vm.$emit('click');
      expect(open).toHaveBeenLastCalledWith(null, { parent: variable });
    });

    it('shows the variants of the variable products a search finds', async () => {
      vi.useFakeTimers();
      const wrapper = mountPage(formDialog);
      await flushPromises();

      await wrapper
        .findComponent({ name: 'Input' })
        .vm.$emit('update:modelValue', 'hx-4');
      vi.advanceTimersByTime(300);
      await flushPromises();
      vi.useRealTimers();

      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenLastCalledWith(7, {
        query: 'hx-4',
        page: 1,
      });
      expect(wrapper.findAll('[data-testid="variant-row"]')).toHaveLength(2);
    });
  });
});
