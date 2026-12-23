import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import IntegrationAPIClient from 'widget/api/integration';
import EmailInput from '../EmailInput.vue';
import IntegrationCard from '../IntegrationCard.vue';

vi.mock('widget/api/integration', () => ({
  default: { addParticipantToDyteMeeting: vi.fn() },
}));

const updateMessage = vi.fn();

const global = {
  plugins: [
    createStore({
      getters: { 'appConfig/getWidgetColor': () => '#1f93ff' },
      actions: { 'message/update': updateMessage },
    }),
  ],
  mocks: { $t: key => key },
  stubs: { FluentIcon: true, Spinner: true },
};

describe('widget message templates', () => {
  let emit;

  beforeEach(() => {
    emit = vi.spyOn(emitter, 'emit');
  });

  afterEach(() => {
    emit.mockRestore();
  });

  it('reports a rejected email from the email bubble', async () => {
    updateMessage.mockRejectedValue(new Error('Unprocessable'));
    const wrapper = mount(EmailInput, { props: { messageId: 3 }, global });

    await wrapper.find('input').setValue('jane@example.com');
    await wrapper.find('form').trigger('submit');
    await flushPromises();

    expect(updateMessage).toHaveBeenCalledTimes(1);
    expect(emit).toHaveBeenCalledWith(BUS_EVENTS.SHOW_ALERT, {
      message: 'RESPONSE_SAVE_ERROR',
    });
    expect(wrapper.vm.isUpdating).toBe(false);
  });

  it('reports a failed attempt to join the call', async () => {
    IntegrationAPIClient.addParticipantToDyteMeeting.mockRejectedValue(
      new Error('Network Error')
    );
    const wrapper = mount(IntegrationCard, { props: { messageId: 3 }, global });

    await wrapper.vm.joinTheCall();
    await flushPromises();

    expect(emit).toHaveBeenCalledWith(BUS_EVENTS.SHOW_ALERT, {
      message: 'INTEGRATIONS.DYTE.JOIN_ERROR',
    });
    expect(wrapper.vm.isLoading).toBe(false);
  });
});
