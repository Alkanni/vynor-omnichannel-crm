import { flushPromises } from '@vue/test-utils';
import { createStore } from 'vuex';
import { createPendingMessage } from 'dashboard/helper/commons';
import conversations from '../../conversations';

const CONVERSATION_ID = 7;
const MESSAGES_URL = `/conversations/${CONVERSATION_ID}/messages`;

// A reply as the composer sends it (ReplyBox#getMessagePayload), made pending
// the way createPendingMessageAndSend does. That action does not return the
// send, so the tests dispatch sendMessageWithData directly to await it.
const pendingReply = message =>
  createPendingMessage({
    conversationId: CONVERSATION_ID,
    message,
    private: false,
    sender: { id: 1, name: 'Staf' },
  });

const savedReply = (id, data) => ({
  id,
  content: data.content,
  echo_id: data.echo_id,
  conversation_id: CONVERSATION_ID,
  status: 'sent',
});

describe('Dashboard reply delivery', () => {
  let store;

  const messages = () => store.state.conversations.allConversations[0].messages;
  const posts = () =>
    global.axios.mock.calls
      .map(([config]) => config)
      .filter(config => config.method === 'post');

  beforeEach(() => {
    global.axios = vi.fn();
    store = createStore({
      modules: {
        conversations: {
          ...conversations,
          state: {
            ...structuredClone(conversations.state),
            allConversations: [{ id: CONVERSATION_ID, messages: [] }],
            selectedChatId: CONVERSATION_ID,
          },
        },
      },
    });
  });

  it('shows one sent reply when the server answers', async () => {
    global.axios.mockImplementation(async ({ data }) => ({
      data: savedReply(90, data),
    }));
    await store.dispatch('sendMessageWithData', pendingReply('Harga 150 ribu'));
    await flushPromises();

    expect(posts()).toHaveLength(1);
    expect(posts()[0].url).toMatch(new RegExp(`${MESSAGES_URL}$`));
    expect(messages()).toEqual([
      expect.objectContaining({ id: 90, status: 'sent' }),
    ]);
  });

  it('marks a reply failed when the request never reached the server', async () => {
    global.axios.mockRejectedValueOnce(new Error('Network Error'));
    await expect(
      store.dispatch('sendMessageWithData', pendingReply('Halo'))
    ).rejects.toThrow('Network Error');

    expect(messages()).toEqual([
      expect.objectContaining({ content: 'Halo', status: 'failed' }),
    ]);
  });

  // Known bug #410: the server saved the reply and its realtime event arrived,
  // but the HTTP response was lost. The list then shows the sent reply and a
  // failed copy of it.
  it.fails(
    'shows one reply when its response was lost after the server saved it (#410)',
    async () => {
      global.axios.mockImplementationOnce(async ({ data }) => {
        await store.dispatch('addMessage', savedReply(91, data));
        throw new Error('Network Error');
      });
      await store
        .dispatch('sendMessageWithData', pendingReply('Harga 150 ribu'))
        .catch(() => {});
      await flushPromises();

      expect(messages()).toEqual([
        expect.objectContaining({ id: 91, status: 'sent' }),
      ]);
    }
  );
});
