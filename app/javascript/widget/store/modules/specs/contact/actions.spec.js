import { API } from 'widget/helpers/axios';
import { sendMessage } from 'widget/helpers/utils';
import { actions } from '../../contacts';

const commit = vi.fn();
const dispatch = vi.fn();

vi.mock('widget/helpers/axios');
vi.mock('widget/helpers/utils', () => ({
  sendMessage: vi.fn(),
}));

describe('#actions', () => {
  describe('#setUser', () => {
    it('sends correct actions if contact object is refreshed ', async () => {
      const user = {
        email: 'thoma@sphadikam.com',
        name: 'Adu Thoma',
        avatar_url: '',
      };
      vi.spyOn(API, 'patch').mockResolvedValue({
        data: { widget_auth_token: 'token' },
      });
      await actions.setUser({ commit, dispatch }, { identifier: 1, user });
      expect(sendMessage.mock.calls).toEqual([
        [{ data: { widgetAuthToken: 'token' }, event: 'setAuthCookie' }],
      ]);
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([
        ['get'],
        ['conversation/clearConversations', {}, { root: true }],
        ['conversation/fetchOldConversations', {}, { root: true }],
        ['conversationAttributes/getAttributes', {}, { root: true }],
      ]);
    });

    it('sends correct actions if identifierHash is passed ', async () => {
      const user = {
        email: 'thoma@sphadikam.com',
        name: 'Adu Thoma',
        avatar_url: '',
        identifier_hash: '12345',
      };
      vi.spyOn(API, 'patch').mockResolvedValue({ data: { id: 1 } });
      await actions.setUser({ commit, dispatch }, { identifier: 1, user });
      expect(sendMessage.mock.calls).toEqual([]);
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([
        ['get'],
        ['conversation/clearConversations', {}, { root: true }],
        ['conversation/fetchOldConversations', {}, { root: true }],
        ['conversationAttributes/getAttributes', {}, { root: true }],
      ]);
    });

    it('does not call sendMessage if contact object is not refreshed ', async () => {
      const user = {
        email: 'thoma@sphadikam.com',
        name: 'Adu Thoma',
        avatar_url: '',
      };
      API.patch.mockResolvedValue({ data: { id: 1 } });
      await actions.setUser({ commit, dispatch }, { identifier: 1, user });
      expect(sendMessage.mock.calls).toEqual([]);
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([['get']]);
    });
  });

  describe('#update', () => {
    it('sends correct actions', async () => {
      const user = {
        email: 'thoma@sphadikam.com',
        name: 'Adu Thoma',
        avatar_url: '',
        identifier_hash: 'random_hex_identifier_hash',
      };
      API.patch.mockResolvedValue({ data: { id: 1 } });
      await actions.update({ commit, dispatch }, { identifier: 1, user });
      expect(commit.mock.calls).toEqual([]);
      expect(dispatch.mock.calls).toEqual([['get']]);
    });

    it('rethrows so the pre-chat form can report a rejected update', async () => {
      API.patch.mockRejectedValue(new Error('Unprocessable'));
      await expect(
        actions.update({ commit, dispatch }, { user: { name: 'Adu' } })
      ).rejects.toThrow('Unprocessable');
      expect(dispatch).not.toHaveBeenCalled();
    });
  });

  describe('custom attributes set through the SDK', () => {
    it('tells the host page when setting them is rejected', async () => {
      API.patch.mockRejectedValue({ response: { data: { error: 'invalid' } } });
      await actions.setCustomAttributes({}, { plan: 'pro' });
      expect(sendMessage).toHaveBeenCalledWith({
        event: 'error',
        errorType: 'SET_CUSTOM_ATTRIBUTES_ERROR',
        data: { error: 'invalid' },
      });
    });

    it('never posts the request headers of an error without a response', async () => {
      API.patch.mockRejectedValue({
        message: 'Network Error',
        config: { headers: { 'X-Auth-Token': 'secret-widget-token' } },
      });
      await actions.setCustomAttributes({}, { plan: 'pro' });
      expect(sendMessage).toHaveBeenCalledWith({
        event: 'error',
        errorType: 'SET_CUSTOM_ATTRIBUTES_ERROR',
        data: { message: 'Network Error' },
      });
      expect(JSON.stringify(sendMessage.mock.calls)).not.toContain(
        'secret-widget-token'
      );
    });

    it('tells the host page when deleting one is rejected', async () => {
      API.post.mockRejectedValue({ response: { data: { error: 'invalid' } } });
      await actions.deleteCustomAttribute({}, 'plan');
      expect(sendMessage).toHaveBeenCalledWith({
        event: 'error',
        errorType: 'DELETE_CUSTOM_ATTRIBUTE_ERROR',
        data: { error: 'invalid' },
      });
    });
  });
});
