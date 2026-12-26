import { flushPromises } from '@vue/test-utils';
import { createStore } from 'vuex';
import { API } from 'widget/helpers/axios';
import { MESSAGE_TYPE } from 'widget/helpers/constants';
import conversation from '../../conversation';

vi.mock('widget/helpers/axios', () => ({
  API: { get: vi.fn(), post: vi.fn() },
}));

describe('Widget message delivery', () => {
  let store;
  let messages;

  beforeEach(() => {
    vi.stubGlobal('WOOT_WIDGET', { $root: { $i18n: { locale: 'en' } } });
    store = createStore({
      modules: {
        conversation: {
          ...conversation,
          state: structuredClone(conversation.state),
        },
      },
    });
    messages = store.state.conversation.conversations;
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('finishes loading an empty history without creating a message', async () => {
    API.get.mockResolvedValue({ data: { payload: [], meta: {} } });
    await store.dispatch('conversation/fetchOldConversations');
    expect(API.get).toHaveBeenCalledTimes(1);
    expect(store.getters['conversation/getAllMessagesLoaded']).toBe(true);
    expect(store.getters['conversation/getIsFetchingList']).toBe(false);
    expect(messages).toEqual({});
  });

  it('isolates a delayed failure from a later message delivered first', async () => {
    const first = Promise.withResolvers();
    const delivered = {
      id: 42,
      content: 'Second',
      message_type: MESSAGE_TYPE.INCOMING,
    };
    API.post.mockReturnValueOnce(first.promise).mockResolvedValueOnce({
      data: delivered,
    });
    await store.dispatch('conversation/sendMessage', { content: 'First' });
    await store.dispatch('conversation/sendMessage', { content: 'Second' });
    await flushPromises();

    expect(API.post).toHaveBeenCalledTimes(2);
    expect(Object.values(messages)).toContainEqual(
      expect.objectContaining({ content: 'First', status: 'in_progress' })
    );
    first.reject(new Error('Network Error'));
    await flushPromises();

    expect(Object.values(messages)).toHaveLength(2);
    expect(messages[42]).toEqual({ ...delivered, status: 'sent' });
    expect(Object.values(messages)).toContainEqual(
      expect.objectContaining({ content: 'First', status: 'failed' })
    );
  });

  it('replaces the failed bubble after a successful manual retry', async () => {
    const content = 'Is my booking confirmed?';
    API.post.mockRejectedValueOnce(new Error('Network Error'));
    await store.dispatch('conversation/sendMessage', { content });
    await flushPromises();
    const [message] = Object.values(messages);
    expect(message.status).toBe('failed');

    const data = { id: 43, content, message_type: MESSAGE_TYPE.INCOMING };
    API.post.mockResolvedValueOnce({ data });
    await store.dispatch('conversation/sendMessageWithData', { message });

    expect(API.post).toHaveBeenCalledTimes(2);
    expect(messages).toEqual({ 43: { ...data, status: 'sent' } });
  });

  it('retries with the same echo id and keeps one bubble when the first response was lost', async () => {
    const content = 'Is my booking confirmed?';
    API.post.mockRejectedValueOnce(new Error('Network Error'));
    await store.dispatch('conversation/sendMessage', { content });
    await flushPromises();
    const [message] = Object.values(messages);

    // The server saved the first attempt, so its realtime event still arrives
    // and the retry gets the same message back.
    const saved = { id: 44, content, message_type: MESSAGE_TYPE.INCOMING };
    await store.dispatch('conversation/addOrUpdateMessage', saved);
    API.post.mockResolvedValueOnce({ data: saved });
    await store.dispatch('conversation/sendMessageWithData', { message });

    const echoIds = API.post.mock.calls.map(([, body]) => body.message.echo_id);
    expect(echoIds).toEqual([message.id, message.id]);
    expect(messages).toEqual({ 44: { ...saved, status: 'sent' } });
  });

  it('sends identical messages with different echo ids', async () => {
    API.post
      .mockResolvedValueOnce({
        data: { id: 45, content: 'ok', message_type: MESSAGE_TYPE.INCOMING },
      })
      .mockResolvedValueOnce({
        data: { id: 46, content: 'ok', message_type: MESSAGE_TYPE.INCOMING },
      });
    await store.dispatch('conversation/sendMessage', { content: 'ok' });
    await store.dispatch('conversation/sendMessage', { content: 'ok' });
    await flushPromises();

    const [first, second] = API.post.mock.calls.map(
      ([, body]) => body.message.echo_id
    );
    expect(first).toBeTruthy();
    expect(second).toBeTruthy();
    expect(first).not.toEqual(second);
    expect(Object.keys(messages)).toEqual(['45', '46']);
  });
});
