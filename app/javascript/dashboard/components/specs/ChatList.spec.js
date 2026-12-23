import {
  enableAutoUnmount,
  flushPromises,
  shallowMount,
} from '@vue/test-utils';
import ChatList from '../ChatList.vue';
import { useAlert } from 'dashboard/composables';

const { getters, dispatch } = await vi.hoisted(async () => {
  const { reactive } = await import('vue');
  return {
    getters: reactive({}),
    dispatch: vi.fn(() => Promise.resolve()),
  };
});

vi.mock('vuex', async importOriginal => ({
  ...(await importOriginal()),
  useStore: () => ({ dispatch, getters }),
}));
vi.mock('dashboard/composables/store.js', async () => {
  const { computed, unref } = await import('vue');
  return {
    useStore: () => ({ dispatch, getters }),
    useMapGetter: name => computed(() => getters[name]),
    useFunctionGetter: (name, ...args) =>
      computed(() => getters[name](...args.map(unref))),
  };
});
vi.mock('vue-router', () => ({ useRouter: () => ({ push: vi.fn() }) }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
  useTrack: vi.fn(),
}));
vi.mock('dashboard/composables/emitter', () => ({ useEmitter: vi.fn() }));
vi.mock('dashboard/composables/useUISettings', async () => {
  const { ref } = await import('vue');
  return { useUISettings: () => ({ uiSettings: ref({}) }) };
});
vi.mock('dashboard/composables/useConversationRoutePath', () => ({
  useConversationRoutePath: () => ({ buildConversationListPath: vi.fn() }),
}));
vi.mock('dashboard/composables/useConversationRequiredAttributes', () => ({
  useConversationRequiredAttributes: () => ({
    checkMissingAttributes: vi.fn(),
  }),
}));
vi.mock('dashboard/composables/chatlist/useBulkActions', async () => {
  const { ref } = await import('vue');
  return {
    useBulkActions: () => ({
      selectedConversations: ref([]),
      selectedInboxes: ref([]),
      selectConversation: vi.fn(),
      deSelectConversation: vi.fn(),
      selectAllConversations: vi.fn(),
      resetBulkActions: vi.fn(),
      isConversationSelected: vi.fn(),
      onAssignAgent: vi.fn(),
      onAssignLabels: vi.fn(),
      onRemoveLabels: vi.fn(),
    }),
  };
});

// The filters the store keeps for the list of the default tab: assigned, open, and by latest activity.
const MINE_FILTERS = {
  assigneeType: 'assigned',
  status: 'open',
  sortBy: 'last_activity_at_desc',
  page: 3,
};
const FOLDER = {
  id: 4,
  name: 'VIP',
  query: { payload: [{ values: ['vip'] }] },
};
const APPLIED_QUERY = { payload: [{ attribute_key: 'status' }] };

const resetGetters = () =>
  Object.assign(getters, {
    getCurrentUser: {
      id: 1,
      accounts: [{ id: 1, permissions: ['administrator'] }],
    },
    getCurrentAccountId: 1,
    getAllConversations: [],
    getChatListFilters: {},
    getFilteredConversations: [],
    getAssignedChats: () => [],
    getAllStatusChats: () => [],
    getUnAssignedChats: () => [],
    getParticipatingChats: () => [],
    getChatListLoadingStatus: false,
    getSelectedInbox: null,
    getAppliedConversationFiltersV2: [],
    getAppliedConversationFiltersQuery: [],
    getAppliedContactFilter: null,
    getConversationById: () => ({}),
    'conversationStats/getStats': {},
    'customViews/getConversationCustomViews': [],
    'customViews/getActiveConversationFolder': null,
    'customViews/getActiveFolderContactId': null,
    'agents/getAgents': [],
    'teams/getTeams': [],
    'teams/getTeam': () => ({}),
    'inboxes/getInboxes': [],
    'inboxes/getInbox': () => ({}),
    'campaigns/getAllCampaigns': [],
    'labels/getLabels': [],
    'contacts/getContact': () => ({}),
    'conversationPage/getCurrentPageFilter': () => 2,
    'conversationPage/getHasEndReached': () => false,
    'attributes/getAttributesByModel': () => [],
  });

// The list a visit left in the store: its conversations and the filters that picked them.
const leaveListInStore = (filters = MINE_FILTERS) => {
  getters.getAllConversations = [{ id: 7 }, { id: 8 }];
  getters.getChatListFilters = filters;
};

const mountList = (props = {}) =>
  shallowMount(ChatList, {
    props,
    global: { directives: { tooltip: {} } },
  });

const dispatched = action =>
  dispatch.mock.calls
    .filter(([name]) => name === action)
    .map(([, data]) => data);

describe('ChatList', () => {
  enableAutoUnmount(afterEach);

  beforeEach(() => {
    dispatch.mockClear();
    resetGetters();
  });

  it('loads the list from scratch on the first visit', async () => {
    mountList();
    await flushPromises();

    expect(dispatched('emptyAllConversations')).toHaveLength(1);
    expect(dispatched('clearConversationFilters')).toHaveLength(1);
    expect(dispatched('fetchAllConversations')).toEqual([undefined]);
  });

  it('keeps the list it left on screen and refreshes its first page in place on a return with the same filters (AC1)', async () => {
    leaveListInStore();
    mountList();
    await flushPromises();

    expect(dispatched('emptyAllConversations')).toHaveLength(0);
    expect(dispatched('clearConversationFilters')).toHaveLength(0);
    expect(dispatched('conversationPage/reset')).toHaveLength(0);
    expect(dispatched('updateChatListFilters').at(-1)).toMatchObject({
      assigneeType: 'assigned',
      page: 1,
    });
    expect(dispatched('fetchAllConversations')).toEqual([
      { replaceExisting: true },
    ]);
  });

  it('treats a reconnect refresh of the kept list as the same filters', async () => {
    leaveListInStore({ ...MINE_FILTERS, page: 1, updatedWithin: null });
    mountList();
    await flushPromises();

    expect(dispatched('fetchAllConversations')).toEqual([
      { replaceExisting: true },
    ]);
  });

  it('loads the list from scratch on a return with other filters', async () => {
    leaveListInStore({ inboxId: 2, ...MINE_FILTERS });
    mountList();
    await flushPromises();

    expect(dispatched('emptyAllConversations')).toHaveLength(1);
    expect(dispatched('fetchAllConversations')).toEqual([undefined]);
  });

  it('keeps the advanced filters applied before the user left, and refreshes their first page (AC4)', async () => {
    leaveListInStore();
    getters.getAppliedConversationFiltersV2 = [{ attributeKey: 'status' }];
    getters.getAppliedConversationFiltersQuery = APPLIED_QUERY;
    mountList();
    await flushPromises();

    expect(dispatched('clearConversationFilters')).toHaveLength(0);
    expect(dispatched('emptyAllConversations')).toHaveLength(0);
    expect(dispatched('fetchFilteredConversations')).toEqual([
      expect.objectContaining({
        queryData: APPLIED_QUERY,
        page: 1,
        replaceExisting: true,
      }),
    ]);
  });

  it('keeps the list of the folder it left and refreshes it with the folder query', async () => {
    leaveListInStore();
    getters['customViews/getConversationCustomViews'] = [FOLDER];
    getters['customViews/getActiveConversationFolder'] = FOLDER;
    mountList({ foldersId: 4 });
    await flushPromises();

    expect(dispatched('emptyAllConversations')).toHaveLength(0);
    expect(dispatched('fetchFilteredConversations')).toEqual([
      expect.objectContaining({
        queryData: FOLDER.query,
        page: 1,
        replaceExisting: true,
      }),
    ]);
  });

  it('loads the list from scratch when the store still names the folder of an earlier visit, and forgets that folder', async () => {
    leaveListInStore();
    getters['customViews/getActiveConversationFolder'] = FOLDER;
    mountList();
    await flushPromises();

    expect(dispatched('emptyAllConversations')).toHaveLength(1);
    expect(dispatched('customViews/setActiveConversationFolder')).toEqual([
      null,
    ]);
  });
  describe('context menu read state', () => {
    // The card context menu reaches these handlers through provide/inject.
    const contextMenuHandler = (wrapper, name) => wrapper.vm.$.provides[name];

    it.each([
      ['markAsRead', 'markMessagesRead', 'MARK_AS_READ_FAILED'],
      ['markAsUnread', 'markMessagesUnread', 'MARK_AS_UNREAD_FAILED'],
    ])('says so when %s is rejected', async (handler, action, alertKey) => {
      const wrapper = mountList();
      await flushPromises();
      dispatch.mockImplementation(name =>
        name === action ? Promise.reject(new Error('422')) : Promise.resolve()
      );

      await contextMenuHandler(wrapper, handler)(7);

      expect(dispatched(action)).toEqual([{ id: 7 }]);
      expect(useAlert).toHaveBeenCalledWith(
        `CONVERSATION.CARD_CONTEXT_MENU.${alertKey}`
      );
    });

    it.each(['markAsRead', 'markAsUnread'])(
      'shows no error when %s succeeds',
      async handler => {
        const wrapper = mountList();
        await flushPromises();

        await contextMenuHandler(wrapper, handler)(7);

        expect(useAlert).not.toHaveBeenCalled();
      }
    );
  });
});
