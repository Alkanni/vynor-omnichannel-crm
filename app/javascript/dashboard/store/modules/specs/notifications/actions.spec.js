import axios from 'axios';
import { createStore } from 'vuex';
import { actions } from '../../notifications/actions';
import { getters } from '../../notifications/getters';
import { mutations } from '../../notifications/mutations';
import types from '../../../mutation-types';
const commit = vi.fn();
global.axios = axios;
vi.mock('axios');

describe('#actions', () => {
  describe('#index', () => {
    it('sends correct actions if API is success', async () => {
      axios.get.mockResolvedValue({
        data: {
          data: {
            payload: [{ id: 1 }],
            meta: { count: 3, current_page: 1, unread_count: 2 },
          },
        },
      });
      await actions.index({ commit });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isFetching: true }],
        [types.SET_NOTIFICATIONS, [{ id: 1 }]],
        [
          types.SET_NOTIFICATIONS_META,
          { count: 3, current_page: 1, unread_count: 2 },
        ],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isFetching: false }],
        [types.SET_ALL_NOTIFICATIONS_LOADED],
      ]);
    });
    it('sends correct actions if API is error', async () => {
      axios.get.mockRejectedValue({ message: 'Incorrect header' });
      await actions.index({ commit });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isFetching: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isFetching: false }],
      ]);
    });
  });

  describe('#unReadCount', () => {
    it('sends correct actions if API is success', async () => {
      axios.get.mockResolvedValue({ data: 1 });
      await actions.unReadCount({ commit });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdatingUnreadCount: true }],
        [types.SET_NOTIFICATIONS_UNREAD_COUNT, 1],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdatingUnreadCount: false }],
      ]);
    });
    it('sends correct actions if API is error', async () => {
      axios.get.mockRejectedValue({ message: 'Incorrect header' });
      await actions.unReadCount({ commit });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdatingUnreadCount: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdatingUnreadCount: false }],
      ]);
    });
  });

  describe('#read', () => {
    const state = {
      meta: { count: 3, unreadCount: 2 },
      records: { 1: { id: 1, read_at: null }, 2: { id: 2, read_at: 1 } },
    };

    it('lowers the unread count from the store when an unread notification is read', async () => {
      axios.post.mockResolvedValue({});
      await actions.read({ commit, state }, { id: 1, primaryActorId: 1 });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
        [types.SET_NOTIFICATIONS_UNREAD_COUNT, 1],
        [types.READ_NOTIFICATION, { id: 1, read_at: expect.any(Date) }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: false }],
      ]);
    });
    it('keeps the unread count when a read notification is opened again', async () => {
      axios.post.mockResolvedValue({});
      await actions.read({ commit, state }, { id: 2, primaryActorId: 2 });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
        [types.READ_NOTIFICATION, { id: 2, read_at: expect.any(Date) }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: false }],
      ]);
    });
    it('rethrows without changing the store if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(
        actions.read({ commit, state }, { id: 1, primaryActorId: 1 })
      ).rejects.toThrow('Forbidden');
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: false }],
      ]);
    });
  });

  describe('#unread', () => {
    it('sends correct actions if API is success', async () => {
      axios.post.mockResolvedValue({});
      await actions.unread({ commit }, { id: 1 });
      expect(commit.mock.calls).toEqual([
        ['SET_NOTIFICATIONS_UI_FLAG', { isUpdating: true }],
        ['READ_NOTIFICATION', { id: 1, read_at: null }],
        ['SET_NOTIFICATIONS_UI_FLAG', { isUpdating: false }],
      ]);
    });
    it('rethrows without changing the store if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(actions.unread({ commit }, { id: 1 })).rejects.toThrow(
        'Forbidden'
      );
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: false }],
      ]);
    });
  });

  describe('#delete', () => {
    const state = {
      meta: { count: 2, unreadCount: 1 },
      records: { 1: { id: 1, read_at: null }, 2: { id: 2, read_at: 1 } },
    };

    it('lowers the total and the unread count by one when an unread notification is deleted', async () => {
      axios.delete.mockResolvedValue({});
      await actions.delete({ commit, state }, { notification: { id: 1 } });

      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: true }],
        [
          types.DELETE_NOTIFICATION,
          { notification: { id: 1 }, count: 1, unread_count: 0 },
        ],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: false }],
      ]);
    });
    it('lowers only the total when a read notification is deleted', async () => {
      axios.delete.mockResolvedValue({});
      await actions.delete(
        { commit, state },
        { notification: { id: 2, readAt: 1 } }
      );

      expect(commit.mock.calls[1]).toEqual([
        types.DELETE_NOTIFICATION,
        { notification: { id: 2, readAt: 1 }, count: 1, unread_count: 1 },
      ]);
    });
    it('keeps the unread badge count right through the real store', async () => {
      axios.delete.mockResolvedValue({});
      const store = createStore({
        modules: {
          notifications: {
            namespaced: true,
            state: {
              meta: { count: 2, unreadCount: 1 },
              records: {
                1: { id: 1, read_at: null },
                2: { id: 2, read_at: 1 },
              },
              uiFlags: {},
            },
            getters,
            actions,
            mutations,
          },
        },
      });
      const meta = () => store.getters['notifications/getMeta'];

      await store.dispatch('notifications/delete', { notification: { id: 2 } });
      expect(meta()).toMatchObject({ count: 1, unreadCount: 1 });

      await store.dispatch('notifications/delete', { notification: { id: 1 } });
      expect(meta()).toMatchObject({ count: 0, unreadCount: 0 });
      expect(store.getters['notifications/getNotificationById'](1)).toEqual({});
    });
    it('keeps the badge right when InboxView opens notifications through the real store', async () => {
      axios.post.mockResolvedValue({});
      const store = createStore({
        modules: {
          notifications: {
            namespaced: true,
            state: {
              meta: { count: 3, unreadCount: 2 },
              records: {
                1: {
                  id: 1,
                  read_at: null,
                  primary_actor: { meta: { unreadCount: 9 } },
                },
                2: { id: 2, read_at: 1 },
              },
              uiFlags: {},
            },
            getters,
            actions,
            mutations,
          },
        },
      });
      const meta = () => store.getters['notifications/getMeta'];

      // The conversation's own unread count (9) no longer reaches the notification badge.
      await store.dispatch('notifications/read', { id: 1, primaryActorId: 1 });
      expect(meta().unreadCount).toBe(1);

      await store.dispatch('notifications/read', { id: 2, primaryActorId: 2 });
      expect(meta().unreadCount).toBe(1);
    });
    it('rethrows without changing the store if API is error', async () => {
      axios.delete.mockRejectedValue(new Error('Forbidden'));
      await expect(
        actions.delete({ commit, state }, { notification: { id: 1 } })
      ).rejects.toThrow('Forbidden');
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: false }],
      ]);
    });
  });
  describe('#readAll', () => {
    it('sends correct actions if API is success', async () => {
      axios.post.mockResolvedValue({ data: 1 });
      await actions.readAll({ commit });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
        [types.SET_NOTIFICATIONS_UNREAD_COUNT, 0],
        [types.UPDATE_ALL_NOTIFICATIONS],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: false }],
      ]);
    });
    it('sends correct actions if API is error', async () => {
      axios.post.mockRejectedValue({ message: 'Incorrect header' });
      await expect(actions.readAll({ commit })).rejects.toThrow(Error);
    });
  });
  describe('#addNotification', () => {
    it('sends correct actions if API is success', async () => {
      await actions.addNotification({ commit }, { data: 1 });
      expect(commit.mock.calls).toEqual([
        [types.ADD_NOTIFICATION, { data: 1 }],
      ]);
    });
  });

  describe('#deleteNotification', () => {
    it('sends correct actions', async () => {
      await actions.deleteNotification({ commit }, { data: 1 });
      expect(commit.mock.calls).toEqual([
        [types.DELETE_NOTIFICATION, { data: 1 }],
      ]);
    });
  });

  describe('clear', () => {
    it('sends correct actions', async () => {
      await actions.clear({ commit });
      expect(commit.mock.calls).toEqual([[types.CLEAR_NOTIFICATIONS]]);
    });
  });

  describe('deleteAllRead', () => {
    it('sends correct actions if API is success', async () => {
      axios.delete.mockResolvedValue({});
      await actions.deleteAllRead({ commit });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: true }],
        [types.DELETE_READ_NOTIFICATIONS],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: false }],
      ]);
    });
    it('rethrows without changing the store if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(actions.deleteAllRead({ commit })).rejects.toThrow(
        'Forbidden'
      );
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: false }],
      ]);
    });
  });

  describe('deleteAll', () => {
    it('sends correct actions if API is success', async () => {
      axios.delete.mockResolvedValue({});
      await actions.deleteAll({ commit });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: true }],
        [types.DELETE_ALL_NOTIFICATIONS],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: false }],
      ]);
    });
    it('rethrows without changing the store if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(actions.deleteAll({ commit })).rejects.toThrow('Forbidden');
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isDeleting: false }],
      ]);
    });
  });

  describe('snooze', () => {
    it('sends correct actions if API is success', async () => {
      axios.post.mockResolvedValue({
        data: { snoozed_until: '20 Jan, 5.04pm' },
      });
      await actions.snooze({ commit }, { id: 1, snoozedUntil: 1703057715 });
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
        [types.SNOOZE_NOTIFICATION, { id: 1, snoozed_until: '20 Jan, 5.04pm' }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: false }],
      ]);
    });
    it('rethrows without changing the store if API is error', async () => {
      axios.post.mockRejectedValue(new Error('Forbidden'));
      await expect(
        actions.snooze({ commit }, { id: 1, snoozedUntil: 1703057715 })
      ).rejects.toThrow('Forbidden');

      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: true }],
        [types.SET_NOTIFICATIONS_UI_FLAG, { isUpdating: false }],
      ]);
    });
  });

  describe('setNotificationFilters', () => {
    it('set notification filters', async () => {
      const filters = {
        page: 1,
        status: 'read',
        type: 'all',
        sortOrder: 'desc',
      };
      await actions.setNotificationFilters({ commit }, filters);
      expect(commit.mock.calls).toEqual([
        [types.SET_NOTIFICATION_FILTERS, filters],
      ]);
    });
  });

  describe('updateNotificationFilters', () => {
    it('update notification filters', async () => {
      const filters = {
        page: 1,
        status: 'unread',
        type: 'all',
        sortOrder: 'desc',
      };
      await actions.updateNotificationFilters({ commit }, filters);
      expect(commit.mock.calls).toEqual([
        [types.UPDATE_NOTIFICATION_FILTERS, filters],
      ]);
    });
  });
});
