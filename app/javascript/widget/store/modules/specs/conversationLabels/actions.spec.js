import { API } from 'widget/helpers/axios';
import { sendMessage } from 'widget/helpers/utils';
import { actions } from '../../conversationLabels';

vi.mock('widget/helpers/axios');
vi.mock('widget/helpers/utils', () => ({ sendMessage: vi.fn() }));

const commit = vi.fn();
const rootGetters = {
  'conversationAttributes/getConversationParams': { id: 12 },
};

describe('conversationLabels actions', () => {
  it('queues the label while no conversation exists', async () => {
    await actions.create(
      {
        commit,
        rootGetters: {
          'conversationAttributes/getConversationParams': { id: '' },
        },
      },
      'vip'
    );
    expect(commit).toHaveBeenCalledWith(
      'conversation/setPendingLabels',
      'vip',
      {
        root: true,
      }
    );
    expect(sendMessage).not.toHaveBeenCalled();
  });

  it('tells the host page when adding a label is rejected', async () => {
    API.post.mockRejectedValue({ response: { data: { error: 'invalid' } } });
    await actions.create({ commit, rootGetters }, 'vip');
    expect(sendMessage).toHaveBeenCalledWith({
      event: 'error',
      errorType: 'SET_LABEL_ERROR',
      data: { error: 'invalid' },
    });
  });

  it('tells the host page when removing a label is rejected', async () => {
    API.delete.mockRejectedValue({ response: { data: { error: 'invalid' } } });
    await actions.destroy({ commit, rootGetters }, 'vip');
    expect(sendMessage).toHaveBeenCalledWith({
      event: 'error',
      errorType: 'REMOVE_LABEL_ERROR',
      data: { error: 'invalid' },
    });
  });
});
