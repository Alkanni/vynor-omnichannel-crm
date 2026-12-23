import { flushPromises, shallowMount } from '@vue/test-utils';
import SearchView from '../SearchView.vue';
import SearchResultContactsList from '../SearchResultContactsList.vue';
import SearchResultConversationsList from '../SearchResultConversationsList.vue';
import SearchResultMessagesList from '../SearchResultMessagesList.vue';

const { getters, dispatch, route } = await vi.hoisted(async () => {
  const { reactive } = await import('vue');
  return {
    getters: reactive({}),
    dispatch: vi.fn(() => Promise.resolve(true)),
    route: { params: {}, query: {} },
  };
});

vi.mock('dashboard/composables/store.js', async () => {
  const { computed } = await import('vue');
  return {
    useStore: () => ({ dispatch, getters }),
    useMapGetter: name => computed(() => getters[name]),
  };
});
vi.mock('vue-router', () => ({
  useRouter: () => ({ replace: vi.fn(), push: vi.fn(), go: vi.fn() }),
  useRoute: () => route,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables', () => ({ useTrack: vi.fn() }));
vi.mock('dashboard/composables/useAccount', async () => {
  const { ref } = await import('vue');
  return { useAccount: () => ({ currentAccount: ref({ id: 1 }) }) };
});
// Contacts, conversations and messages are visible; articles need Help Center.
vi.mock('dashboard/composables/usePolicy', () => ({
  usePolicy: () => ({
    shouldShow: () => true,
    isFeatureFlagEnabled: flag => flag !== 'help_center',
  }),
}));

const flags = (hasError = false) => ({ isFetching: false, hasError });

const setSearchState = ({ contacts = [], conversations = [], failed = [] }) => {
  Object.assign(getters, {
    'conversationSearch/getContactRecords': contacts,
    'conversationSearch/getConversationRecords': conversations,
    'conversationSearch/getMessageRecords': [],
    'conversationSearch/getArticleRecords': [],
    'conversationSearch/getUIFlags': {
      isFetching: false,
      isSearchCompleted: true,
      contact: flags(failed.includes('contact')),
      conversation: flags(failed.includes('conversation')),
      message: flags(failed.includes('message')),
      article: flags(failed.includes('article')),
    },
  });
};

const mountView = async () => {
  route.query = { q: 'jane' };
  const wrapper = shallowMount(SearchView, {
    global: {
      stubs: { Policy: { template: '<div><slot /></div>' } },
      mocks: { $t: key => key },
    },
  });
  await flushPromises();
  dispatch.mockClear();
  return wrapper;
};

describe('SearchView', () => {
  it('keeps valid results and marks only the failed section', async () => {
    setSearchState({
      contacts: [{ id: 1, name: 'Jane' }],
      failed: ['message'],
    });
    const wrapper = await mountView();

    const contacts = wrapper.findComponent(SearchResultContactsList);
    const messages = wrapper.findComponent(SearchResultMessagesList);
    expect(contacts.props('contacts')).toHaveLength(1);
    expect(contacts.props('hasError')).toBe(false);
    expect(messages.props('hasError')).toBe(true);
    expect(wrapper.text()).not.toContain('SEARCH.ERROR_STATE_FULL');
  });

  it('shows the sections, not "no results", when nothing was found but one type failed', async () => {
    setSearchState({ failed: ['conversation'] });
    const wrapper = await mountView();

    expect(
      wrapper.findComponent(SearchResultConversationsList).props('hasError')
    ).toBe(true);
    expect(wrapper.text()).not.toContain('SEARCH.EMPTY_STATE_FULL');
  });

  it('says the search failed, not that nothing was found, when every search fails', async () => {
    setSearchState({ failed: ['contact', 'conversation', 'message'] });
    const wrapper = await mountView();

    expect(wrapper.text()).toContain('SEARCH.ERROR_STATE_FULL');
    expect(wrapper.text()).not.toContain('SEARCH.EMPTY_STATE_FULL');
    expect(wrapper.findComponent(SearchResultContactsList).exists()).toBe(
      false
    );

    await wrapper.find('[label="SEARCH.RETRY"]').trigger('click');
    expect(dispatch).toHaveBeenCalledWith('conversationSearch/fullSearch', {
      q: 'jane',
      page: 1,
    });
  });

  it('still says nothing was found when every search succeeds empty', async () => {
    setSearchState({});
    const wrapper = await mountView();

    expect(wrapper.text()).toContain('SEARCH.EMPTY_STATE_FULL');
    expect(wrapper.text()).not.toContain('SEARCH.ERROR_STATE_FULL');
  });

  it('retries the first page of a failed section', async () => {
    setSearchState({ contacts: [{ id: 1 }], failed: ['message'] });
    const wrapper = await mountView();

    wrapper.findComponent(SearchResultMessagesList).vm.$emit('retry');
    await flushPromises();

    expect(dispatch).toHaveBeenCalledWith('conversationSearch/messageSearch', {
      q: 'jane',
      page: 1,
    });
  });

  it('retries the next page of a section whose "load more" failed', async () => {
    setSearchState({ contacts: [{ id: 1 }], failed: ['contact'] });
    const wrapper = await mountView();

    wrapper.findComponent(SearchResultContactsList).vm.$emit('retry');
    await flushPromises();

    expect(dispatch).toHaveBeenCalledWith('conversationSearch/contactSearch', {
      q: 'jane',
      page: 2,
    });
  });
});
