import { flushPromises, shallowMount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import ConversationWrap from '../ConversationWrap.vue';

vi.mock('widget/composables/useDarkMode', () => ({
  useDarkMode: () => ({ darkMode: 'light' }),
}));

const fetchOldConversations = vi.fn();

const mountWrap = () =>
  shallowMount(ConversationWrap, {
    global: {
      plugins: [
        createStore({
          modules: {
            conversation: {
              namespaced: true,
              getters: {
                getEarliestMessage: () => ({ id: 40 }),
                getLastMessage: () => ({ id: 60 }),
                getAllMessagesLoaded: () => false,
                getIsFetchingList: () => false,
                getConversationSize: () => 20,
                getIsAgentTyping: () => false,
              },
              actions: { fetchOldConversations },
            },
            conversationAttributes: {
              namespaced: true,
              getters: { getConversationParams: () => ({}) },
            },
          },
        }),
      ],
      mocks: { $t: key => key },
    },
  });

const scrollTo = async (wrapper, scrollTop) => {
  wrapper.element.scrollTop = scrollTop;
  wrapper.vm.handleScroll();
  await flushPromises();
};

describe('ConversationWrap', () => {
  let alert;

  beforeEach(() => {
    alert = vi.fn();
    emitter.on(BUS_EVENTS.SHOW_ALERT, alert);
  });

  afterEach(() => {
    emitter.off(BUS_EVENTS.SHOW_ALERT, alert);
  });

  it('tells the visitor once when earlier messages fail to load, and retries after scrolling back up', async () => {
    fetchOldConversations.mockRejectedValue(new Error('Network'));
    const wrapper = mountWrap();

    await scrollTo(wrapper, 40);
    await scrollTo(wrapper, 10);

    expect(fetchOldConversations).toHaveBeenCalledTimes(1);
    expect(fetchOldConversations.mock.calls[0][1]).toEqual({ before: 40 });
    expect(alert).toHaveBeenCalledTimes(1);
    expect(alert).toHaveBeenCalledWith({
      message: 'LOAD_EARLIER_MESSAGES_ERROR',
    });
    expect(wrapper.vm.previousScrollHeight).toBe(0);

    fetchOldConversations.mockResolvedValue();
    await scrollTo(wrapper, 300);
    await scrollTo(wrapper, 20);

    expect(fetchOldConversations).toHaveBeenCalledTimes(2);
    expect(alert).toHaveBeenCalledTimes(1);
  });

  it('shows no alert when earlier messages load', async () => {
    fetchOldConversations.mockResolvedValue();
    const wrapper = mountWrap();

    await scrollTo(wrapper, 40);

    expect(fetchOldConversations).toHaveBeenCalledTimes(1);
    expect(alert).not.toHaveBeenCalled();
  });
});
