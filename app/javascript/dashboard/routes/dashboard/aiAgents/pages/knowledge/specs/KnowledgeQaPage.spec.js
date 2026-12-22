import { flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import { createMemoryHistory, createRouter } from 'vue-router';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import KnowledgeQaPage from '../KnowledgeQaPage.vue';

vi.mock('dashboard/api/aiAgentKnowledge', () => ({
  default: {
    getSources: vi.fn(),
    createSource: vi.fn(),
    updateSource: vi.fn(),
    deleteSource: vi.fn(),
  },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

const i18n = createI18n({
  legacy: false,
  locale: 'en',
  missingWarn: false,
  fallbackWarn: false,
  messages: {
    en: {
      AI_AGENTS: {
        KNOWLEDGE: { QA: { TOTAL: '{count} Q&A', FOUND: '{count} Q&A found' } },
      },
    },
  },
});

let textAreaMounts;
const fieldStub = tag => ({
  props: ['modelValue'],
  emits: ['update:modelValue'],
  template: `<${tag} :value="modelValue" @input="$emit('update:modelValue', $event.target.value)" />`,
});

const stubs = {
  Button: {
    name: 'Button',
    props: ['label', 'disabled'],
    emits: ['click'],
    template:
      '<button :disabled="disabled" @click="$emit(\'click\')">{{ label }}</button>',
  },
  Icon: true,
  Spinner: true,
  SourceIndexStatus: true,
  Input: { name: 'Input', ...fieldStub('input') },
  // Counts mounts: each TextArea measures its height once it mounts (auto-height).
  TextArea: {
    name: 'TextArea',
    ...fieldStub('textarea'),
    mounted() {
      textAreaMounts += 1;
    },
  },
  PaginationFooter: {
    name: 'PaginationFooter',
    props: ['currentPage', 'totalItems', 'itemsPerPage'],
    emits: ['update:currentPage'],
    template: '<nav />',
  },
  ConfirmDeleteDialog: {
    name: 'ConfirmDeleteDialog',
    emits: ['confirm'],
    template: '<div />',
    methods: { open() {}, close() {} },
  },
  // Like Dialog, closing emits close, also after confirm.
  Dialog: {
    name: 'Dialog',
    emits: ['confirm', 'close'],
    data: () => ({ isOpen: false }),
    template: '<div />',
    methods: {
      open() {
        this.isOpen = true;
      },
      close() {
        this.isOpen = false;
        this.$emit('close');
      },
    },
  },
};

const qa = id => ({
  id,
  title: `Pertanyaan ${id}`,
  content: `Jawaban ${id}`,
  index: null,
});
// count Q&A, newest first, from id down.
const qaFrom = (id, count) =>
  Array.from({ length: count }, (_, index) => qa(id - index));

// Each list request waits until the spec answers it; an aborted one rejects, as axios does.
let requests;
const answer = (request, payload, count = payload.length) =>
  request.resolve({
    data: { payload, meta: { count, current_page: request.page } },
  });

const mountPage = async () => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      {
        path: '/agents/:agentId/qa',
        name: 'qa',
        component: KnowledgeQaPage,
        props: route => ({ agent: { id: Number(route.params.agentId) } }),
      },
      {
        path: '/agents/:agentId/text',
        name: 'text',
        component: { template: '<p />' },
      },
    ],
  });
  router.push('/agents/7/qa');
  await router.isReady();
  const wrapper = mount(
    { template: '<router-view />' },
    {
      global: {
        plugins: [router, i18n],
        directives: { tooltip: {} },
        stubs,
      },
    }
  );
  return { wrapper, router };
};

const countOf = wrapper => wrapper.find('[data-testid="qa-count"]').text();
const footerOf = wrapper => wrapper.findComponent({ name: 'PaginationFooter' });
const discardDialogOf = wrapper => wrapper.findComponent({ name: 'Dialog' });
const questions = wrapper =>
  wrapper
    .findAll('article')
    .map(article => article.findAll('textarea')[0].element.value);
const buttonLabelled = (wrapper, label) =>
  wrapper.findAll('button').find(button => button.text() === label);

const search = async (wrapper, query) => {
  await wrapper.findComponent({ name: 'Input' }).find('input').setValue(query);
  vi.advanceTimersByTime(300);
  await flushPromises();
};

describe('KnowledgeQaPage', () => {
  beforeEach(() => {
    requests = [];
    textAreaMounts = 0;
    AiAgentKnowledgeAPI.getSources.mockImplementation(
      (agentId, sourceType, { query, page, signal }) =>
        new Promise((resolve, reject) => {
          requests.push({ agentId, sourceType, query, page, resolve });
          signal.addEventListener('abort', () =>
            reject(
              Object.assign(new Error('canceled'), { name: 'CanceledError' })
            )
          );
        })
    );
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('renders only one page of thousands of Q&A, and the pagination footer moves between pages (AC2)', async () => {
    const { wrapper } = await mountPage();
    expect(requests).toMatchObject([
      { agentId: 7, sourceType: 'qa', query: '', page: 1 },
    ]);

    answer(requests[0], qaFrom(1544, 25), 1544);
    await flushPromises();

    expect(wrapper.findAll('article')).toHaveLength(25);
    expect(wrapper.findAll('textarea')).toHaveLength(50);
    expect(countOf(wrapper)).toBe('1,544 Q&A');
    expect(footerOf(wrapper).props()).toEqual({
      currentPage: 1,
      totalItems: 1544,
      itemsPerPage: 25,
    });

    footerOf(wrapper).vm.$emit('update:currentPage', 2);
    await flushPromises();
    expect(requests[1]).toMatchObject({ query: '', page: 2 });

    answer(requests[1], qaFrom(1519, 25), 1544);
    await flushPromises();
    expect(questions(wrapper)[0]).toBe('Pertanyaan 1519');
    expect(footerOf(wrapper).props('currentPage')).toBe(2);
  });

  it('mounts the fields of each page once, never the page before it again while the next one arrives', async () => {
    const { wrapper } = await mountPage();
    answer(requests[0], qaFrom(1544, 25), 1544);
    await flushPromises();
    expect(textAreaMounts).toBe(50);

    footerOf(wrapper).vm.$emit('update:currentPage', 2);
    await flushPromises();
    answer(requests[1], qaFrom(1519, 25), 1544);
    await flushPromises();

    expect(textAreaMounts).toBe(100);
  });

  it('searches every page from the first one, and a late search never replaces a newer one (AC3)', async () => {
    vi.useFakeTimers();
    const { wrapper } = await mountPage();
    answer(requests[0], qaFrom(60, 25), 60);
    await flushPromises();
    footerOf(wrapper).vm.$emit('update:currentPage', 2);
    await flushPromises();
    answer(requests[1], qaFrom(35, 25), 60);
    await flushPromises();

    await search(wrapper, 'cuci');
    expect(requests[2]).toMatchObject({ query: 'cuci', page: 1 });
    await search(wrapper, ' cuci mobil ');
    expect(requests[3]).toMatchObject({ query: 'cuci mobil', page: 1 });

    answer(requests[3], [qa(5)]);
    answer(requests[2], [qa(9), qa(8)]);
    await flushPromises();

    expect(questions(wrapper)).toEqual(['Pertanyaan 5']);
    expect(countOf(wrapper)).toBe('1 Q&A found');
    expect(footerOf(wrapper).exists()).toBe(false);

    await search(wrapper, 'tidak ada');
    answer(requests[4], []);
    await flushPromises();
    expect(wrapper.text()).toContain('AI_AGENTS.KNOWLEDGE.QA.NO_RESULTS');
  });

  it('never shows the Q&A of another AI agent that arrive late (AC6)', async () => {
    const { wrapper, router } = await mountPage();

    await router.push('/agents/8/qa');
    await flushPromises();
    expect(requests[1]).toMatchObject({ agentId: 8, page: 1 });

    answer(requests[1], [qa(80)]);
    answer(requests[0], [qa(70)]);
    await flushPromises();

    expect(questions(wrapper)).toEqual(['Pertanyaan 80']);
  });

  it('keeps unsaved changes when staff cancel moving to another page, a search, or another tab (AC5)', async () => {
    vi.useFakeTimers();
    const { wrapper, router } = await mountPage();
    answer(requests[0], qaFrom(60, 25), 60);
    await flushPromises();
    await wrapper.find('textarea').setValue('Diubah');

    footerOf(wrapper).vm.$emit('update:currentPage', 2);
    await flushPromises();
    expect(discardDialogOf(wrapper).vm.isOpen).toBe(true);
    discardDialogOf(wrapper).vm.close();
    await flushPromises();

    await search(wrapper, 'cuci');
    expect(discardDialogOf(wrapper).vm.isOpen).toBe(true);
    discardDialogOf(wrapper).vm.close();
    await flushPromises();
    expect(wrapper.find('input').element.value).toBe('');

    router.push('/agents/7/text');
    await flushPromises();
    expect(discardDialogOf(wrapper).vm.isOpen).toBe(true);
    discardDialogOf(wrapper).vm.close();
    await flushPromises();

    expect(router.currentRoute.value.name).toBe('qa');
    expect(requests).toHaveLength(1);
    expect(questions(wrapper)[0]).toBe('Diubah');
  });

  it('discards unsaved changes, a new Q&A among them, once staff confirm (AC5)', async () => {
    const { wrapper, router } = await mountPage();
    answer(requests[0], qaFrom(60, 25), 60);
    await flushPromises();
    await buttonLabelled(wrapper, 'AI_AGENTS.KNOWLEDGE.QA.ADD').trigger(
      'click'
    );

    footerOf(wrapper).vm.$emit('update:currentPage', 2);
    await flushPromises();
    discardDialogOf(wrapper).vm.$emit('confirm');
    await flushPromises();
    expect(requests[1]).toMatchObject({ page: 2 });
    answer(requests[1], qaFrom(35, 25), 60);
    await flushPromises();
    expect(questions(wrapper)[0]).toBe('Pertanyaan 35');

    await wrapper.find('textarea').setValue('Diubah');
    router.push('/agents/7/text');
    await flushPromises();
    discardDialogOf(wrapper).vm.$emit('confirm');
    await flushPromises();
    expect(router.currentRoute.value.name).toBe('text');
  });

  it('adds a Q&A at the top, saves it, and deletes a Q&A, keeping the total and the knowledge stats current (AC4)', async () => {
    AiAgentKnowledgeAPI.createSource.mockResolvedValue({ data: qa(61) });
    AiAgentKnowledgeAPI.deleteSource.mockResolvedValue({});
    const { wrapper } = await mountPage();
    answer(requests[0], qaFrom(60, 25), 60);
    await flushPromises();
    const page = wrapper.findComponent(KnowledgeQaPage);

    await buttonLabelled(wrapper, 'AI_AGENTS.KNOWLEDGE.QA.ADD').trigger(
      'click'
    );
    const [question, answerField] = wrapper.find('article').findAll('textarea');
    await question.setValue('Pertanyaan 61');
    await answerField.setValue('Jawaban 61');
    await buttonLabelled(wrapper, 'AI_AGENTS.KNOWLEDGE.QA.SAVE').trigger(
      'click'
    );
    await flushPromises();

    expect(AiAgentKnowledgeAPI.createSource).toHaveBeenCalledWith(7, {
      title: 'Pertanyaan 61',
      content: 'Jawaban 61',
      source_type: 'qa',
    });
    expect(questions(wrapper).slice(0, 2)).toEqual([
      'Pertanyaan 61',
      'Pertanyaan 60',
    ]);
    expect(footerOf(wrapper).props('totalItems')).toBe(61);
    expect(countOf(wrapper)).toBe('61 Q&A');

    await wrapper
      .findAll('button[aria-label="AI_AGENTS.KNOWLEDGE.QA.DELETE"]')[1]
      .trigger('click');
    wrapper.findComponent({ name: 'ConfirmDeleteDialog' }).vm.$emit('confirm');
    await flushPromises();

    expect(AiAgentKnowledgeAPI.deleteSource).toHaveBeenCalledWith(7, 60);
    expect(questions(wrapper)).not.toContain('Pertanyaan 60');
    expect(footerOf(wrapper).props('totalItems')).toBe(60);
    expect(page.emitted('knowledgeChanged')).toHaveLength(2);
    expect(requests).toHaveLength(1);
  });

  it('shows the page before once the last Q&A of the last page is deleted', async () => {
    AiAgentKnowledgeAPI.deleteSource.mockResolvedValue({});
    const { wrapper } = await mountPage();
    answer(requests[0], qaFrom(26, 25), 26);
    await flushPromises();
    footerOf(wrapper).vm.$emit('update:currentPage', 2);
    await flushPromises();
    answer(requests[1], [qa(1)], 26);
    await flushPromises();

    await wrapper
      .find('button[aria-label="AI_AGENTS.KNOWLEDGE.QA.DELETE"]')
      .trigger('click');
    wrapper.findComponent({ name: 'ConfirmDeleteDialog' }).vm.$emit('confirm');
    await flushPromises();

    expect(requests[2]).toMatchObject({ page: 1 });
  });
});
