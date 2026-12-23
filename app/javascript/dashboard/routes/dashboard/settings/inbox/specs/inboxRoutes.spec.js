import { defineComponent, h, onMounted, watch } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import {
  createMemoryHistory,
  createRouter,
  RouterView,
  useRoute,
} from 'vue-router';
import inboxRoutes from '../inbox.routes';
import SettingsContent from '../../Wrapper.vue';

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
// The page components pull in the whole dashboard router; only the route config matters here.
vi.mock('../ChannelFactory.vue', () => ({ default: {} }));
vi.mock('../Index.vue', () => ({ default: {} }));
vi.mock('../Settings.vue', () => ({ default: {} }));
vi.mock('../InboxChannels.vue', () => ({ default: {} }));
vi.mock('../ChannelList.vue', () => ({ default: {} }));
vi.mock('../AddAgents.vue', () => ({ default: {} }));
vi.mock('../FinishSetup.vue', () => ({ default: {} }));
vi.mock('../../SettingsWrapper.vue', () => ({ default: {} }));
vi.mock('../../SettingsHeader.vue', () => ({
  default: { render: () => null },
}));

const inboxSettingsRoute = inboxRoutes.routes.find(
  route => route.component === SettingsContent
);

// Loads like CollaboratorsPage: once on mount and again when the inbox id changes.
const loads = [];
const InboxPageProbe = defineComponent({
  setup() {
    const route = useRoute();
    const load = () => loads.push(route.params.inboxId);
    watch(() => route.params.inboxId, load);
    onMounted(load);
    return () => h('div', `inbox ${route.params.inboxId}`);
  },
});

const mountInboxSettings = async () => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      {
        path: '/inboxes',
        component: SettingsContent,
        props: inboxSettingsRoute.props,
        children: [
          {
            path: 'new',
            name: 'settings_inbox_new',
            component: { render: () => null },
          },
          {
            path: ':inboxId/:tab?',
            name: 'settings_inbox_show',
            component: InboxPageProbe,
          },
        ],
      },
    ],
  });
  await router.push('/inboxes/1/collaborators');
  await router.isReady();
  mount(
    { render: () => h(RouterView) },
    {
      global: { plugins: [router] },
    }
  );
  await flushPromises();
  return router;
};

describe('inbox settings routes', () => {
  beforeEach(() => {
    loads.length = 0;
  });

  it('loads each inbox exactly once when switching inboxes on its settings page', async () => {
    const router = await mountInboxSettings();

    await router.push('/inboxes/2/collaborators');
    await flushPromises();
    await router.push('/inboxes/1/collaborators');
    await flushPromises();

    expect(loads).toEqual(['1', '2', '1']);
  });

  it('keeps caching the other inbox settings pages', () => {
    expect(
      inboxSettingsRoute.props({ name: 'settings_inbox_new' })
    ).toMatchObject({ keepAlive: true });
    expect(
      inboxSettingsRoute.props({ name: 'settings_inbox_show' })
    ).toMatchObject({ keepAlive: false });
  });
});
