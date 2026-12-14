import { flushPromises, mount } from '@vue/test-utils';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import ProductImportDialog from '../ProductImportDialog.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: {
    getProductImportTemplate: vi.fn(),
    previewProductImport: vi.fn(),
    getProductImport: vi.fn(),
    confirmProductImport: vi.fn(),
    cancelProductImport: vi.fn(),
  },
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values = {}) => [key, ...Object.values(values)].join(' '),
    locale: { value: 'en' },
  }),
}));

const rows = [
  {
    row: 2,
    status: 'create',
    group: 0,
    values: { product_type: 'simple', sku: 'FLT-1', name: 'Filter' },
    errors: [],
    changes: [{ field: 'price', from: null, to: 85000 }],
  },
  {
    row: 3,
    status: 'invalid',
    group: 1,
    values: { product_type: 'variant', sku: 'OLI-1', parent_sku: 'SHELL-1' },
    errors: [{ field: 'price', message: "Can't be blank" }],
    changes: [],
  },
  {
    row: 4,
    status: 'skipped',
    group: 1,
    values: { product_type: 'variable', sku: 'SHELL-1', name: 'Shell' },
    errors: [],
    changes: [],
  },
];
const preview = {
  id: 5,
  filename: 'products.xlsx',
  status: 'previewed',
  summary: { rows: 3, groups: 2 },
  rows,
  groups: [
    {
      key: 'FLT-1',
      rows: [0],
      status: 'valid',
      new_options: [{ kind: 'brand', name: 'Toyota' }],
    },
    { key: 'SHELL-1', rows: [1, 2], status: 'invalid', new_options: [] },
  ],
};
const close = vi.fn();

const mountDialog = async () => {
  const wrapper = mount(ProductImportDialog, {
    props: { agentId: 7, currency: 'IDR' },
    global: {
      stubs: {
        Dialog: {
          name: 'Dialog',
          props: [
            'description',
            'showConfirmButton',
            'disableConfirmButton',
            'cancelButtonLabel',
          ],
          emits: ['confirm', 'close'],
          template: '<div><slot /></div>',
          methods: { open: vi.fn(), close },
        },
      },
    },
  });
  wrapper.vm.open();
  await flushPromises();
  return wrapper;
};
const dialogOf = wrapper => wrapper.findComponent({ name: 'Dialog' });
const upload = async wrapper => {
  const input = wrapper.find('[data-testid="file-input"]');
  const file = new File(['x'], 'products.xlsx');
  Object.defineProperty(input.element, 'files', { value: [file] });
  await input.trigger('change');
  await flushPromises();
  return file;
};
const rowTexts = wrapper =>
  wrapper.findAll('[data-testid="import-row"]').map(row => row.text());

describe('ProductImportDialog', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    AiAgentKnowledgeAPI.cancelProductImport.mockResolvedValue({});
  });

  it('downloads a template', async () => {
    AiAgentKnowledgeAPI.getProductImportTemplate.mockResolvedValue({
      data: new Blob(['x']),
    });
    URL.createObjectURL = vi.fn(() => 'blob:template');
    URL.revokeObjectURL = vi.fn();
    const wrapper = await mountDialog();

    await wrapper.find('[data-testid="template-csv"]').trigger('click');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getProductImportTemplate).toHaveBeenCalledWith(
      7,
      'csv'
    );
    expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:template');
  });

  it('previews an uploaded file with the status, errors, and changes of each row (AC5)', async () => {
    AiAgentKnowledgeAPI.previewProductImport.mockResolvedValue({
      data: preview,
    });
    const wrapper = await mountDialog();

    const file = await upload(wrapper);

    expect(AiAgentKnowledgeAPI.previewProductImport).toHaveBeenCalledWith(
      7,
      file
    );
    expect(wrapper.find('[data-testid="import-summary"]').text()).toBe(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.SUMMARY products.xlsx 3 2'
    );
    expect(wrapper.find('[data-testid="new-options"]').text()).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND: Toyota'
    );
    expect(rowTexts(wrapper)[0]).toContain('FLT-1');
    expect(rowTexts(wrapper)[0]).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FIELD_VALUE AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE'
    );
    expect(rowTexts(wrapper)[1]).toContain("Can't be blank");
    expect(rowTexts(wrapper)[2]).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.SKIPPED_NOTE'
    );
    expect(dialogOf(wrapper).props()).toMatchObject({
      showConfirmButton: true,
      disableConfirmButton: false,
    });

    const filters = wrapper.findAll('[data-testid="import-filter"]');
    // Filters are not submit buttons of the form of the dialog, which would confirm the import.
    expect(filters.map(filter => filter.attributes('type'))).toEqual(
      filters.map(() => 'button')
    );
    await filters[filters.length - 1].trigger('click');
    expect(rowTexts(wrapper)).toHaveLength(1);
  });

  it('shows why a file is refused and keeps the upload open (AC1)', async () => {
    AiAgentKnowledgeAPI.previewProductImport.mockRejectedValue({
      response: { data: { message: 'The file is empty' } },
    });
    const wrapper = await mountDialog();

    await upload(wrapper);

    expect(wrapper.find('[data-testid="import-error"]').text()).toBe(
      'The file is empty'
    );
    expect(wrapper.find('[data-testid="choose-file"]').exists()).toBe(true);
  });

  it('disables the confirmation of a file that changes nothing', async () => {
    AiAgentKnowledgeAPI.previewProductImport.mockResolvedValue({
      data: {
        ...preview,
        groups: preview.groups.map(group => ({ ...group, status: 'invalid' })),
      },
    });
    const wrapper = await mountDialog();

    await upload(wrapper);

    expect(dialogOf(wrapper).props('disableConfirmButton')).toBe(true);
    expect(wrapper.find('[data-testid="no-changes"]').exists()).toBe(true);
  });

  it('cancels the preview when the dialog closes (AC5)', async () => {
    AiAgentKnowledgeAPI.previewProductImport.mockResolvedValue({
      data: preview,
    });
    const wrapper = await mountDialog();
    await upload(wrapper);

    await dialogOf(wrapper).vm.$emit('close');

    expect(AiAgentKnowledgeAPI.cancelProductImport).toHaveBeenCalledWith(7, 5);
    expect(wrapper.find('[data-testid="choose-file"]').exists()).toBe(true);
  });

  it('confirms the import, polls it until saved, then shows the result of each row', async () => {
    vi.useFakeTimers();
    AiAgentKnowledgeAPI.previewProductImport.mockResolvedValue({
      data: preview,
    });
    AiAgentKnowledgeAPI.confirmProductImport.mockResolvedValue({
      data: { ...preview, status: 'queued' },
    });
    AiAgentKnowledgeAPI.getProductImport
      .mockResolvedValueOnce({ data: { ...preview, status: 'processing' } })
      .mockResolvedValueOnce({
        data: {
          ...preview,
          status: 'completed',
          rows: rows.map(row => ({
            ...row,
            result: row.status === 'create' ? 'created' : row.status,
          })),
        },
      });
    const wrapper = await mountDialog();
    await upload(wrapper);

    await dialogOf(wrapper).vm.$emit('confirm');
    await flushPromises();
    expect(AiAgentKnowledgeAPI.confirmProductImport).toHaveBeenCalledWith(7, 5);
    expect(dialogOf(wrapper).props('showConfirmButton')).toBe(false);

    await vi.advanceTimersByTimeAsync(2000);
    expect(wrapper.emitted('imported')).toBeUndefined();
    await vi.advanceTimersByTimeAsync(2000);
    await flushPromises();

    expect(AiAgentKnowledgeAPI.getProductImport).toHaveBeenCalledTimes(2);
    expect(wrapper.emitted('imported')).toHaveLength(1);
    expect(rowTexts(wrapper)[0]).toContain(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.CREATED'
    );
    await dialogOf(wrapper).vm.$emit('close');
    expect(AiAgentKnowledgeAPI.cancelProductImport).not.toHaveBeenCalled();
    vi.useRealTimers();
  });
});
