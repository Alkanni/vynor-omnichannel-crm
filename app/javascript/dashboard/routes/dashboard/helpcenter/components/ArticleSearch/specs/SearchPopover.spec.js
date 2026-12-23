import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import ArticlesAPI from 'dashboard/api/helpCenter/articles';
import SearchPopover from '../SearchPopover.vue';
import SearchResultItem from '../ArticleSearchResultItem.vue';

vi.mock('dashboard/api/helpCenter/articles', () => ({
  default: { searchArticles: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/helper/portalHelper', () => ({
  buildPortalArticleURL: () =>
    'https://help.example.com/articles/refund-policy',
}));

const article = {
  id: 3,
  title: 'Refund policy',
  content: 'Refunds within 30 days',
  slug: 'refund-policy',
  category: { name: 'Billing', locale: 'en' },
};

const mountPopover = () =>
  mount(SearchPopover, {
    props: { selectedPortalSlug: 'help' },
    global: {
      plugins: [
        createStore({
          modules: {
            portals: {
              namespaced: true,
              getters: { portalBySlug: () => () => ({ custom_domain: '' }) },
            },
          },
        }),
      ],
      mocks: { $t: key => key },
      directives: { onClickaway: {} },
      stubs: { SearchHeader: true, ArticleView: true, SearchResultItem: true },
    },
  });

describe('ArticleSearchPopover', () => {
  it('shows a load error with a retry instead of "no articles"', async () => {
    ArticlesAPI.searchArticles.mockRejectedValueOnce(new Error('Network'));
    const wrapper = mountPopover();
    await flushPromises();

    expect(wrapper.text()).toContain(
      'HELP_CENTER.ARTICLE_SEARCH_RESULT.LOAD_ERROR'
    );
    expect(wrapper.text()).not.toContain(
      'HELP_CENTER.ARTICLE_SEARCH_RESULT.NO_RESULT'
    );

    ArticlesAPI.searchArticles.mockResolvedValueOnce({
      data: { payload: [article] },
    });
    await wrapper.find('button').trigger('click');
    await flushPromises();

    expect(ArticlesAPI.searchArticles).toHaveBeenCalledTimes(2);
    expect(wrapper.text()).not.toContain(
      'HELP_CENTER.ARTICLE_SEARCH_RESULT.LOAD_ERROR'
    );
    expect(wrapper.findComponent(SearchResultItem).exists()).toBe(true);
  });
});
