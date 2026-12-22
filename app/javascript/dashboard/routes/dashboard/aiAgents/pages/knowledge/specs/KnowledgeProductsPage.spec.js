import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAlert } from 'dashboard/composables';
import KnowledgeProductsPage from '../KnowledgeProductsPage.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: {
    getProducts: vi.fn(),
    archiveProduct: vi.fn(),
    restoreProduct: vi.fn(),
    bulkArchiveProducts: vi.fn(),
    bulkUpdateProductCategory: vi.fn(),
    exportProducts: vi.fn(),
    getProductOptions: vi.fn(),
  },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
const { route, router } = await vi.hoisted(async () => {
  const { reactive } = await import('vue');
  const currentRoute = reactive({
    name: 'ai_agents_knowledge_products',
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
// Mocked rather than stubbed: a stub named Button would also stand for the native button the product rows render
// (see the dynamic row element of KnowledgeProductsPage).
vi.mock('dashboard/components-next/button/Button.vue', () => ({
  default: {
    name: 'Button',
    props: ['label', 'icon', 'color', 'variant', 'size'],
    emits: ['click'],
    template: '<span />',
  },
}));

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
            TABS: { ACTIVE: 'Active', ARCHIVED: 'Archived' },
            ARCHIVE_TITLE: 'Archive {name}?',
            RESTORE_TITLE: 'Restore {name}?',
            BULK_ARCHIVE_TITLE: 'Archive {count} products?',
            BULK_REJECTED:
              '{count} product could not be archived: | {count} products could not be archived:',
            REJECTED_ITEM: '{name}: {reason}',
            ARCHIVE_ERROR: 'Could not archive. Please try again.',
            ARCHIVE_SELECTED: 'Archive selected ({count})',
            CATEGORY_FILTER: { EMPTY: 'No products in this category yet.' },
            CHANGE_CATEGORY: {
              NONE: 'Without category',
              SUCCESS:
                'Category changed for {count} product | Category changed for {count} products',
              REJECTED:
                '{count} product could not be changed: | {count} products could not be changed:',
            },
            EXPORT: {
              ALL: 'All products',
              SELECTED: 'Selected ({count})',
              FILTERED: 'Search results, all pages',
              XLSX: 'Excel (.xlsx)',
              CSV: 'CSV (.csv)',
              ERROR: 'Could not export the products. Please try again.',
            },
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
        Checkbox: true,
        Input: true,
        Icon: true,
        Spinner: true,
        ProductFormDialog: true,
        ProductHistoryDialog: true,
        ConvertProductDialog: true,
        MoveVariantDialog: true,
        ProductImportDialog: true,
        ProductImportHistory: true,
        ManageProductOptionsDialog: true,
        ProductCategoryFilter: {
          name: 'ProductCategoryFilter',
          props: ['modelValue', 'categories', 'counts'],
          emits: ['update:modelValue', 'manage'],
          template: '<div />',
        },
        DropdownMenu: {
          name: 'DropdownMenu',
          props: ['menuSections'],
          emits: ['action'],
          template: '<div />',
        },
        TabBar: true,
        Dialog: true,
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
  // A page left mounted would write its filters back into the shared route of the next example.
  enableAutoUnmount(afterEach);

  beforeEach(() => {
    vi.clearAllMocks();
    route.query = {};
    AiAgentKnowledgeAPI.getProductOptions.mockResolvedValue({
      data: { payload: [] },
    });
  });

  it('shows the SKU, brand, category, recorded stock (0 too), and the price by its type and unit in the currency of the list', async () => {
    AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
      data: {
        currency: 'IDR',
        meta: { count: 5, current_page: 1, category_counts: {} },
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
      signal: expect.any(AbortSignal),
      query: '',
      page: 1,
      status: 'active',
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
        meta: { count: 30, current_page: 1, category_counts: {} },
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
      signal: expect.any(AbortSignal),
      query: '',
      page: 2,
      status: 'active',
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
          meta: { count: 1, current_page: 1, category_counts: {} },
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
        signal: expect.any(AbortSignal),
        query: 'hx-4',
        page: 1,
        status: 'active',
      });
      expect(wrapper.findAll('[data-testid="variant-row"]')).toHaveLength(2);
    });
  });

  describe('archive and restore (#238)', () => {
    const openDialog = vi.fn();
    const closeDialog = vi.fn();
    const openHistory = vi.fn();
    const dialogs = {
      Dialog: {
        name: 'Dialog',
        props: ['type', 'title', 'description', 'confirmButtonLabel'],
        emits: ['confirm'],
        template: '<div />',
        methods: { open: openDialog, close: closeDialog },
      },
      ProductHistoryDialog: {
        name: 'ProductHistoryDialog',
        props: ['agentId', 'currency'],
        template: '<div />',
        methods: { open: openHistory },
      },
      TabBar: {
        name: 'TabBar',
        props: ['tabs', 'initialActiveTab'],
        emits: ['tabChanged'],
        template: '<div />',
      },
    };
    const buttonsOf = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'Button' })
        .filter(button => button.attributes('data-testid') === testId);
    const confirm = async wrapper => {
      await wrapper.findComponent({ name: 'Dialog' }).vm.$emit('confirm');
      await flushPromises();
    };
    const listOf = payload => ({
      data: {
        currency: 'IDR',
        meta: { count: payload.length, category_counts: {} },
        payload,
      },
    });
    const stabill = product({ id: 1, name: 'Stabill', product_type: 'simple' });
    const servis = product({ id: 2, name: 'Servis', product_type: 'simple' });

    it('archives a product after confirmation, and shows the reason the server refuses one', async () => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(
        listOf([stabill, servis])
      );
      AiAgentKnowledgeAPI.archiveProduct.mockResolvedValueOnce({});
      const wrapper = mountPage(dialogs);
      await flushPromises();

      expect(wrapper.findComponent({ name: 'TabBar' }).props('tabs')).toEqual([
        { value: 'active', label: 'Active' },
        { value: 'archived', label: 'Archived' },
      ]);
      await buttonsOf(wrapper, 'archive-product')[0].vm.$emit('click');
      expect(openDialog).toHaveBeenCalled();
      expect(wrapper.findComponent({ name: 'Dialog' }).props()).toMatchObject({
        type: 'alert',
        title: 'Archive Stabill?',
      });
      await confirm(wrapper);
      expect(AiAgentKnowledgeAPI.archiveProduct).toHaveBeenCalledWith(7, 1);
      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledTimes(2);
      expect(wrapper.emitted('knowledgeChanged')).toHaveLength(1);

      AiAgentKnowledgeAPI.archiveProduct.mockRejectedValueOnce({
        response: { data: { message: 'This product is already archived' } },
      });
      await buttonsOf(wrapper, 'archive-product')[1].vm.$emit('click');
      await confirm(wrapper);
      expect(useAlert).toHaveBeenLastCalledWith(
        'This product is already archived'
      );
    });

    it('archives the selected products at once and lists those it could not archive, with the reason (AC3)', async () => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(
        listOf([stabill, servis])
      );
      AiAgentKnowledgeAPI.bulkArchiveProducts.mockResolvedValue({
        data: {
          archived: [1],
          rejected: [{ id: 2, message: 'This product is already archived' }],
        },
      });
      const wrapper = mountPage(dialogs);
      await flushPromises();

      expect(buttonsOf(wrapper, 'bulk-archive')).toHaveLength(0);
      await wrapper
        .findAllComponents({ name: 'Checkbox' })[0]
        .vm.$emit('update:modelValue', true);
      await buttonsOf(wrapper, 'bulk-archive')[0].vm.$emit('click');
      expect(wrapper.findComponent({ name: 'Dialog' }).props('title')).toBe(
        'Archive 2 products?'
      );
      await confirm(wrapper);

      expect(AiAgentKnowledgeAPI.bulkArchiveProducts).toHaveBeenCalledWith(
        7,
        [1, 2]
      );
      const rejected = wrapper.find('[data-testid="bulk-rejected"]');
      expect(rejected.find('p').text()).toBe(
        '1 product could not be archived:'
      );
      expect(rejected.findAll('li').map(item => item.text())).toEqual([
        'Servis: This product is already archived',
      ]);
    });

    it('lists the archived products without editing them, and restores a product or a variant archived on its own', async () => {
      const archivedParent = product({
        id: 5,
        name: 'Helix Ultra',
        product_type: 'variable',
        archived_at: 1764800000,
        variants: [
          product({ id: 6, variant_name: '1L', product_type: 'variant' }),
          product({
            id: 7,
            variant_name: '4L',
            product_type: 'variant',
            archived_at: 1764700000,
          }),
        ],
      });
      const activeParent = product({
        id: 8,
        name: 'Rimula',
        product_type: 'variable',
        archived_at: null,
        variants: [
          product({
            id: 9,
            variant_name: '5L',
            product_type: 'variant',
            archived_at: 1764700000,
          }),
        ],
      });
      AiAgentKnowledgeAPI.getProducts.mockResolvedValueOnce(listOf([stabill]));
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(
        listOf([archivedParent, activeParent])
      );
      AiAgentKnowledgeAPI.restoreProduct.mockResolvedValue({});
      const wrapper = mountPage(dialogs);
      await flushPromises();

      await wrapper
        .findComponent({ name: 'TabBar' })
        .vm.$emit('tabChanged', { value: 'archived' });
      await flushPromises();

      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenLastCalledWith(7, {
        signal: expect.any(AbortSignal),
        query: '',
        page: 1,
        status: 'archived',
      });
      expect(wrapper.findAllComponents({ name: 'Checkbox' })).toHaveLength(0);
      expect(wrapper.find('[data-testid="product-row"] button').exists()).toBe(
        false
      );
      expect(buttonsOf(wrapper, 'archive-product')).toHaveLength(0);
      expect(buttonsOf(wrapper, 'restore-product')).toHaveLength(1);
      expect(wrapper.findAll('[data-testid="active-badge"]')).toHaveLength(1);
      expect(wrapper.findAll('[data-testid="variant-row"]')).toHaveLength(3);
      expect(
        wrapper.findAll('[data-testid="archived-separately"]')
      ).toHaveLength(1);
      expect(buttonsOf(wrapper, 'restore-variant')).toHaveLength(1);

      await buttonsOf(wrapper, 'restore-product')[0].vm.$emit('click');
      expect(wrapper.findComponent({ name: 'Dialog' }).props()).toMatchObject({
        type: 'edit',
        title: 'Restore Helix Ultra?',
      });
      await confirm(wrapper);
      expect(AiAgentKnowledgeAPI.restoreProduct).toHaveBeenLastCalledWith(7, 5);

      await buttonsOf(wrapper, 'restore-variant')[0].vm.$emit('click');
      await confirm(wrapper);
      expect(AiAgentKnowledgeAPI.restoreProduct).toHaveBeenLastCalledWith(7, 9);
    });

    it('opens the history of a product', async () => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(listOf([stabill]));
      const wrapper = mountPage(dialogs);
      await flushPromises();

      await buttonsOf(wrapper, 'show-history')[0].vm.$emit('click');

      expect(openHistory).toHaveBeenCalledWith(stabill);
    });
  });

  describe('convert and move (#239)', () => {
    const openConvert = vi.fn();
    const openMove = vi.fn();
    const dialogs = {
      ConvertProductDialog: {
        name: 'ConvertProductDialog',
        props: ['agentId'],
        emits: ['converted'],
        template: '<div />',
        methods: { open: openConvert },
      },
      MoveVariantDialog: {
        name: 'MoveVariantDialog',
        props: ['agentId'],
        emits: ['moved'],
        template: '<div />',
        methods: { open: openMove },
      },
    };
    const stabill = product({ id: 1, name: 'Stabill', product_type: 'simple' });
    const helix = product({
      id: 5,
      name: 'Helix Ultra',
      product_type: 'variable',
      variants: [
        product({ id: 6, variant_name: '1L', product_type: 'variant' }),
        product({ id: 7, variant_name: '4L', product_type: 'variant' }),
      ],
    });
    const listOf = payload => ({
      data: {
        currency: 'IDR',
        meta: { count: payload.length, current_page: 1, category_counts: {} },
        payload,
      },
    });
    const buttonsOf = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'Button' })
        .filter(button => button.attributes('data-testid') === testId);

    beforeEach(() => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(
        listOf([stabill, helix])
      );
    });

    it('converts a simple product, then lists it with its variants', async () => {
      const wrapper = mountPage(dialogs);
      await flushPromises();

      const convert = buttonsOf(wrapper, 'convert-product');
      expect(convert).toHaveLength(1);
      await convert[0].vm.$emit('click');
      expect(openConvert).toHaveBeenCalledWith(stabill);

      const converted = {
        ...stabill,
        product_type: 'variable',
        variants: [
          product({ id: 2, variant_name: 'Standar', product_type: 'variant' }),
        ],
      };
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(
        listOf([converted, helix])
      );
      await wrapper
        .findComponent({ name: 'ConvertProductDialog' })
        .vm.$emit('converted', converted);
      await flushPromises();

      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledTimes(2);
      expect(
        wrapper.findAll('[data-testid="variant-row"]').map(row => row.text())
      ).toEqual([expect.stringContaining('Standar')]);
      expect(wrapper.emitted('knowledgeChanged')).toHaveLength(1);
    });

    it('moves a variant with its variable product, then lists the target with its variants', async () => {
      const wrapper = mountPage(dialogs);
      await flushPromises();

      await buttonsOf(wrapper, 'toggle-variants')[0].vm.$emit('click');
      const move = buttonsOf(wrapper, 'move-variant');
      expect(move).toHaveLength(2);
      await move[1].vm.$emit('click');
      expect(openMove).toHaveBeenCalledWith(helix.variants[1], helix);

      await wrapper
        .findComponent({ name: 'MoveVariantDialog' })
        .vm.$emit('moved', { ...helix.variants[1], parent_id: 5 });
      await flushPromises();

      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledTimes(2);
      expect(wrapper.findAll('[data-testid="variant-row"]')).toHaveLength(2);
      expect(wrapper.emitted('knowledgeChanged')).toHaveLength(1);
    });

    it('neither converts nor moves archived products', async () => {
      const wrapper = mountPage({
        ...dialogs,
        TabBar: { name: 'TabBar', emits: ['tabChanged'], template: '<div />' },
      });
      await flushPromises();
      await wrapper
        .findComponent({ name: 'TabBar' })
        .vm.$emit('tabChanged', { value: 'archived' });
      await flushPromises();

      expect(buttonsOf(wrapper, 'convert-product')).toHaveLength(0);
      expect(buttonsOf(wrapper, 'move-variant')).toHaveLength(0);
    });
  });

  describe('import (#240)', () => {
    const openImport = vi.fn();
    const openImportHistory = vi.fn();
    const dialogs = {
      ProductImportDialog: {
        name: 'ProductImportDialog',
        props: ['agentId', 'currency'],
        emits: ['imported'],
        template: '<div />',
        methods: { open: openImport },
      },
      ProductImportHistory: {
        name: 'ProductImportHistory',
        props: ['agentId', 'currency'],
        template: '<div />',
        methods: { open: openImportHistory },
      },
    };
    const buttonOf = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'Button' })
        .find(button => button.attributes('data-testid') === testId);

    it('opens the import and its history, and lists the products again once an import is saved', async () => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
        data: { currency: 'IDR', payload: [] },
      });
      const wrapper = mountPage(dialogs);
      await flushPromises();

      await buttonOf(wrapper, 'import-products').vm.$emit('click');
      await buttonOf(wrapper, 'import-history').vm.$emit('click');
      expect(openImport).toHaveBeenCalled();
      expect(openImportHistory).toHaveBeenCalled();
      expect(
        wrapper.findComponent({ name: 'ProductImportDialog' }).props()
      ).toEqual({ agentId: 7, currency: 'IDR' });

      await wrapper
        .findComponent({ name: 'ProductImportDialog' })
        .vm.$emit('imported');
      await flushPromises();

      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledTimes(2);
      expect(wrapper.emitted('knowledgeChanged')).toHaveLength(1);
    });
  });

  describe('export (#241)', () => {
    const variable = product({
      id: 5,
      sku: 'HX',
      name: 'Helix Ultra',
      product_type: 'variable',
      variants: [6, 7, 8].map(id =>
        product({ id, sku: `HX-${id}`, product_type: 'variant' })
      ),
    });
    const simple = product({ id: 9, name: 'Stabill' });
    const buttonOf = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'Button' })
        .find(button => button.attributes('data-testid') === testId);
    const checkboxes = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'Checkbox' })
        .filter(checkbox => checkbox.attributes('data-testid') === testId);
    const openMenu = async wrapper => {
      await buttonOf(wrapper, 'export-products').vm.$emit('click');
      return wrapper.findComponent({ name: 'DropdownMenu' });
    };
    const exportAs = async (wrapper, mode, format) => {
      const menu = await openMenu(wrapper);
      const item = menu
        .props('menuSections')
        .flatMap(section => section.items)
        .find(each => each.mode === mode && each.format === format);
      await menu.vm.$emit('action', item);
      await flushPromises();
      return item;
    };
    const mountList = async () => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue({
        data: {
          currency: 'IDR',
          meta: { count: 2, current_page: 1, category_counts: {} },
          payload: [variable, simple],
        },
      });
      const wrapper = mountPage();
      await flushPromises();
      await buttonOf(wrapper, 'toggle-variants').vm.$emit('click');
      return wrapper;
    };

    beforeEach(() => {
      AiAgentKnowledgeAPI.exportProducts.mockResolvedValue({ data: 'file' });
      URL.createObjectURL = vi.fn(() => 'blob:products');
      URL.revokeObjectURL = vi.fn();
      vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(
        () => {}
      );
    });

    it('exports all products as XLSX or CSV, with Selected off until products are chosen and Filtered off until a search', async () => {
      const wrapper = await mountList();

      const menu = await openMenu(wrapper);
      expect(
        menu
          .props('menuSections')
          .map(section => [
            section.title,
            section.items.map(item => [item.label, !!item.disabled]),
          ])
      ).toEqual([
        [
          'All products',
          [
            ['Excel (.xlsx)', false],
            ['CSV (.csv)', false],
          ],
        ],
        [
          'Selected (0)',
          [
            ['Excel (.xlsx)', true],
            ['CSV (.csv)', true],
          ],
        ],
        [
          'Search results, all pages',
          [
            ['Excel (.xlsx)', true],
            ['CSV (.csv)', true],
          ],
        ],
      ]);

      await menu.vm.$emit('action', menu.props('menuSections')[0].items[0]);
      await flushPromises();
      expect(AiAgentKnowledgeAPI.exportProducts).toHaveBeenCalledWith(7, {
        format: 'xlsx',
        mode: 'all',
        ids: undefined,
        query: undefined,
      });
      expect(HTMLAnchorElement.prototype.click).toHaveBeenCalled();
      expect(wrapper.findComponent({ name: 'DropdownMenu' }).exists()).toBe(
        false
      );
    });

    it('chooses variants on their own, a variable product with some of them being partly chosen, not chosen (AC1)', async () => {
      const wrapper = await mountList();
      const [parentBox, simpleBox] = checkboxes(wrapper, 'select-product');

      await checkboxes(wrapper, 'select-variant')[1].vm.$emit(
        'update:modelValue',
        true
      );
      expect(parentBox.props()).toMatchObject({
        modelValue: false,
        indeterminate: true,
      });
      await exportAs(wrapper, 'selected', 'csv');
      expect(AiAgentKnowledgeAPI.exportProducts).toHaveBeenLastCalledWith(7, {
        format: 'csv',
        mode: 'selected',
        ids: [7],
        query: undefined,
      });

      // Choosing the variable product chooses it whole, its variants with it.
      await parentBox.vm.$emit('update:modelValue', true);
      await simpleBox.vm.$emit('update:modelValue', true);
      expect(
        checkboxes(wrapper, 'select-variant').map(box =>
          box.props('modelValue')
        )
      ).toEqual([true, true, true]);
      await exportAs(wrapper, 'selected', 'csv');
      expect(AiAgentKnowledgeAPI.exportProducts.mock.lastCall[1].ids).toEqual([
        5, 9,
      ]);

      // Leaving one variant out keeps the others chosen on their own.
      await checkboxes(wrapper, 'select-variant')[0].vm.$emit(
        'update:modelValue',
        false
      );
      expect(parentBox.props()).toMatchObject({
        modelValue: false,
        indeterminate: true,
      });
      expect(buttonOf(wrapper, 'bulk-archive').props('label')).toBe(
        'Archive selected (3)'
      );
      await exportAs(wrapper, 'selected', 'xlsx');
      expect(AiAgentKnowledgeAPI.exportProducts.mock.lastCall[1].ids).toEqual([
        9, 7, 8,
      ]);

      // Choosing its last variant again chooses the variable product.
      await checkboxes(wrapper, 'select-variant')[0].vm.$emit(
        'update:modelValue',
        true
      );
      expect(parentBox.props()).toMatchObject({
        modelValue: true,
        indeterminate: false,
      });
    });

    it('exports every result of the search, and alerts when the export fails', async () => {
      const wrapper = await mountList();
      // The search fetch is debounced: run it here, or it lands in a later example and calls getProducts there.
      vi.useFakeTimers();
      await wrapper
        .findComponent({ name: 'Input' })
        .vm.$emit('update:modelValue', ' helix ');
      vi.advanceTimersByTime(300);
      await flushPromises();
      vi.useRealTimers();
      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenLastCalledWith(7, {
        signal: expect.any(AbortSignal),
        query: 'helix',
        page: 1,
        status: 'active',
      });

      await exportAs(wrapper, 'filtered', 'csv');
      expect(AiAgentKnowledgeAPI.exportProducts).toHaveBeenLastCalledWith(7, {
        format: 'csv',
        mode: 'filtered',
        ids: undefined,
        query: 'helix',
      });

      AiAgentKnowledgeAPI.exportProducts.mockRejectedValue(new Error('failed'));
      await exportAs(wrapper, 'all', 'csv');
      expect(useAlert).toHaveBeenCalledWith(
        'Could not export the products. Please try again.'
      );
    });
  });
  describe('categories (#321)', () => {
    const openForm = vi.fn();
    const openManage = vi.fn();
    const categoryStubs = {
      ProductFormDialog: {
        name: 'ProductFormDialog',
        props: ['agentId', 'currency'],
        emits: ['saved', 'optionsChanged'],
        template: '<div />',
        methods: { open: openForm },
      },
      ManageProductOptionsDialog: {
        name: 'ManageProductOptionsDialog',
        props: ['agentId', 'options'],
        emits: ['changed'],
        template: '<div />',
        methods: { open: openManage },
      },
      DropdownMenu: {
        name: 'DropdownMenu',
        props: ['menuItems', 'menuSections'],
        emits: ['action'],
        template: '<div />',
      },
      PaginationFooter: {
        name: 'PaginationFooter',
        props: ['currentPage', 'totalItems', 'itemsPerPage'],
        emits: ['update:currentPage'],
        template: '<div />',
      },
    };
    const oli = { id: 2, kind: 'category', name: 'Oli' };
    const layanan = { id: 4, kind: 'category', name: 'Layanan' };
    const helix = product({
      id: 1,
      name: 'Helix',
      product_type: 'simple',
      category: { id: 2, kind: 'category', name: 'Oli' },
    });
    const rimula = product({
      id: 5,
      name: 'Rimula',
      product_type: 'variable',
      variants: [
        product({ id: 6, variant_name: '1L', product_type: 'variant' }),
      ],
    });
    const listed = (payload, count = payload.length) => ({
      data: {
        currency: 'IDR',
        meta: {
          count,
          current_page: 1,
          category_counts: { 2: 1, none: 2 },
        },
        payload,
      },
    });
    const filterOf = wrapper =>
      wrapper.findComponent({ name: 'ProductCategoryFilter' });
    const buttonOf = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'Button' })
        .find(button => button.attributes('data-testid') === testId);
    const addButtonOf = wrapper =>
      wrapper
        .findAllComponents({ name: 'Button' })
        .find(button => button.props('icon') === 'i-lucide-package-plus');
    const menuOf = (wrapper, testId) =>
      wrapper
        .findAllComponents({ name: 'DropdownMenu' })
        .find(menu => menu.attributes('data-testid') === testId);
    const lastQuery = () =>
      AiAgentKnowledgeAPI.getProducts.mock.calls.at(-1)[1];
    const filterBy = async (wrapper, category) => {
      await filterOf(wrapper).vm.$emit('update:modelValue', category);
      await flushPromises();
    };

    beforeEach(() => {
      AiAgentKnowledgeAPI.getProductOptions.mockResolvedValue({
        data: {
          payload: [oli, { id: 3, kind: 'brand', name: 'Shell' }, layanan],
        },
      });
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(listed([helix], 30));
    });

    it('shows the categories with the counts of the list and lists a chosen category from its first page (AC1–AC4)', async () => {
      const wrapper = mountPage(categoryStubs);
      await flushPromises();

      expect(filterOf(wrapper).props()).toEqual({
        modelValue: '',
        categories: [oli, layanan],
        counts: { 2: 1, none: 2 },
      });
      expect(lastQuery()).toMatchObject({ page: 1, categoryId: undefined });

      await wrapper
        .findComponent({ name: 'PaginationFooter' })
        .vm.$emit('update:currentPage', 2);
      await flushPromises();
      expect(lastQuery()).toMatchObject({ page: 2 });

      await filterBy(wrapper, 2);
      expect(lastQuery()).toEqual({
        query: '',
        page: 1,
        status: 'active',
        categoryId: 2,
        signal: expect.any(AbortSignal),
      });
      expect(filterOf(wrapper).props('modelValue')).toBe(2);

      await filterBy(wrapper, 'none');
      expect(lastQuery()).toMatchObject({ page: 1, categoryId: 'none' });

      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(listed([]));
      await filterBy(wrapper, 4);
      expect(wrapper.text()).toContain('No products in this category yet.');

      await filterBy(wrapper, '');
      expect(lastQuery()).toMatchObject({ categoryId: undefined });
    });

    it('adds a product in the category the list shows, and lists the categories again once it is saved (AC6)', async () => {
      const wrapper = mountPage(categoryStubs);
      await flushPromises();

      await addButtonOf(wrapper).vm.$emit('click');
      expect(openForm).toHaveBeenLastCalledWith(null, { categoryId: '' });

      await filterBy(wrapper, 4);
      await addButtonOf(wrapper).vm.$emit('click');
      expect(openForm).toHaveBeenLastCalledWith(null, { categoryId: 4 });

      await filterBy(wrapper, 'none');
      await addButtonOf(wrapper).vm.$emit('click');
      expect(openForm).toHaveBeenLastCalledWith(null, { categoryId: '' });

      AiAgentKnowledgeAPI.getProductOptions.mockClear();
      await wrapper
        .findComponent({ name: 'ProductFormDialog' })
        .vm.$emit('saved');
      await flushPromises();
      expect(AiAgentKnowledgeAPI.getProductOptions).toHaveBeenCalledWith(7, {
        signal: expect.any(AbortSignal),
      });
      expect(wrapper.emitted('knowledgeChanged')).toHaveLength(1);
    });

    it('manages the categories from the page, and a deleted category no longer filters the list (AC7)', async () => {
      const wrapper = mountPage(categoryStubs);
      await flushPromises();

      await filterOf(wrapper).vm.$emit('manage');
      expect(openManage).toHaveBeenCalledWith('category');
      const manage = wrapper.findComponent({
        name: 'ManageProductOptionsDialog',
      });
      expect(manage.props()).toEqual({ agentId: 7, options: [oli, layanan] });

      await filterBy(wrapper, 2);
      AiAgentKnowledgeAPI.getProductOptions.mockResolvedValue({
        data: { payload: [layanan] },
      });
      await manage.vm.$emit('changed');
      await flushPromises();

      expect(filterOf(wrapper).props()).toMatchObject({
        modelValue: '',
        categories: [layanan],
      });
      expect(lastQuery()).toMatchObject({ page: 1, categoryId: undefined });
    });

    it('changes the category of the chosen products and lists those it could not change, with the reason (AC8)', async () => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(
        listed([helix, rimula])
      );
      AiAgentKnowledgeAPI.bulkUpdateProductCategory.mockResolvedValue({
        data: {
          updated: [1],
          rejected: [
            {
              id: 5,
              message:
                'Archived products cannot be changed. Restore the product first',
            },
          ],
        },
      });
      const wrapper = mountPage(categoryStubs);
      await flushPromises();

      expect(buttonOf(wrapper, 'change-category')).toBeUndefined();
      await wrapper
        .findAllComponents({ name: 'Checkbox' })[0]
        .vm.$emit('update:modelValue', true);
      await buttonOf(wrapper, 'change-category').vm.$emit('click');
      const menu = menuOf(wrapper, 'category-menu');
      expect(menu.props('menuItems')).toEqual([
        { label: 'Oli', value: 2, action: 'changeCategory' },
        { label: 'Layanan', value: 4, action: 'changeCategory' },
        { label: 'Without category', value: 'none', action: 'changeCategory' },
      ]);

      AiAgentKnowledgeAPI.getProducts.mockClear();
      await menu.vm.$emit('action', { action: 'changeCategory', value: 4 });
      await flushPromises();

      expect(
        AiAgentKnowledgeAPI.bulkUpdateProductCategory
      ).toHaveBeenCalledWith(7, [1, 5], 4);
      expect(useAlert).toHaveBeenCalledWith('Category changed for 1 product');
      const rejected = wrapper.find('[data-testid="bulk-rejected"]');
      expect(rejected.find('p').text()).toBe('1 product could not be changed:');
      expect(rejected.findAll('li').map(item => item.text())).toEqual([
        'Rimula: Archived products cannot be changed. Restore the product first',
      ]);
      expect(menuOf(wrapper, 'category-menu')).toBeUndefined();
      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledTimes(1);
      expect(wrapper.emitted('knowledgeChanged')).toHaveLength(1);
    });

    it('exports the products of the chosen category with Filtered, without a search (AC9)', async () => {
      AiAgentKnowledgeAPI.exportProducts.mockResolvedValue({ data: 'file' });
      URL.createObjectURL = vi.fn(() => 'blob:products');
      URL.revokeObjectURL = vi.fn();
      vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(
        () => {}
      );
      const wrapper = mountPage(categoryStubs);
      await flushPromises();

      await filterBy(wrapper, 2);
      await buttonOf(wrapper, 'export-products').vm.$emit('click');
      const menu = wrapper.findComponent({ name: 'DropdownMenu' });
      const filtered = menu
        .props('menuSections')[2]
        .items.find(item => item.format === 'csv');
      expect(filtered.disabled).toBe(false);
      await menu.vm.$emit('action', filtered);
      await flushPromises();

      expect(AiAgentKnowledgeAPI.exportProducts).toHaveBeenCalledWith(7, {
        format: 'csv',
        mode: 'filtered',
        ids: undefined,
        query: '',
        categoryId: 2,
      });
    });
  });

  describe('URL and agent changes (#338)', () => {
    const helix = product({ id: 1, name: 'Helix', product_type: 'simple' });
    const listed = (payload, count = payload.length) => ({
      data: {
        currency: 'IDR',
        meta: { count, current_page: 1, category_counts: {} },
        payload,
      },
    });
    const lastQuery = () =>
      AiAgentKnowledgeAPI.getProducts.mock.calls.at(-1)[1];
    // Like axios, a request whose signal aborts rejects with CanceledError; resolve() answers it later.
    const heldRequest = () => {
      const request = {};
      AiAgentKnowledgeAPI.getProducts.mockImplementationOnce(
        (_agentId, { signal }) =>
          new Promise((resolve, reject) => {
            request.signal = signal;
            request.resolve = resolve;
            signal.addEventListener('abort', () =>
              reject(
                Object.assign(new Error('canceled'), { name: 'CanceledError' })
              )
            );
          })
      );
      return request;
    };

    beforeEach(() => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(listed([]));
    });

    it('never shows the products of an agent left before its list loaded (AC6)', async () => {
      const agentFiveList = heldRequest();
      const wrapper = mountPage();
      await flushPromises();

      await wrapper.setProps({ agent: { id: 3 } });
      await flushPromises();
      agentFiveList.resolve(listed([helix]));
      await flushPromises();

      expect(agentFiveList.signal.aborted).toBe(true);
      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenLastCalledWith(3, {
        signal: expect.any(AbortSignal),
        query: '',
        page: 1,
        status: 'active',
        categoryId: undefined,
      });
      expect(wrapper.text()).not.toContain('Helix');
      expect(useAlert).not.toHaveBeenCalled();
    });

    it('keeps the status, category, search, and page in the URL, without the defaults', async () => {
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(listed([helix], 30));
      AiAgentKnowledgeAPI.getProductOptions.mockResolvedValue({
        data: { payload: [{ id: 2, kind: 'category', name: 'Oli' }] },
      });
      vi.useFakeTimers();
      const wrapper = mountPage({
        TabBar: {
          name: 'TabBar',
          props: ['tabs', 'initialActiveTab'],
          emits: ['tabChanged'],
          template: '<div />',
        },
      });
      await flushPromises();
      expect(router.replace).not.toHaveBeenCalled();

      await wrapper
        .findComponent({ name: 'TabBar' })
        .vm.$emit('tabChanged', { value: 'archived' });
      await wrapper
        .findComponent({ name: 'ProductCategoryFilter' })
        .vm.$emit('update:modelValue', 2);
      await wrapper
        .findComponent({ name: 'Input' })
        .vm.$emit('update:modelValue', ' oli ');
      vi.advanceTimersByTime(300);
      await flushPromises();
      await wrapper
        .findComponent({ name: 'PaginationFooter' })
        .vm.$emit('update:currentPage', 2);
      await flushPromises();
      vi.useRealTimers();

      expect(route.query).toEqual({
        status: 'archived',
        category: '2',
        q: 'oli',
        page: '2',
      });
    });

    it('starts from the filters of the URL, as after a refresh, back, or a shared link', async () => {
      AiAgentKnowledgeAPI.getProductOptions.mockResolvedValue({
        data: { payload: [{ id: 2, kind: 'category', name: 'Oli' }] },
      });
      AiAgentKnowledgeAPI.getProducts.mockResolvedValue(listed([helix]));
      route.query = { status: 'archived', category: '2', q: 'oli', page: '3' };
      const wrapper = mountPage();
      await flushPromises();

      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledTimes(1);
      expect(lastQuery()).toEqual({
        signal: expect.any(AbortSignal),
        query: 'oli',
        page: 3,
        status: 'archived',
        categoryId: 2,
      });
      expect(
        wrapper.findComponent({ name: 'ProductCategoryFilter' }).props()
      ).toMatchObject({ modelValue: 2 });
      expect(wrapper.findComponent({ name: 'Input' }).props('modelValue')).toBe(
        'oli'
      );
      expect(router.replace).not.toHaveBeenCalled();
    });

    it('lists all products when the URL names a category deleted since, or values it does not know', async () => {
      route.query = { status: 'deleted', category: '9', page: 'two' };
      mountPage();
      await flushPromises();

      expect(AiAgentKnowledgeAPI.getProducts).toHaveBeenCalledTimes(1);
      expect(lastQuery()).toMatchObject({
        page: 1,
        status: 'active',
        categoryId: undefined,
      });
      expect(route.query).toEqual({});
    });

    it('starts another agent from the first page of all its categories', async () => {
      route.query = { page: '2' };
      const wrapper = mountPage();
      await flushPromises();

      await wrapper.setProps({ agent: { id: 3 } });
      await flushPromises();

      expect(lastQuery()).toMatchObject({ page: 1 });
      expect(route.query).toEqual({});
    });
  });
});
