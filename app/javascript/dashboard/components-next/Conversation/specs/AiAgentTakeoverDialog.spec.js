import { flushPromises, mount } from '@vue/test-utils';
import { useAlert } from 'dashboard/composables';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import AiAgentTakeoverDialog from '../AiAgentTakeoverDialog.vue';

vi.mock('dashboard/api/aiAgents', () => ({
  default: { getOpenConversations: vi.fn() },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, params) => (params ? `${key} ${JSON.stringify(params)}` : key),
  }),
}));

const openDialog = vi.fn();
const closeDialog = vi.fn();
const DialogStub = {
  name: 'Dialog',
  props: ['title', 'description', 'confirmButtonLabel', 'disableConfirmButton'],
  emits: ['confirm'],
  setup(_, { expose }) {
    expose({ open: openDialog, close: closeDialog });
  },
  template: '<div><slot /></div>',
};

const inbox = {
  id: 3,
  name: 'WhatsApp',
  ai_agent: { id: 5, name: 'Sales AI', status: 'inactive' },
};

const mountDialog = () =>
  mount(AiAgentTakeoverDialog, {
    props: { inbox },
    global: { stubs: { Dialog: DialogStub } },
  });

const openWith = async wrapper => {
  wrapper.vm.open();
  await flushPromises();
  const [unassigned, assigned] = wrapper.findAll('input[type="checkbox"]');
  return { unassigned, assigned };
};

const confirm = wrapper =>
  wrapper.findComponent({ name: 'Dialog' }).vm.$emit('confirm');

describe('AiAgentTakeoverDialog', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    AiAgentsAPI.getOpenConversations.mockResolvedValue({
      data: { unassigned: 4, assigned: 2 },
    });
  });

  it('shows the open conversations of the inbox with both choices unchecked', async () => {
    const wrapper = mountDialog();
    const dialog = wrapper.findComponent({ name: 'Dialog' });

    wrapper.vm.open();
    expect(dialog.props('disableConfirmButton')).toBe(true);
    expect(wrapper.text()).toContain('AI_AGENTS.TAKEOVER.LOADING');

    const { unassigned, assigned } = await openWith(wrapper);

    expect(openDialog).toHaveBeenCalled();
    expect(AiAgentsAPI.getOpenConversations).toHaveBeenCalledWith(5, 3);
    expect(dialog.props('title')).toBe(
      'AI_AGENTS.TAKEOVER.TITLE {"inbox":"WhatsApp"}'
    );
    expect(wrapper.text()).toContain(
      'AI_AGENTS.TAKEOVER.COUNTS {"total":6,"unassigned":4,"assigned":2}'
    );
    expect(dialog.props('disableConfirmButton')).toBe(false);
    expect(unassigned.element.checked).toBe(false);
    expect(assigned.element.checked).toBe(false);
    expect(assigned.element.disabled).toBe(true);
  });

  it('turns the agent on without a takeover unless one is chosen', async () => {
    const wrapper = mountDialog();
    await openWith(wrapper);

    confirm(wrapper);

    expect(wrapper.emitted('confirm')).toEqual([['none']]);
    expect(closeDialog).toHaveBeenCalled();
  });

  it('takes over the conversations without an assignee', async () => {
    const wrapper = mountDialog();
    const { unassigned } = await openWith(wrapper);

    await unassigned.setValue(true);
    confirm(wrapper);

    expect(wrapper.emitted('confirm')).toEqual([['unassigned']]);
  });

  it('includes the conversations agents handle only together with those without an assignee', async () => {
    const wrapper = mountDialog();
    const { unassigned, assigned } = await openWith(wrapper);

    await unassigned.setValue(true);
    expect(assigned.element.disabled).toBe(false);
    await assigned.setValue(true);
    confirm(wrapper);

    await unassigned.setValue(false);
    expect(assigned.element.checked).toBe(false);
    expect(assigned.element.disabled).toBe(true);
    confirm(wrapper);

    expect(wrapper.emitted('confirm')).toEqual([['all'], ['none']]);
  });

  it('starts unchecked each time it opens', async () => {
    const wrapper = mountDialog();
    const { unassigned } = await openWith(wrapper);
    await unassigned.setValue(true);

    const reopened = await openWith(wrapper);

    expect(reopened.unassigned.element.checked).toBe(false);
  });

  it('closes and reports open conversations it could not count', async () => {
    AiAgentsAPI.getOpenConversations.mockRejectedValue(new Error('Network'));
    const wrapper = mountDialog();

    await openWith(wrapper);

    expect(closeDialog).toHaveBeenCalled();
    expect(useAlert).toHaveBeenCalledWith('AI_AGENTS.TAKEOVER.COUNT_ERROR');
  });
});
