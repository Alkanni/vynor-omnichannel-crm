import axios from 'axios';
import { flushPromises } from '@vue/test-utils';
import { createStore } from 'vuex';
import { mutations } from '../../conversations';
import conversationMetadata from '../../conversationMetadata';
import actions, {
  hasMessageFailedWithExternalError,
} from '../../conversations/actions';
import types from '../../../mutation-types';
import commonHelpers from '../../../../helper/commons';
const dataToSend = {
  page: 1,
  queryData: {
    payload: [
      {
        attribute_key: 'status',
        filter_operator: 'equal_to',
        values: ['open'],
        query_operator: null,
      },
    ],
  },
};
import { dataReceived } from './testConversationResponse';

const commit = vi.fn();
const dispatch = vi.fn();
global.axios = axios;
vi.mock('axios');

describe('#hasMessageFailedWithExternalError', () => {
  it('returns false if message is sent', () => {
    const pendingMessage = {
      status: 'sent',
      content_attributes: {},
    };
    expect(hasMessageFailedWithExternalError(pendingMessage)).toBe(false);
  });
  it('returns false if status is not failed', () => {
    const pendingMessage = {
      status: 'progress',
      content_attributes: {},
    };
    expect(hasMessageFailedWithExternalError(pendingMessage)).toBe(false);
  });

  it('returns false if status is failed but no external error', () => {
    const pendingMessage = {
      status: 'failed',
      content_attributes: {},
    };
    expect(hasMessageFailedWithExternalError(pendingMessage)).toBe(false);
  });

  it('returns true if status is failed and has external error', () => {
    const pendingMessage = {
      status: 'failed',
      content_attributes: {
        external_error: 'error',
      },
    };
    expect(hasMessageFailedWithExternalError(pendingMessage)).toBe(true);
  });
});

describe('#actions', () => {
  describe('conversation history loading', () => {
    let store;
    let conversationA;
    let conversationB;

    beforeEach(() => {
      conversationA = { id: 42, messages: [{ id: 100 }] };
      conversationB = { id: 43, messages: [{ id: 200 }] };
      store = createStore({
        state: {
          allConversations: [conversationA, conversationB],
          selectedChatId: null,
        },
        actions,
        mutations,
        modules: {
          conversationMetadata: {
            ...conversationMetadata,
            state: { records: {} },
          },
        },
      });
    });

    it('shares pending history when switching A to B to A and keeps responses in their own conversations', async () => {
      let resolveA;
      let resolveB;
      axios.get
        .mockImplementationOnce(
          () =>
            new Promise(resolve => {
              resolveA = resolve;
            })
        )
        .mockImplementationOnce(
          () =>
            new Promise(resolve => {
              resolveB = resolve;
            })
        );

      const firstA = store.dispatch('setActiveChat', { data: conversationA });
      const firstB = store.dispatch('setActiveChat', { data: conversationB });
      const secondA = store.dispatch('setActiveChat', { data: conversationA });

      expect(axios.get).toHaveBeenCalledTimes(2);
      expect(conversationA.dataFetched).toBeUndefined();

      resolveB({ data: { meta: {}, payload: [{ id: 199 }] } });
      await firstB;
      expect(store.state.selectedChatId).toBe(42);
      expect(conversationA.messages).toEqual([{ id: 100 }]);
      expect(conversationB.messages).toEqual([{ id: 199 }, { id: 200 }]);

      resolveA({ data: { meta: {}, payload: [{ id: 99 }] } });
      await Promise.all([firstA, secondA]);
      expect(conversationA.messages).toEqual([{ id: 99 }, { id: 100 }]);
      expect(conversationA.dataFetched).toBe(true);
      expect(conversationB.dataFetched).toBe(true);
    });

    it('leaves failed history unfetched and retries when the conversation is reopened', async () => {
      axios.get.mockRejectedValueOnce(new Error('Network error'));

      await store.dispatch('setActiveChat', { data: conversationA });

      expect(conversationA.dataFetched).toBeUndefined();
      expect(conversationA.historyLoadFailed).toBe(true);
      expect(conversationA.messages).toEqual([{ id: 100 }]);
      expect(conversationA.allMessagesLoaded).toBe(false);

      axios.get.mockResolvedValueOnce({
        data: { meta: {}, payload: [{ id: 99 }] },
      });
      await store.dispatch('setActiveChat', { data: conversationA });

      expect(axios.get).toHaveBeenCalledTimes(2);
      expect(conversationA.messages).toEqual([{ id: 99 }, { id: 100 }]);
      expect(conversationA.dataFetched).toBe(true);
      expect(conversationA.historyLoadFailed).toBe(false);
    });

    it.each(['before', 'after'])(
      'loads distinct %s cursors independently and allows a completed request again',
      async cursor => {
        let resolveHistory;
        const response = new Promise(resolve => {
          resolveHistory = resolve;
        });
        axios.get.mockReturnValue(response);
        const firstParams = { conversationId: 42, [cursor]: 90 };
        const secondParams = { conversationId: 42, [cursor]: 80 };

        const first = store.dispatch('fetchPreviousMessages', firstParams);
        const second = store.dispatch('fetchPreviousMessages', secondParams);
        expect(axios.get).toHaveBeenCalledTimes(2);

        resolveHistory({ data: { meta: {}, payload: [] } });
        await Promise.all([first, second]);
        await store.dispatch('fetchPreviousMessages', firstParams);
        expect(axios.get).toHaveBeenCalledTimes(3);
      }
    );
  });

  describe('#getConversation', () => {
    it('sends correct actions if API is success', async () => {
      axios.get.mockResolvedValue({
        data: {
          id: 1,
          labels: ['support'],
          meta: { sender: { id: 1, name: 'Contact 1' } },
        },
      });
      await actions.getConversation({ commit, dispatch }, 1);
      expect(commit.mock.calls).toEqual([
        [
          types.SET_ALL_CONVERSATION,
          [
            {
              id: 1,
              labels: ['support'],
              meta: { sender: { id: 1, name: 'Contact 1' } },
            },
          ],
        ],
        ['contacts/SET_CONTACT_ITEM', { id: 1, name: 'Contact 1' }],
      ]);
      expect(dispatch).toHaveBeenCalledWith(
        'conversationLabels/setConversationLabel',
        { id: 1, data: ['support'] }
      );
    });
    it('sends correct actions if API is error', async () => {
      axios.get.mockRejectedValue({ message: 'Incorrect header' });
      await actions.getConversation({ commit });
      expect(commit.mock.calls).toEqual([]);
    });
  });
  describe('#muteConversation', () => {
    it('sends correct actions if API is success', async () => {
      axios.post.mockResolvedValue(null);
      await actions.muteConversation({ commit }, 1);
      expect(commit.mock.calls).toEqual([[types.MUTE_CONVERSATION]]);
    });
    it('rethrows without mutations if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(actions.muteConversation({ commit }, 1)).rejects.toThrow(
        'Forbidden'
      );
      expect(commit.mock.calls).toEqual([]);
    });
  });

  describe('#unmuteConversation', () => {
    it('sends correct actions if API is success', async () => {
      axios.post.mockResolvedValue(null);
      await actions.unmuteConversation({ commit }, 1);
      expect(commit.mock.calls).toEqual([[types.UNMUTE_CONVERSATION]]);
    });
    it('rethrows without mutations if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(actions.unmuteConversation({ commit }, 1)).rejects.toThrow(
        'Forbidden'
      );
      expect(commit.mock.calls).toEqual([]);
    });
  });

  describe('#updateConversation', () => {
    it('sends setContact action and update_conversation mutation', () => {
      const conversation = {
        id: 1,
        messages: [],
        meta: { sender: { id: 1, name: 'john-doe' } },
        labels: ['support'],
      };
      actions.updateConversation(
        { commit, rootState: { route: { name: 'home' } }, dispatch },
        conversation
      );
      expect(commit.mock.calls).toEqual([
        [types.UPDATE_CONVERSATION, conversation],
      ]);
      expect(dispatch.mock.calls).toEqual([
        [
          'conversationLabels/setConversationLabel',
          { id: 1, data: ['support'] },
        ],
        [
          'contacts/setContact',
          {
            id: 1,
            name: 'john-doe',
          },
        ],
      ]);
    });
  });

  describe('#addConversation', () => {
    it('doesnot send mutation if conversation is from a different inbox', () => {
      const conversation = {
        id: 1,
        messages: [],
        meta: { sender: { id: 1, name: 'john-doe' } },
        inbox_id: 2,
      };
      actions.addConversation(
        {
          commit,
          rootState: { route: { name: 'home' } },
          dispatch,
          state: { currentInbox: 1, appliedFilters: [] },
        },
        conversation
      );
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([]);
    });

    it('doesnot send mutation if conversation filters are applied', () => {
      const conversation = {
        id: 1,
        messages: [],
        meta: { sender: { id: 1, name: 'john-doe' } },
        inbox_id: 1,
      };
      actions.addConversation(
        {
          commit,
          rootState: { route: { name: 'home' } },
          dispatch,
          state: { currentInbox: 1, appliedFilters: [{ id: 'random-filter' }] },
        },
        conversation
      );
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([]);
    });

    it('doesnot send mutation if the view is conversation mentions', () => {
      const conversation = {
        id: 1,
        messages: [],
        meta: { sender: { id: 1, name: 'john-doe' } },
        inbox_id: 1,
      };
      actions.addConversation(
        {
          commit,
          rootState: { route: { name: 'conversation_mentions' } },
          dispatch,
          state: { currentInbox: 1, appliedFilters: [{ id: 'random-filter' }] },
        },
        conversation
      );
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([]);
    });

    it('doesnot send mutation if the view is conversation folders', () => {
      const conversation = {
        id: 1,
        messages: [],
        meta: { sender: { id: 1, name: 'john-doe' } },
        inbox_id: 1,
      };
      actions.addConversation(
        {
          commit,
          rootState: { route: { name: 'folder_conversations' } },
          dispatch,
          state: { currentInbox: 1, appliedFilters: [{ id: 'random-filter' }] },
        },
        conversation
      );
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([]);
    });

    it('sends correct mutations', () => {
      const conversation = {
        id: 1,
        messages: [],
        meta: { sender: { id: 1, name: 'john-doe' } },
        inbox_id: 1,
      };
      actions.addConversation(
        {
          commit,
          rootState: { route: { name: 'home' } },
          dispatch,
          state: { currentInbox: 1, appliedFilters: [] },
        },
        conversation
      );
      expect(commit.mock.calls).toEqual([
        [types.ADD_CONVERSATION, conversation],
      ]);
      expect(dispatch.mock.calls).toEqual([
        [
          'contacts/setContact',
          {
            id: 1,
            name: 'john-doe',
          },
        ],
      ]);
    });

    it('sends correct mutations if inbox filter is not available', () => {
      const conversation = {
        id: 1,
        messages: [],
        meta: { sender: { id: 1, name: 'john-doe' } },
        inbox_id: 1,
      };
      actions.addConversation(
        {
          commit,
          rootState: { route: { name: 'home' } },
          dispatch,
          state: { appliedFilters: [] },
        },
        conversation
      );
      expect(commit.mock.calls).toEqual([
        [types.ADD_CONVERSATION, conversation],
      ]);
      expect(dispatch.mock.calls).toEqual([
        [
          'contacts/setContact',
          {
            id: 1,
            name: 'john-doe',
          },
        ],
      ]);
    });
  });

  describe('#addMessage', () => {
    it('sends correct mutations if message is incoming', () => {
      const message = {
        id: 1,
        message_type: 0,
        conversation_id: 1,
      };
      actions.addMessage({ commit }, message);
      expect(commit.mock.calls).toEqual([
        [types.ADD_MESSAGE, message],
        [
          types.SET_CONVERSATION_CAN_REPLY,
          { conversationId: 1, canReply: true },
        ],
        [types.ADD_CONVERSATION_ATTACHMENTS, message],
      ]);
    });
    it('sends correct mutations if message is not an incoming message', () => {
      const message = {
        id: 1,
        message_type: 1,
        conversation_id: 1,
      };
      actions.addMessage({ commit }, message);
      expect(commit.mock.calls).toEqual([[types.ADD_MESSAGE, message]]);
    });
  });

  describe('#updateMessage', () => {
    it('refreshes loaded conversations sharing the same contact inbox source after terminal contact info updates', () => {
      const localCommit = vi.fn();
      const localDispatch = vi.fn();
      const message = {
        id: 1,
        conversation_id: 10,
        status: 'sent',
        content_attributes: {
          whatsapp_contact_info: {
            type: 'request',
            state: 'identity_conflict',
          },
        },
        conversation: {
          contact_inbox: { source_id: 'IN.2081978709342942' },
        },
      };
      const state = {
        allConversations: [
          { id: 10, messages: [message] },
          {
            id: 20,
            messages: [
              {
                conversation: {
                  contact_inbox: { source_id: 'IN.2081978709342942' },
                },
              },
            ],
          },
          {
            id: 30,
            messages: [
              {
                conversation: {
                  contact_inbox: { source_id: 'IN.3109889333218546' },
                },
              },
            ],
          },
        ],
      };

      actions.updateMessage(
        {
          commit: localCommit,
          dispatch: localDispatch,
          rootGetters: {},
          state,
        },
        message
      );

      expect(localCommit.mock.calls).toEqual([[types.ADD_MESSAGE, message]]);
      expect(localDispatch.mock.calls).toEqual([
        ['getConversation', 10],
        ['getConversation', 20],
      ]);
    });
  });

  describe('#markMessagesRead', () => {
    beforeEach(() => {
      vi.useFakeTimers();
    });

    it('sends correct mutations if api is successful', async () => {
      const lastSeen = new Date().getTime() / 1000;
      axios.post.mockResolvedValue({
        data: { id: 1, agent_last_seen_at: lastSeen },
      });
      await actions.markMessagesRead({ commit }, { id: 1 });
      vi.runAllTimers();
      expect(commit).toHaveBeenCalledTimes(1);
      expect(commit.mock.calls).toEqual([
        [types.UPDATE_MESSAGE_UNREAD_COUNT, { id: 1, lastSeen }],
      ]);
    });
    it('rejects without mutations if api is unsuccessful', async () => {
      axios.post.mockRejectedValue({ message: 'Incorrect header' });
      await expect(
        actions.markMessagesRead({ commit }, { id: 1 })
      ).rejects.toEqual({ message: 'Incorrect header' });
      vi.runAllTimers();
      expect(commit.mock.calls).toEqual([]);
    });
  });

  describe('#markMessagesUnread', () => {
    it('sends correct mutations if API is successful', async () => {
      const lastSeen = new Date().getTime() / 1000;
      axios.post.mockResolvedValue({
        data: { id: 1, agent_last_seen_at: lastSeen, unread_count: 1 },
      });
      await actions.markMessagesUnread({ commit }, { id: 1 });
      vi.runAllTimers();
      expect(commit).toHaveBeenCalledTimes(1);
      expect(commit.mock.calls).toEqual([
        [
          types.UPDATE_MESSAGE_UNREAD_COUNT,
          { id: 1, lastSeen, unreadCount: 1 },
        ],
      ]);
    });
    it('sends correct mutations if API is unsuccessful', async () => {
      axios.post.mockRejectedValue({ message: 'Incorrect header' });
      await expect(
        actions.markMessagesUnread({ commit }, { id: 1 })
      ).rejects.toThrow(Error);
    });
  });

  describe('#sendEmailTranscript', () => {
    it('sends correct mutations if api is successful', async () => {
      axios.post.mockResolvedValue({});
      await actions.sendEmailTranscript(
        { commit },
        { conversationId: 1, email: 'testemail@example.com' }
      );
      expect(commit).toHaveBeenCalledTimes(0);
      expect(commit.mock.calls).toEqual([]);
    });
  });

  describe('#assignAgent', () => {
    it('sends correct mutations if assignment is successful', async () => {
      axios.post.mockResolvedValue({
        data: { id: 1, name: 'User' },
      });
      await actions.assignAgent(
        { dispatch },
        { conversationId: 1, agentId: 1, assigneeType: 'AgentBot' }
      );
      expect(dispatch).toHaveBeenCalledWith('setCurrentChatAssignee', {
        conversationId: 1,
        assignee: { id: 1, name: 'User' },
        assigneeType: 'AgentBot',
      });
    });

    it('rethrows without updating the assignee if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(
        actions.assignAgent({ dispatch }, { conversationId: 1, agentId: 1 })
      ).rejects.toThrow('Forbidden');
      expect(dispatch).not.toHaveBeenCalled();
    });
  });

  describe('#setCurrentChatAssignee', () => {
    it('sends correct mutations if assignment is successful', async () => {
      const payload = {
        conversationId: 1,
        assignee: { id: 1, name: 'User' },
        assigneeType: 'AgentBot',
      };
      await actions.setCurrentChatAssignee({ commit }, payload);
      expect(commit).toHaveBeenCalledTimes(1);
      expect(commit.mock.calls).toEqual([['ASSIGN_AGENT', payload]]);
    });
  });

  describe('#toggleStatus', () => {
    it('sends correct mutations if toggle status is successful', async () => {
      axios.post.mockResolvedValue({
        data: {
          payload: {
            conversation_id: 1,
            current_status: 'snoozed',
            snoozed_until: null,
          },
        },
      });
      await actions.toggleStatus(
        { commit },
        { conversationId: 1, status: 'snoozed' }
      );
      expect(commit).toHaveBeenCalledTimes(1);
      expect(commit.mock.calls).toEqual([
        [
          'CHANGE_CONVERSATION_STATUS',
          { conversationId: 1, status: 'snoozed', snoozedUntil: null },
        ],
      ]);
    });

    it('rethrows without changing the status if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(
        actions.toggleStatus({ commit }, { conversationId: 1, status: 'open' })
      ).rejects.toThrow('Forbidden');
      expect(commit).not.toHaveBeenCalled();
    });

    it('keeps saved custom attributes and rethrows when the status change fails', async () => {
      axios.post
        .mockResolvedValueOnce({ data: {} })
        .mockRejectedValueOnce(new Error('Forbidden'));
      await expect(
        actions.toggleStatus(
          { commit },
          {
            conversationId: 1,
            status: 'resolved',
            customAttributes: { reason: 'done' },
          }
        )
      ).rejects.toThrow('Forbidden');
      expect(commit.mock.calls).toEqual([
        [
          'UPDATE_CONVERSATION_CUSTOM_ATTRIBUTES',
          { conversationId: 1, customAttributes: { reason: 'done' } },
        ],
      ]);
    });
  });

  describe('#assignTeam', () => {
    it('sets the returned team if assignment is successful', async () => {
      axios.post.mockResolvedValue({
        data: { id: 1, name: 'Team' },
      });
      await actions.assignTeam({ dispatch }, { conversationId: 1, teamId: 1 });
      expect(dispatch).toHaveBeenCalledWith('setCurrentChatTeam', {
        team: { id: 1, name: 'Team' },
        conversationId: 1,
      });
    });

    it('rethrows without updating the team if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(
        actions.assignTeam({ dispatch }, { conversationId: 1, teamId: 1 })
      ).rejects.toThrow('Forbidden');
      expect(dispatch).not.toHaveBeenCalled();
    });
  });

  describe('#assignPriority', () => {
    it('sets the priority if API is success', async () => {
      axios.post.mockResolvedValue({ data: {} });
      await actions.assignPriority(
        { dispatch },
        { conversationId: 1, priority: 'high' }
      );
      expect(dispatch).toHaveBeenCalledWith('setCurrentChatPriority', {
        priority: 'high',
        conversationId: 1,
      });
    });

    it('rethrows without updating the priority if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(
        actions.assignPriority(
          { dispatch },
          { conversationId: 1, priority: 'high' }
        )
      ).rejects.toThrow('Forbidden');
      expect(dispatch).not.toHaveBeenCalled();
    });
  });

  describe('#setCurrentChatTeam', () => {
    it('sends correct mutations if assignment is successful', async () => {
      axios.post.mockResolvedValue({
        data: { id: 1, name: 'Team' },
      });
      await actions.setCurrentChatTeam(
        { commit },
        { team: { id: 1, name: 'Team' }, conversationId: 1 }
      );
      expect(commit).toHaveBeenCalledTimes(1);
      expect(commit.mock.calls).toEqual([
        ['ASSIGN_TEAM', { team: { id: 1, name: 'Team' }, conversationId: 1 }],
      ]);
    });
  });

  describe('#fetchFilteredConversations', () => {
    it('ignores an older open-list response after applying an all-status filter', async () => {
      let resolveOpenResponse;
      axios.get.mockReturnValue(
        new Promise(resolve => {
          resolveOpenResponse = resolve;
        })
      );
      const openRequest = actions.fetchAllConversations({
        commit,
        dispatch,
        state: { conversationFilters: { status: 'open', assigneeType: 'all' } },
      });
      const filteredResponse = {
        payload: [],
        meta: { all_count: 10757 },
      };
      axios.post.mockResolvedValue({ data: filteredResponse });

      await actions.fetchFilteredConversations(
        {
          commit,
          dispatch,
          state: {
            appliedFiltersSortBy: null,
            chatSortFilter: 'last_activity_at_desc',
          },
        },
        {
          queryData: {
            payload: [
              {
                attribute_key: 'status',
                filter_operator: 'equal_to',
                values: ['all'],
              },
            ],
          },
          page: 1,
        }
      );
      resolveOpenResponse({
        data: { data: { payload: [], meta: { all_count: 30 } } },
      });
      await openRequest;

      expect(
        dispatch.mock.calls.filter(
          ([action]) => action === 'conversationStats/set'
        )
      ).toEqual([
        [
          'conversationStats/set',
          { meta: filteredResponse.meta, request: undefined },
        ],
      ]);
    });

    it('fetches filtered conversations with a mock commit', async () => {
      axios.post.mockResolvedValue({
        data: dataReceived,
      });
      await actions.fetchFilteredConversations(
        {
          commit,
          dispatch,
          state: {
            appliedFiltersSortBy: null,
            chatSortFilter: 'last_activity_at_desc',
          },
        },
        dataToSend
      );
      expect(commit).toHaveBeenCalledTimes(4);
      expect(commit.mock.calls).toEqual([
        ['SET_LIST_LOADING_STATUS'],
        ['SET_ALL_CONVERSATION', dataReceived.payload],
        ['CLEAR_LIST_LOADING_STATUS'],
        [
          `contacts/${types.SET_CONTACTS}`,
          dataReceived.payload.map(chat => chat.meta.sender),
        ],
      ]);
      expect(axios.post).toHaveBeenCalledWith(
        '/api/v1/conversations/filter',
        dataToSend.queryData,
        expect.objectContaining({
          params: {
            page: dataToSend.page,
            sort_by: 'last_activity_at_desc',
          },
        })
      );
    });

    it('clears the loading state and rethrows if the request fails', async () => {
      axios.post.mockRejectedValue(new Error('Request failed'));
      await expect(
        actions.fetchFilteredConversations(
          {
            commit,
            dispatch,
            state: {
              appliedFiltersSortBy: null,
              chatSortFilter: 'last_activity_at_desc',
            },
          },
          dataToSend
        )
      ).rejects.toThrow('Request failed');
      expect(commit.mock.calls).toEqual([
        ['SET_LIST_LOADING_STATUS'],
        ['CLEAR_LIST_LOADING_STATUS'],
      ]);
    });
  });

  describe('#setConversationFilter', () => {
    it('commits the correct mutation and sets filter state', () => {
      const filters = [
        {
          attribute_key: 'status',
          filter_operator: 'equal_to',
          values: [{ id: 'snoozed', name: 'Snoozed' }],
          query_operator: 'and',
        },
      ];
      actions.setConversationFilters({ commit }, filters);
      expect(commit.mock.calls).toEqual([
        [types.SET_CONVERSATION_FILTERS, filters],
      ]);
    });
  });

  describe('#clearConversationFilter', () => {
    it('commits the correct mutation and clears filter state', () => {
      actions.clearConversationFilters({ commit });
      expect(commit.mock.calls).toEqual([[types.CLEAR_CONVERSATION_FILTERS]]);
    });
  });

  describe('#updateConversationLastActivity', () => {
    it('sends correct action', async () => {
      await actions.updateConversationLastActivity(
        { commit },
        { conversationId: 1, lastActivityAt: 12121212 }
      );
      expect(commit.mock.calls).toEqual([
        [
          'UPDATE_CONVERSATION_LAST_ACTIVITY',
          { conversationId: 1, lastActivityAt: 12121212 },
        ],
      ]);
    });
  });

  describe('#setChatSortFilter', () => {
    it('sends correct action', async () => {
      await actions.setChatSortFilter(
        { commit },
        { data: 'sort_on_created_at' }
      );
      expect(commit.mock.calls).toEqual([
        ['CHANGE_CHAT_SORT_FILTER', { data: 'sort_on_created_at' }],
      ]);
    });
  });
});

describe('#deleteMessage', () => {
  it('sends correct actions if API is success', async () => {
    const [conversationId, messageId] = [1, 1];
    axios.delete.mockResolvedValue({
      data: { id: 1, content: 'deleted' },
    });
    await actions.deleteMessage({ commit }, { conversationId, messageId });
    expect(commit.mock.calls).toEqual([
      [types.ADD_MESSAGE, { id: 1, content: 'deleted' }],
      [types.DELETE_CONVERSATION_ATTACHMENTS, { id: 1, content: 'deleted' }],
    ]);
  });
  it('sends no actions if API is error', async () => {
    const [conversationId, messageId] = [1, 1];
    axios.delete.mockRejectedValue({ message: 'Incorrect header' });
    await expect(
      actions.deleteMessage({ commit }, { conversationId, messageId })
    ).rejects.toThrow(Error);
    expect(commit.mock.calls).toEqual([]);
  });

  describe('#deleteConversation', () => {
    it('send correct actions if API is success', async () => {
      axios.delete.mockResolvedValue({
        data: { id: 1 },
      });
      await actions.deleteConversation({ commit, dispatch }, 1);
      expect(commit.mock.calls).toEqual([[types.DELETE_CONVERSATION, 1]]);
      expect(dispatch.mock.calls).toEqual([['conversationStats/get']]);
    });

    it('send no actions if API is error', async () => {
      axios.delete.mockRejectedValue({ message: 'Incorrect header' });
      await expect(
        actions.deleteConversation({ commit, dispatch }, 1)
      ).rejects.toThrow(Error);
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([]);
    });
  });

  describe('#updateCustomAttributes', () => {
    it('update conversation custom attributes', async () => {
      axios.post.mockResolvedValue({
        data: { custom_attributes: { order_d: '1001' } },
      });
      await actions.updateCustomAttributes(
        { commit },
        {
          conversationId: 1,
          customAttributes: { order_d: '1001' },
        }
      );
      expect(commit.mock.calls).toEqual([
        [
          types.UPDATE_CONVERSATION_CUSTOM_ATTRIBUTES,
          {
            conversationId: 1,
            customAttributes: { order_d: '1001' },
          },
        ],
      ]);
    });
  });
});

describe('#addMentions', () => {
  it('does not send mutations if the view is not mentions', () => {
    actions.addMentions(
      { commit, dispatch, rootState: { route: { name: 'home' } } },
      { id: 1 }
    );
    expect(commit.mock.calls).toEqual([]);
    expect(dispatch.mock.calls).toEqual([]);
  });

  it('send mutations if the view is mentions', () => {
    actions.addMentions(
      {
        dispatch,
        rootState: { route: { name: 'conversation_mentions' } },
      },
      { id: 1, meta: { sender: { id: 1 } } }
    );
    expect(dispatch.mock.calls).toEqual([
      ['updateConversation', { id: 1, meta: { sender: { id: 1 } } }],
    ]);
  });

  it('#syncActiveConversationMessages', async () => {
    const conversations = [
      {
        id: 1,
        messages: [
          {
            id: 1,
            content: 'Hello',
          },
        ],
        meta: { sender: { id: 1, name: 'john-doe' } },
        inbox_id: 1,
      },
    ];
    axios.get.mockResolvedValue({
      data: {
        payload: [{ id: 2, content: 'Welcome' }],
        meta: {
          agent_last_seen_at: '2023-04-20T05:22:42.990Z',
        },
      },
    });
    const localDispatch = vi.fn().mockResolvedValue();
    await actions.syncActiveConversationMessages(
      {
        commit,
        dispatch: localDispatch,
        state: {
          allConversations: conversations,
          syncConversationsMessages: {
            1: 1,
          },
        },
      },
      { conversationId: 1 }
    );
    expect(commit.mock.calls).toEqual([
      [types.SET_CHAT_MESSAGE_SYNC_FAILED, { id: 1, failed: false }],
      [
        'conversationMetadata/SET_CONVERSATION_METADATA',
        {
          id: 1,
          data: {
            agent_last_seen_at: '2023-04-20T05:22:42.990Z',
          },
        },
      ],
      [
        'SET_MISSING_MESSAGES',
        {
          id: 1,
          data: [
            { id: 1, content: 'Hello' },
            { id: 2, content: 'Welcome' },
          ],
        },
      ],
      [
        'SET_LAST_MESSAGE_ID_FOR_SYNC_CONVERSATION',
        { conversationId: 1, messageId: null },
      ],
    ]);
    expect(localDispatch).toHaveBeenCalledWith(
      'markMessagesRead',
      { id: 1 },
      { root: true }
    );
  });

  describe('#syncActiveConversationMessages failures', () => {
    const syncState = () => ({
      allConversations: [{ id: 1, messages: [{ id: 1, content: 'Hello' }] }],
      syncConversationsMessages: { 1: 1 },
    });

    it('flags the conversation and keeps the sync marker when the request fails', async () => {
      const localDispatch = vi.fn();
      axios.get.mockRejectedValue(new Error('Network error'));

      await actions.syncActiveConversationMessages(
        { commit, dispatch: localDispatch, state: syncState() },
        { conversationId: 1 }
      );

      expect(commit.mock.calls).toEqual([
        [types.SET_CHAT_MESSAGE_SYNC_FAILED, { id: 1, failed: false }],
        [types.SET_CHAT_MESSAGE_SYNC_FAILED, { id: 1, failed: true }],
      ]);
      expect(localDispatch).not.toHaveBeenCalled();
    });

    it('does not flag the sync when only the read receipt fails', async () => {
      const localDispatch = vi.fn().mockRejectedValue(new Error('read'));
      axios.get.mockResolvedValue({
        data: { payload: [{ id: 2, content: 'Welcome' }], meta: {} },
      });

      await actions.syncActiveConversationMessages(
        { commit, dispatch: localDispatch, state: syncState() },
        { conversationId: 1 }
      );
      await flushPromises();

      expect(commit).not.toHaveBeenCalledWith(
        types.SET_CHAT_MESSAGE_SYNC_FAILED,
        { id: 1, failed: true }
      );
      expect(commit).toHaveBeenCalledWith(
        types.SET_LAST_MESSAGE_ID_IN_SYNC_CONVERSATION,
        { conversationId: 1, messageId: null }
      );
    });
  });

  describe('#setConversationLastMessageId', () => {
    // Installs Array.prototype.last, as the app does at boot.
    beforeAll(() => commonHelpers());

    it('marks the last message before a disconnect', async () => {
      const messages = [{ id: 1 }, { id: 2 }];
      await actions.setConversationLastMessageId(
        { commit, state: { allConversations: [{ id: 1, messages }] } },
        { conversationId: 1 }
      );
      expect(commit.mock.calls).toEqual([
        [
          types.SET_LAST_MESSAGE_ID_IN_SYNC_CONVERSATION,
          { conversationId: 1, messageId: 2 },
        ],
      ]);
    });

    it('keeps the marker of a failed sync so the next sync still starts at the gap', async () => {
      const messages = [{ id: 1 }, { id: 2 }];
      await actions.setConversationLastMessageId(
        {
          commit,
          state: {
            allConversations: [{ id: 1, messages, messageSyncFailed: true }],
          },
        },
        { conversationId: 1 }
      );
      expect(commit).not.toHaveBeenCalled();
    });
  });

  describe('#fetchAllAttachments', () => {
    it('fetches all attachments', async () => {
      axios.get.mockResolvedValue({
        data: {
          payload: [
            {
              id: 1,
              message_id: 1,
              file_type: 'image',
              data_url: '',
              thumb_url: '',
            },
          ],
        },
      });
      await actions.fetchAllAttachments({ commit }, 1);
      expect(commit.mock.calls).toEqual([
        [
          types.SET_ALL_ATTACHMENTS,
          {
            id: 1,
            data: [
              {
                id: 1,
                message_id: 1,
                file_type: 'image',
                data_url: '',
                thumb_url: '',
              },
            ],
          },
        ],
      ]);
    });
  });

  describe('#setContextMenuChatId', () => {
    it('sets the context menu chat id', () => {
      actions.setContextMenuChatId({ commit }, 1);
      expect(commit.mock.calls).toEqual([[types.SET_CONTEXT_MENU_CHAT_ID, 1]]);
    });
  });

  describe('#setChatListFilters', () => {
    it('set chat list filters', () => {
      const filters = {
        inboxId: 1,
        assigneeType: 'me',
        status: 'open',
        sortBy: 'created_at',
        page: 1,
        labels: ['label'],
        teamId: 1,
        conversationType: 'mention',
      };
      actions.setChatListFilters({ commit }, filters);
      expect(commit.mock.calls).toEqual([
        [types.SET_CHAT_LIST_FILTERS, filters],
      ]);
    });
  });

  describe('#updateChatListFilters', () => {
    it('update chat list filters', () => {
      actions.updateChatListFilters({ commit }, { updatedWithin: 20 });
      expect(commit.mock.calls).toEqual([
        [types.UPDATE_CHAT_LIST_FILTERS, { updatedWithin: 20 }],
      ]);
    });
  });

  describe('#setActiveChat', () => {
    it('should commit SET_CHAT_DATA_FETCHED with conversation ID after fetch', async () => {
      const localCommit = vi.fn();
      const localDispatch = vi.fn().mockResolvedValue();
      const data = { id: 42, messages: [{ id: 100 }] };

      await actions.setActiveChat(
        { commit: localCommit, dispatch: localDispatch },
        { data, after: 99 }
      );

      expect(localCommit.mock.calls).toEqual([
        [types.SET_CURRENT_CHAT_WINDOW, data],
        [types.CLEAR_ALL_MESSAGES_LOADED, 42],
        [types.SET_CHAT_HISTORY_LOAD_FAILED, { id: 42, failed: false }],
        [types.SET_CHAT_DATA_FETCHED, 42],
      ]);
      expect(localDispatch).toHaveBeenCalledWith('fetchPreviousMessages', {
        after: 99,
        before: 100,
        conversationId: 42,
      });
    });

    it('flags the history as not loaded when fetchPreviousMessages fails', async () => {
      const localCommit = vi.fn();
      const localDispatch = vi.fn().mockRejectedValue(new Error('Network'));
      const data = { id: 42, messages: [{ id: 100 }] };

      await actions.setActiveChat(
        { commit: localCommit, dispatch: localDispatch },
        { data }
      );

      expect(localCommit.mock.calls).toEqual([
        [types.SET_CURRENT_CHAT_WINDOW, data],
        [types.CLEAR_ALL_MESSAGES_LOADED, 42],
        [types.SET_CHAT_HISTORY_LOAD_FAILED, { id: 42, failed: false }],
        [types.SET_CHAT_HISTORY_LOAD_FAILED, { id: 42, failed: true }],
      ]);
    });

    it('should not dispatch fetchPreviousMessages if dataFetched is already set', async () => {
      const localCommit = vi.fn();
      const localDispatch = vi.fn();
      const data = { id: 42, messages: [{ id: 100 }], dataFetched: true };

      await actions.setActiveChat(
        { commit: localCommit, dispatch: localDispatch },
        { data }
      );

      expect(localCommit.mock.calls).toEqual([
        [types.SET_CURRENT_CHAT_WINDOW, data],
      ]);
      expect(localDispatch).not.toHaveBeenCalled();
    });

    it('should commit SET_CHAT_DATA_FETCHED by ID, not mutate the data object directly (race condition fix)', async () => {
      const localCommit = vi.fn();
      const localDispatch = vi.fn().mockResolvedValue();
      const data = { id: 42, messages: [{ id: 100 }] };

      await actions.setActiveChat(
        { commit: localCommit, dispatch: localDispatch },
        { data }
      );

      // The action must NOT set dataFetched on the data object directly
      expect(data.dataFetched).toBeUndefined();

      // Instead it commits a mutation that finds the conversation by ID in the store
      expect(localCommit).toHaveBeenCalledWith(types.SET_CHAT_DATA_FETCHED, 42);
    });
  });

  describe('#getInboxCaptainAssistantById', () => {
    it('fetches inbox assistant by id', async () => {
      axios.get.mockResolvedValue({
        data: {
          id: 1,
          name: 'Assistant',
          description: 'Assistant description',
        },
      });
      await actions.getInboxCaptainAssistantById({ commit }, 1);
      expect(commit.mock.calls).toEqual([
        [
          types.SET_INBOX_CAPTAIN_ASSISTANT,
          { id: 1, name: 'Assistant', description: 'Assistant description' },
        ],
      ]);
    });
  });
});
