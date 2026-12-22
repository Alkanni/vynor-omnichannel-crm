import { defineComponent, nextTick, reactive, ref } from 'vue';
import { mount } from '@vue/test-utils';
import { useFiltersQuery } from '../useFiltersQuery';

const route = reactive({ name: 'bookings_index', query: {} });
const router = {
  replace: vi.fn(({ query }) => {
    route.query = query;
  }),
};

vi.mock('vue-router', () => ({
  useRoute: () => route,
  useRouter: () => router,
}));

const tab = ref('all');
const toQuery = () => (tab.value === 'all' ? {} : { tab: tab.value });

const mountPage = () =>
  mount(
    defineComponent({
      setup() {
        useFiltersQuery(toQuery);
        return () => null;
      },
    })
  );

describe('useFiltersQuery', () => {
  beforeEach(() => {
    route.name = 'bookings_index';
    route.query = {};
    tab.value = 'all';
    router.replace.mockClear();
  });

  it('leaves a URL that already describes the filters alone', () => {
    route.query = { tab: 'cancelled' };
    tab.value = 'cancelled';
    mountPage();

    expect(router.replace).not.toHaveBeenCalled();
  });

  it('drops the values the page ignored from the URL at once', () => {
    route.query = { tab: 'nonsense' };
    mountPage();

    expect(router.replace).toHaveBeenCalledWith({ query: {} });
  });

  it('writes each change of the filters to the URL', async () => {
    mountPage();

    tab.value = 'cancelled';
    await nextTick();
    expect(router.replace).toHaveBeenLastCalledWith({
      query: { tab: 'cancelled' },
    });

    tab.value = 'all';
    await nextTick();
    expect(router.replace).toHaveBeenLastCalledWith({ query: {} });
  });

  it('puts the filters back when the page is opened again without them', async () => {
    tab.value = 'cancelled';
    route.query = { tab: 'cancelled' };
    mountPage();

    route.query = {};
    await nextTick();

    expect(router.replace).toHaveBeenCalledWith({
      query: { tab: 'cancelled' },
    });
  });

  it('never writes into the URL of the page the user went to', async () => {
    tab.value = 'cancelled';
    route.query = { tab: 'cancelled' };
    mountPage();

    route.name = 'inbox_conversation';
    route.query = {};
    await nextTick();
    tab.value = 'all';
    await nextTick();

    expect(router.replace).not.toHaveBeenCalled();
  });
});
