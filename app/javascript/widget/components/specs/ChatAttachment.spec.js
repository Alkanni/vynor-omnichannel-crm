import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import ChatAttachment from '../ChatAttachment.vue';

vi.mock('../../composables/useAttachments', () => ({
  useAttachments: () => ({ canHandleAttachments: true }),
}));

describe('ChatAttachment', () => {
  it('reports an upload that fails outside the direct-upload callback', async () => {
    const emit = vi.spyOn(emitter, 'emit');
    window.URL.createObjectURL = vi.fn(() => 'blob:preview');
    const onAttach = vi.fn().mockRejectedValue(new Error('Network Error'));
    const wrapper = mount(ChatAttachment, {
      props: { onAttach },
      global: {
        plugins: [
          createStore({
            getters: {
              'globalConfig/get': () => ({ maximumFileUploadSize: 40 }),
            },
          }),
        ],
        mocks: { $t: key => key },
        stubs: { FileUpload: true, FluentIcon: true, Spinner: true },
      },
    });

    await wrapper.vm.onIndirectFileUpload({
      file: new File(['hi'], 'hi.txt', { type: 'text/plain' }),
      size: 2,
      type: 'text/plain',
    });
    await flushPromises();

    expect(onAttach).toHaveBeenCalledTimes(1);
    expect(emit).toHaveBeenCalledWith(BUS_EVENTS.SHOW_ALERT, {
      message: 'FILE_UPLOAD_ERROR',
    });
    expect(wrapper.vm.isUploading).toBe(false);
    emit.mockRestore();
  });
});
