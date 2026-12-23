import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import PendingEmailVerificationBanner from '../PendingEmailVerificationBanner.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
}));

const resendConfirmation = vi.fn();

const mountBanner = () =>
  mount(PendingEmailVerificationBanner, {
    global: {
      plugins: [
        createStore({
          getters: { getCurrentUser: () => ({ confirmed: false }) },
          actions: { resendConfirmation },
        }),
      ],
      mocks: { $t: key => key },
      stubs: { Banner: { name: 'Banner', template: '<div />' } },
    },
  });

describe('PendingEmailVerificationBanner', () => {
  beforeEach(() => {
    useAlert.mockClear();
  });

  it('confirms the email was sent once the server accepts the request', async () => {
    resendConfirmation.mockResolvedValue();
    const wrapper = mountBanner();

    wrapper.findComponent({ name: 'Banner' }).vm.$emit('primaryAction');
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith('APP_GLOBAL.EMAIL_VERIFICATION_SENT');
  });

  it('reports the failure instead of claiming the email was sent', async () => {
    resendConfirmation.mockRejectedValue(new Error('Too many requests'));
    const wrapper = mountBanner();

    wrapper.findComponent({ name: 'Banner' }).vm.$emit('primaryAction');
    await flushPromises();

    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith(
      'APP_GLOBAL.EMAIL_VERIFICATION_SEND_FAILED'
    );
  });
});
