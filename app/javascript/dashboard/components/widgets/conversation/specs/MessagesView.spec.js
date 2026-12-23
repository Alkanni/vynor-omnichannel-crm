import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import { useAlert } from 'dashboard/composables';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import MessagesView from '../MessagesView.vue';

vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/composables/useLabelSuggestions', () => ({
  useLabelSuggestions: () => ({
    captainTasksEnabled: false,
    isLabelSuggestionFeatureEnabled: false,
    getLabelSuggestions: vi.fn(),
  }),
}));
vi.mock('dashboard/composables/useContactConversationNavigation', () => ({
  useContactConversationNavigation: () => ({
    olderConversation: null,
    newerConversation: null,
    buildConversationPath: vi.fn(),
  }),
}));

const mountView = chat => {
  const getters = reactive({
    getSelectedChat: chat,
    getCurrentUserID: 1,
    getAllMessagesLoaded: false,
    getCurrentAccountId: 1,
    'globalConfig/isMetaMessageSendingDisabled': false,
    'inboxes/getInbox': () => ({ channel_type: 'Channel::Api' }),
    'inboxes/getInstagramInboxByInstagramId': () => null,
    'conversationTypingStatus/getUserList': () => [],
  });
  const dispatch = vi.fn().mockResolvedValue();
  const wrapper = mount(MessagesView, {
    global: {
      mocks: { $store: { getters, dispatch }, $t: key => key, $route: {} },
      stubs: {
        // Renders the slot that holds the history spinner.
        MessageList: {
          template: '<ul><slot name="beforeAll" /></ul>',
        },
        ReplyBox: true,
        ResizableEditorWrapper: true,
        ContactConversationLink: true,
        ReferralBubble: true,
        ConversationLabelSuggestion: true,
      },
    },
  });
  return { wrapper, dispatch, getters };
};

const conversation = (attributes = {}) =>
  reactive({
    id: 7,
    inbox_id: 1,
    can_reply: true,
    messages: [{ id: 50 }],
    dataFetched: true,
    ...attributes,
  });

const dispatched = (dispatch, action) =>
  dispatch.mock.calls.filter(([name]) => name === action);

describe('MessagesView', () => {
  describe('loading earlier messages on scroll', () => {
    it('says so once when the load fails and retries after the agent scrolls back up', async () => {
      const { wrapper, dispatch } = mountView(conversation());
      dispatch.mockRejectedValue(new Error('Network'));

      await wrapper.vm.handleScroll({ target: { scrollTop: 40 } });
      await flushPromises();
      await wrapper.vm.handleScroll({ target: { scrollTop: 10 } });
      await flushPromises();

      expect(dispatched(dispatch, 'fetchPreviousMessages')).toHaveLength(1);
      expect(useAlert).toHaveBeenCalledTimes(1);
      expect(useAlert).toHaveBeenCalledWith(
        'CONVERSATION.LOAD_PREVIOUS_MESSAGES_FAILED'
      );

      dispatch.mockResolvedValue();
      await wrapper.vm.handleScroll({ target: { scrollTop: 300 } });
      await wrapper.vm.handleScroll({ target: { scrollTop: 20 } });
      await flushPromises();

      expect(dispatched(dispatch, 'fetchPreviousMessages')).toEqual([
        ['fetchPreviousMessages', { conversationId: 7, before: 50 }],
        ['fetchPreviousMessages', { conversationId: 7, before: 50 }],
      ]);
      expect(useAlert).toHaveBeenCalledTimes(1);
    });
  });

  describe('messages that could not be loaded', () => {
    it('shows no banner while the history is complete', () => {
      const { wrapper } = mountView(conversation());

      expect(wrapper.text()).not.toContain('CONVERSATION.HISTORY_LOAD_FAILED');
    });

    it('replaces the endless spinner with a reload banner when the history failed to load', async () => {
      const chat = conversation({
        dataFetched: undefined,
        historyLoadFailed: true,
      });
      const { wrapper, dispatch } = mountView(chat);
      // mounted() ends the scroll-load state; let that render first.
      await flushPromises();

      expect(wrapper.findComponent(Spinner).exists()).toBe(false);
      expect(wrapper.text()).toContain('CONVERSATION.HISTORY_LOAD_FAILED');

      await wrapper.find('button').trigger('click');
      await flushPromises();

      expect(dispatch.mock.calls).toContainEqual([
        'setActiveChat',
        { data: chat },
      ]);
      expect(
        dispatched(dispatch, 'syncActiveConversationMessages')
      ).toHaveLength(0);
    });

    it('shows the spinner while the history is still loading', async () => {
      const { wrapper } = mountView(conversation({ dataFetched: undefined }));
      await flushPromises();

      expect(wrapper.findComponent(Spinner).exists()).toBe(true);
    });

    it('syncs the missed messages again when a reconnect sync failed', async () => {
      const { wrapper, dispatch } = mountView(
        conversation({ messageSyncFailed: true })
      );

      expect(wrapper.text()).toContain('CONVERSATION.HISTORY_LOAD_FAILED');
      await wrapper.find('button').trigger('click');
      await flushPromises();

      expect(dispatched(dispatch, 'syncActiveConversationMessages')).toEqual([
        ['syncActiveConversationMessages', { conversationId: 7 }],
      ]);
      expect(dispatched(dispatch, 'setActiveChat')).toHaveLength(0);
    });
  });
});
