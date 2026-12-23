import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import InboxListHeader from '../InboxListHeader.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
  useTrack: vi.fn(),
}));

const readAll = vi.fn();
const deleteAll = vi.fn();
const deleteAllRead = vi.fn();

const mountHeader = () =>
  mount(InboxListHeader, {
    global: {
      plugins: [
        createStore({
          modules: {
            notifications: {
              namespaced: true,
              actions: { readAll, deleteAll, deleteAllRead },
            },
          },
        }),
      ],
      mocks: { $t: key => key },
      directives: { onClickaway: {} },
      stubs: {
        NextButton: true,
        InboxDisplayMenu: true,
        InboxOptionMenu: { name: 'InboxOptionMenu', template: '<div />' },
      },
    },
  });

const chooseOption = async (wrapper, key) => {
  wrapper.vm.openInboxOptionsMenu();
  await wrapper.vm.$nextTick();
  wrapper
    .findComponent({ name: 'InboxOptionMenu' })
    .vm.$emit('optionClick', key);
  await flushPromises();
};

describe('InboxListHeader', () => {
  beforeEach(() => {
    useAlert.mockClear();
  });

  it.each([
    ['mark_all_read', readAll, 'INBOX.ALERTS.MARK_ALL_READ'],
    ['delete_all', deleteAll, 'INBOX.ALERTS.DELETE_ALL'],
    ['delete_all_read', deleteAllRead, 'INBOX.ALERTS.DELETE_ALL_READ'],
  ])(
    'reports success for %s once the server accepts it',
    async (key, action, message) => {
      action.mockResolvedValue();
      const wrapper = mountHeader();

      await chooseOption(wrapper, key);

      expect(action).toHaveBeenCalledTimes(1);
      expect(useAlert).toHaveBeenCalledWith(message);
    }
  );

  it.each([
    ['mark_all_read', readAll],
    ['delete_all', deleteAll],
    ['delete_all_read', deleteAllRead],
  ])(
    'reports the failure for %s when the server rejects it',
    async (key, action) => {
      action.mockRejectedValue(new Error('Forbidden'));
      const wrapper = mountHeader();

      await chooseOption(wrapper, key);

      expect(useAlert).toHaveBeenCalledTimes(1);
      expect(useAlert).toHaveBeenCalledWith('INBOX.ALERTS.ACTION_FAILED');
    }
  );
});
