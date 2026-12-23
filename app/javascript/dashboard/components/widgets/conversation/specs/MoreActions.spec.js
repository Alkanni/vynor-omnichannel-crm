import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import { emitter } from 'shared/helpers/mitt';
import {
  CMD_MUTE_CONVERSATION,
  CMD_UNMUTE_CONVERSATION,
} from 'dashboard/helper/commandbar/events';
import MoreActions from '../MoreActions.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
}));

vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key }),
}));

const muteConversation = vi.fn();
const unmuteConversation = vi.fn();

const mountActions = () =>
  mount(MoreActions, {
    global: {
      plugins: [
        createStore({
          getters: {
            getSelectedChat: () => ({ id: 9, status: 'open', muted: false }),
          },
          actions: { muteConversation, unmuteConversation },
        }),
      ],
      mocks: { $t: key => key },
      directives: { onClickaway: {} },
      stubs: {
        AiAgentAction: true,
        ResolveAction: true,
        ButtonV4: true,
        DropdownMenu: true,
        EmailTranscriptModal: true,
      },
    },
  });

describe('MoreActions', () => {
  let wrapper;

  beforeEach(() => {
    useAlert.mockClear();
    wrapper = mountActions();
  });

  afterEach(() => {
    wrapper.unmount();
  });

  it('reports success only after the server mutes the conversation', async () => {
    muteConversation.mockResolvedValue();

    emitter.emit(CMD_MUTE_CONVERSATION);
    await flushPromises();

    expect(muteConversation).toHaveBeenCalledWith(expect.anything(), 9);
    expect(useAlert).toHaveBeenCalledWith('CONTACT_PANEL.MUTED_SUCCESS');
  });

  it('reports the failure when muting is rejected', async () => {
    muteConversation.mockRejectedValue(new Error('Forbidden'));

    emitter.emit(CMD_MUTE_CONVERSATION);
    await flushPromises();

    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith('CONTACT_PANEL.MUTE_FAILED');
  });

  it('reports the failure when unmuting is rejected', async () => {
    unmuteConversation.mockRejectedValue(new Error('Forbidden'));

    emitter.emit(CMD_UNMUTE_CONVERSATION);
    await flushPromises();

    expect(useAlert).toHaveBeenCalledTimes(1);
    expect(useAlert).toHaveBeenCalledWith('CONTACT_PANEL.UNMUTE_FAILED');
  });
});
