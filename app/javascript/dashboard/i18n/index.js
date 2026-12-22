import en from './locale/en';

// English ships with the app because untranslated keys fall back to it. Every
// other language is its own chunk, fetched only when the page switches to it.
const LOCALE_LOADERS = {
  ar: () => import('./locale/ar'),
  bg: () => import('./locale/bg'),
  ca: () => import('./locale/ca'),
  cs: () => import('./locale/cs'),
  da: () => import('./locale/da'),
  de: () => import('./locale/de'),
  el: () => import('./locale/el'),
  es: () => import('./locale/es'),
  et: () => import('./locale/et'),
  fa: () => import('./locale/fa'),
  fi: () => import('./locale/fi'),
  fr: () => import('./locale/fr'),
  he: () => import('./locale/he'),
  hi: () => import('./locale/hi'),
  hu: () => import('./locale/hu'),
  id: () => import('./locale/id'),
  is: () => import('./locale/is'),
  it: () => import('./locale/it'),
  ja: () => import('./locale/ja'),
  ko: () => import('./locale/ko'),
  lt: () => import('./locale/lt'),
  lv: () => import('./locale/lv'),
  ml: () => import('./locale/ml'),
  nl: () => import('./locale/nl'),
  no: () => import('./locale/no'),
  pl: () => import('./locale/pl'),
  pt: () => import('./locale/pt'),
  pt_BR: () => import('./locale/pt_BR'),
  ro: () => import('./locale/ro'),
  ru: () => import('./locale/ru'),
  sk: () => import('./locale/sk'),
  sl: () => import('./locale/sl'),
  sr: () => import('./locale/sr'),
  sv: () => import('./locale/sv'),
  ta: () => import('./locale/ta'),
  th: () => import('./locale/th'),
  tr: () => import('./locale/tr'),
  uk: () => import('./locale/uk'),
  uz: () => import('./locale/uz'),
  vi: () => import('./locale/vi'),
  zh_CN: () => import('./locale/zh_CN'),
  zh_TW: () => import('./locale/zh_TW'),
};

export const LOCALES = ['en', ...Object.keys(LOCALE_LOADERS)];

/**
 * Switches the dashboard to a language once its messages are loaded, so the
 * UI never renders raw keys or English while the chunk is in flight.
 * A language without messages renders every key in English.
 * @param {import('vue-i18n').Composer} i18n The global composer.
 * @param {string} locale A dashboard language code, such as `pt_BR`.
 */
export const switchLocale = async (i18n, locale) => {
  const loadMessages = LOCALE_LOADERS[locale];
  if (loadMessages && !i18n.availableLocales.includes(locale)) {
    const { default: messages } = await loadMessages();
    i18n.setLocaleMessage(locale, messages);
  }
  i18n.locale.value = locale;
};

export default { en };
