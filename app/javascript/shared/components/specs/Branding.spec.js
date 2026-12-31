import { mount } from '@vue/test-utils';

vi.mock('dashboard/composables/store.js', () => ({
  useMapGetter: () => ({ value: { installationName: 'VYNOR CRM' } }),
}));

// Branding.vue reads window.globalConfig when the module loads, so each case imports a fresh copy.
const mountBranding = async widgetBrandURL => {
  vi.resetModules();
  window.globalConfig = {
    BRAND_NAME: 'VYNOR CRM',
    LOGO_THUMBNAIL: '/brand-assets/logo_thumbnail.svg',
    WIDGET_BRAND_URL: widgetBrandURL,
  };
  const { default: Branding } = await import('../Branding.vue');

  return mount(Branding, {
    global: {
      mocks: {
        $t: key => (key === 'POWERED_BY' ? 'Powered by Chatwoot' : key),
        $store: { getters: { 'appConfig/getReferrerHost': 'shop.example' } },
      },
    },
  });
};

describe('Branding.vue', () => {
  afterEach(() => {
    delete window.globalConfig;
  });

  it('shows the installation name as plain text when no brand URL is set', async () => {
    const wrapper = await mountBranding('');

    expect(wrapper.text()).toBe('Powered by VYNOR CRM');
    expect(wrapper.find('a').exists()).toBe(false);
    expect(wrapper.find('.branding--link').attributes('href')).toBeUndefined();
  });

  it('links to the brand URL when one is set', async () => {
    const wrapper = await mountBranding('https://brand.example');

    const link = wrapper.find('a.branding--link');
    expect(wrapper.text()).toBe('Powered by VYNOR CRM');
    expect(link.attributes('href')).toBe(
      'https://brand.example/?utm_source=shop.example&utm_medium=widget&utm_campaign=branding'
    );
    expect(link.attributes('target')).toBe('_blank');
  });
});
