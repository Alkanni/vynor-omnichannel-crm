import { ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import AiAgentInboxSwitch from '../AiAgentInboxSwitch.vue';

const dispatch = vi.fn();
const isAdmin = ref(true);

vi.mock('dashboard/composables/store', () => ({
  useStore: () => ({ dispatch }),
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('dashboard/composables/useAdmin', () => ({
  useAdmin: () => ({ isAdmin }),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));

const inbox = status => ({
  id: 3,
  name: 'WhatsApp',
  ai_agent: { id: 5, name: 'Vynor Testing V2', status },
});

const mountSwitch = props =>
  mount(AiAgentInboxSwitch, {
    props,
    global: { directives: { onClickaway: {}, tooltip: {} } },
  });

describe('AiAgentInboxSwitch', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    isAdmin.value = true;
    dispatch.mockResolvedValue();
  });

  it('stays hidden for agents', () => {
    isAdmin.value = false;

    const wrapper = mountSwitch({ inbox: inbox('active') });

    expect(wrapper.findComponent(Button).exists()).toBe(false);
  });

  it('shows the status and explains what on and off mean', async () => {
    const wrapper = mountSwitch({ inbox: inbox('inactive') });

    expect(wrapper.findComponent(Button).props()).toMatchObject({
      icon: 'i-lucide-bot-off',
      color: 'slate',
    });
    expect(wrapper.find('button').attributes('aria-label')).toBe(
      'AI_AGENTS.INBOX_STATUS.OFF'
    );

    await wrapper.findComponent(Button).trigger('click');

    expect(wrapper.text()).toContain('Vynor Testing V2');
    expect(wrapper.text()).toContain('AI_AGENTS.INBOX_STATUS.OFF');
    expect(wrapper.text()).toContain('AI_AGENTS.INBOX_STATUS.ON_DESCRIPTION');
    expect(wrapper.text()).toContain('AI_AGENTS.INBOX_STATUS.OFF_DESCRIPTION');
    expect(wrapper.findComponent(Switch).props('modelValue')).toBe(false);
  });

  it('turns the AI agent off for the inbox', async () => {
    const wrapper = mountSwitch({ inbox: inbox('active') });
    expect(wrapper.findComponent(Button).props()).toMatchObject({
      icon: 'i-lucide-bot',
      color: 'teal',
    });

    await wrapper.findComponent(Button).trigger('click');
    await wrapper.findComponent(Switch).trigger('click');
    await flushPromises();

    expect(dispatch).toHaveBeenCalledWith('inboxes/updateAiAgentStatus', {
      inboxId: 3,
      aiAgentId: 5,
      status: 'inactive',
    });
    expect(useAlert).toHaveBeenCalledWith('AI_AGENTS.INBOX_STATUS.TURNED_OFF');
  });

  it('reports a failed change', async () => {
    dispatch.mockRejectedValue(new Error('Network Error'));
    const wrapper = mountSwitch({ inbox: inbox('inactive') });

    await wrapper.findComponent(Button).trigger('click');
    await wrapper.findComponent(Switch).trigger('click');
    await flushPromises();

    expect(dispatch).toHaveBeenCalledWith(
      'inboxes/updateAiAgentStatus',
      expect.objectContaining({ status: 'active' })
    );
    expect(useAlert).toHaveBeenCalledWith('AI_AGENTS.INBOX_STATUS.ERROR');
  });
});
