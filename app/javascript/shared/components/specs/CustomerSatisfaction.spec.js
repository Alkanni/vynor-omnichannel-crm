import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import CustomerSatisfaction from '../CustomerSatisfaction.vue';

const updateMessage = vi.fn();

const mountSurvey = () =>
  mount(CustomerSatisfaction, {
    props: { messageId: 3, messageContentAttributes: {} },
    global: {
      plugins: [
        createStore({
          getters: { 'appConfig/getWidgetColor': () => '#1f93ff' },
          actions: { 'message/update': updateMessage },
        }),
      ],
      mocks: { $t: key => key },
      directives: { dompurifyHtml: {} },
      stubs: { FluentIcon: true, StarRating: true, Spinner: true },
    },
  });

describe('CustomerSatisfaction', () => {
  it('keeps the chosen rating once the server saves it', async () => {
    updateMessage.mockResolvedValue();
    const wrapper = mountSurvey();

    wrapper.vm.selectRating({ value: 5 });
    await flushPromises();

    expect(updateMessage).toHaveBeenCalledTimes(1);
    expect(wrapper.vm.selectedRating).toBe(5);
  });

  it('clears the rating and reports the failure when saving it is rejected', async () => {
    updateMessage.mockRejectedValue(new Error('Unprocessable'));
    const emit = vi.spyOn(emitter, 'emit');
    const wrapper = mountSurvey();

    wrapper.vm.selectRating({ value: 5 });
    await flushPromises();

    expect(wrapper.vm.selectedRating).toBeNull();
    expect(emit).toHaveBeenCalledWith(BUS_EVENTS.SHOW_ALERT, {
      message: 'CSAT.SUBMIT_ERROR',
    });
    expect(wrapper.vm.isUpdating).toBe(false);
    emit.mockRestore();
  });
});
