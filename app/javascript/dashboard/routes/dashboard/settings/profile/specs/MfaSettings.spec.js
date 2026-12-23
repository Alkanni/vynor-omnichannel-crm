import { flushPromises, mount } from '@vue/test-utils';
import mfaAPI from 'dashboard/api/mfa';
import MfaSettings from '../MfaSettings.vue';

vi.mock('dashboard/api/mfa', () => ({ default: { get: vi.fn() } }));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('vue-router', async importOriginal => ({
  ...(await importOriginal()),
  useRouter: () => ({ push: vi.fn() }),
  useRoute: () => ({ params: { accountId: '1' } }),
}));

const mountSettings = () =>
  mount(MfaSettings, {
    global: {
      mocks: { $t: key => key },
      stubs: {
        BaseSettingsHeader: true,
        MfaStatusCard: {
          name: 'MfaStatusCard',
          props: ['mfaEnabled'],
          template: '<div />',
        },
        MfaSetupWizard: true,
        MfaManagementActions: true,
      },
    },
  });

describe('MfaSettings', () => {
  beforeEach(() => {
    window.chatwootConfig = { isMfaEnabled: 'true' };
  });

  it('shows the status controls once the status is loaded', async () => {
    mfaAPI.get.mockResolvedValue({
      data: { enabled: true, backup_codes_generated: true },
    });
    const wrapper = mountSettings();
    await flushPromises();

    const statusCard = wrapper.findComponent({ name: 'MfaStatusCard' });
    expect(statusCard.props('mfaEnabled')).toBe(true);
    expect(wrapper.text()).not.toContain('MFA_SETTINGS.STATUS_LOAD_ERROR');
  });

  it('shows an error instead of a disabled state when the status fails to load', async () => {
    mfaAPI.get.mockRejectedValue(new Error('Network Error'));
    const wrapper = mountSettings();
    await flushPromises();

    expect(wrapper.text()).toContain('MFA_SETTINGS.STATUS_LOAD_ERROR');
    expect(wrapper.findComponent({ name: 'MfaStatusCard' }).exists()).toBe(
      false
    );
  });
});
