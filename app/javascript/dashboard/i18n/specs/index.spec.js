import { createI18n } from 'vue-i18n';
import messages, { switchLocale } from '../index';

// vue-i18n adds loaded languages to the object it is given, so each composer
// gets its own copy.
const createComposer = () =>
  createI18n({
    legacy: false,
    locale: 'en',
    messages: { ...messages },
    fallbackWarn: false,
  }).global;

describe('switchLocale', () => {
  it('switches to a language only once its messages are loaded', async () => {
    const i18n = createComposer();

    const switching = switchLocale(i18n, 'id');
    expect(i18n.locale.value).toBe('en');
    await switching;

    expect(i18n.locale.value).toBe('id');
    expect(i18n.availableLocales).toEqual(['en', 'id']);
    expect(i18n.t('GENERAL_SETTINGS.TITLE')).toBe('Pengaturan akun');
  });

  it('falls back to English for keys the language has not translated', async () => {
    const i18n = createComposer();

    await switchLocale(i18n, 'id');

    expect(i18n.t('AI_AGENTS.HEADER')).toBe('AI Agents');
  });

  it('switches back to the bundled English messages', async () => {
    const i18n = createComposer();
    await switchLocale(i18n, 'id');

    await switchLocale(i18n, 'en');

    expect(i18n.locale.value).toBe('en');
    expect(i18n.t('GENERAL_SETTINGS.TITLE')).toBe('Account settings');
  });

  it('renders a language without messages in English', async () => {
    const i18n = createComposer();

    await switchLocale(i18n, 'xx');

    expect(i18n.locale.value).toBe('xx');
    expect(i18n.availableLocales).toEqual(['en']);
    expect(i18n.t('GENERAL_SETTINGS.TITLE')).toBe('Account settings');
  });
});
