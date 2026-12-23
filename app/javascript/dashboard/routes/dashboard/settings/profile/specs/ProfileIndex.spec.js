import { flushPromises, shallowMount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import ProfileIndex from '../Index.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
}));

const saveUISettings = vi.fn();
const deleteAvatar = vi.fn();

const mountProfile = () =>
  shallowMount(ProfileIndex, {
    global: {
      plugins: [
        createStore({
          getters: {
            getCurrentUser: () => ({
              id: 1,
              name: 'John',
              avatar_url: 'john.png',
              accounts: [],
              ui_settings: { editor_message_key: 'cmd_enter' },
            }),
            getCurrentUserID: () => 1,
            getUISettings: () => ({ editor_message_key: 'cmd_enter' }),
            'globalConfig/get': () => ({}),
            'globalConfig/isOnChatwootCloud': () => false,
          },
          actions: { saveUISettings, deleteAvatar },
        }),
      ],
      mocks: { $t: key => key },
    },
  });

describe('Profile settings', () => {
  beforeEach(() => {
    useAlert.mockClear();
  });

  it('saves the send hotkey and reports success', async () => {
    saveUISettings.mockResolvedValue();
    const wrapper = mountProfile();

    await wrapper.vm.toggleHotKey('enter');
    await flushPromises();

    expect(saveUISettings).toHaveBeenCalledWith(expect.anything(), {
      uiSettings: { editor_message_key: 'enter' },
    });
    expect(useAlert).toHaveBeenCalledWith(
      'PROFILE_SETTINGS.FORM.SEND_MESSAGE.UPDATE_SUCCESS'
    );
  });

  it('reports the failure when the hotkey cannot be saved', async () => {
    saveUISettings.mockRejectedValue(new Error('Forbidden'));
    const wrapper = mountProfile();

    await wrapper.vm.toggleHotKey('enter');
    await flushPromises();

    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith(
      'PROFILE_SETTINGS.FORM.SEND_MESSAGE.UPDATE_ERROR'
    );
    expect(wrapper.vm.isEditorHotKeyEnabled('cmd_enter')).toBe(true);
  });

  it('keeps the avatar and reports the failure when deleting it is rejected', async () => {
    deleteAvatar.mockRejectedValue(new Error('Forbidden'));
    const wrapper = mountProfile();

    await wrapper.vm.deleteProfilePicture();
    await flushPromises();

    expect(wrapper.vm.avatarUrl).toBe('john.png');
    expect(useAlert).toHaveBeenCalledWith(
      'PROFILE_SETTINGS.AVATAR_DELETE_FAILED'
    );
  });
});
