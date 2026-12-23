import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import { verifyServiceWorkerExistence } from 'dashboard/helper/pushHelper.js';
import NotificationPreferences from '../NotificationPreferences.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
}));

vi.mock('dashboard/helper/pushHelper.js', () => ({
  hasPushPermissions: () => false,
  requestPushPermissions: vi.fn(),
  verifyServiceWorkerExistence: vi.fn(),
}));

const updateSettings = vi.fn();

const mountPreferences = () =>
  mount(NotificationPreferences, {
    global: {
      plugins: [
        createStore({
          getters: {
            getCurrentAccountId: () => 1,
            'userNotificationSettings/getSelectedEmailFlags': () => [
              'email_conversation_creation',
            ],
            'userNotificationSettings/getSelectedPushFlags': () => [],
            'accounts/isFeatureEnabledonAccount': () => () => false,
          },
          actions: {
            'userNotificationSettings/get': vi.fn(),
            'userNotificationSettings/update': updateSettings,
          },
        }),
      ],
      mocks: { $t: key => key },
      stubs: { TableHeaderCell: true, ToggleSwitch: true, CheckBox: true },
    },
  });

const registrationWith = unsubscribe => ({
  pushManager: { getSubscription: () => Promise.resolve({ unsubscribe }) },
});

describe('NotificationPreferences', () => {
  beforeEach(() => {
    useAlert.mockClear();
  });

  it('reports success after the server saves the email preferences', async () => {
    updateSettings.mockResolvedValue();
    const wrapper = mountPreferences();
    wrapper.vm.selectedEmailFlags = ['email_conversation_creation'];

    wrapper.vm.handleEmailInput('email_conversation_assignment');
    await flushPromises();

    expect(wrapper.vm.selectedEmailFlags).toEqual([
      'email_conversation_creation',
      'email_conversation_assignment',
    ]);
    expect(useAlert).toHaveBeenCalledWith(
      'PROFILE_SETTINGS.FORM.API.UPDATE_SUCCESS'
    );
  });

  it('restores the saved flags and reports the failure when the update is rejected', async () => {
    updateSettings.mockRejectedValue(new Error('Forbidden'));
    const wrapper = mountPreferences();
    wrapper.vm.selectedEmailFlags = ['email_conversation_creation'];

    wrapper.vm.handleEmailInput('email_conversation_assignment');
    await flushPromises();

    expect(wrapper.vm.selectedEmailFlags).toEqual([
      'email_conversation_creation',
    ]);
    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith(
      'PROFILE_SETTINGS.FORM.API.UPDATE_ERROR'
    );
  });

  it('turns push off after the browser unsubscribes', async () => {
    verifyServiceWorkerExistence.mockImplementation(callback =>
      callback(registrationWith(() => Promise.resolve(true)))
    );
    const wrapper = mountPreferences();
    wrapper.vm.hasEnabledPushPermissions = true;

    wrapper.vm.onRequestPermissions(false);
    await flushPromises();

    expect(wrapper.vm.hasEnabledPushPermissions).toBe(false);
    expect(useAlert).not.toHaveBeenCalled();
  });

  it('keeps push on and reports the failure when unsubscribing fails', async () => {
    verifyServiceWorkerExistence.mockImplementation(callback =>
      callback(registrationWith(() => Promise.reject(new Error('denied'))))
    );
    const wrapper = mountPreferences();
    // The switch's v-model has already turned it off when the handler runs.
    wrapper.vm.hasEnabledPushPermissions = false;

    wrapper.vm.onRequestPermissions(false);
    await flushPromises();

    expect(wrapper.vm.hasEnabledPushPermissions).toBe(true);
    expect(useAlert).toHaveBeenCalledWith(
      'PROFILE_SETTINGS.FORM.API.UPDATE_ERROR'
    );
  });
});
