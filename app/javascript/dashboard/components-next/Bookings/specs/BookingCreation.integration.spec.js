import { flushPromises, mount } from '@vue/test-utils';
import { useAlert } from 'dashboard/composables';
import BookingFormDialog from '../BookingFormDialog.vue';

vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

describe('Staff booking creation', () => {
  const url = '/api/v1/accounts/8/bookings';
  const originalPath = window.location.href;
  let wrapper;
  let post;
  let submit;

  beforeEach(async () => {
    window.history.replaceState({}, '', '/app/accounts/8/conversations/12');
    const get = vi.fn().mockResolvedValue({
      data: { fields: [], services: [] },
    });
    post = vi.fn();
    vi.stubGlobal('axios', { get, post });
    wrapper = mount(BookingFormDialog, {
      attachTo: document.body,
      props: { conversationId: 12 },
      global: {
        stubs: {
          TeleportWithDirection: { template: '<div><slot /></div>' },
          OnClickOutside: { template: '<div><slot /></div>' },
        },
      },
    });
    // jsdom does not implement the native dialog methods.
    const dialog = wrapper.get('dialog').element;
    dialog.showModal = vi.fn();
    dialog.close = vi.fn();
    await wrapper.vm.open({ customerName: 'Ana' });
    expect(get).toHaveBeenCalledWith(`${url}/fields`, {
      params: { conversation_id: 12 },
    });
    await wrapper.get('#booking-date').setValue('2030-06-12');
    await wrapper.get('#booking-time').setValue('09:30');
    submit = wrapper.get('button[type="submit"]').element;
  });

  afterEach(() => {
    wrapper.unmount();
    vi.unstubAllGlobals();
    window.history.replaceState({}, '', originalPath);
  });

  it('rejects a blank service even on form submit with no configured services', async () => {
    await wrapper.get('#booking-service').setValue('   ');
    expect(submit.disabled).toBe(true);
    await wrapper.get('form').trigger('submit');
    expect(post).not.toHaveBeenCalled();
    expect(wrapper.emitted('saved')).toBeUndefined();
  });

  it('posts once on rapid clicks with 5000 characters of notes', async () => {
    const request = Promise.withResolvers();
    post.mockReturnValue(request.promise);
    const notes = 'a'.repeat(5000);
    await wrapper.get('#booking-service').setValue('Repair');
    await wrapper.get('#booking-notes').setValue(notes);

    submit.click();
    submit.click();
    await flushPromises();

    expect(post).toHaveBeenCalledTimes(1);
    expect(post).toHaveBeenCalledWith(url, {
      conversation_id: 12,
      customer_name: 'Ana',
      service: 'Repair',
      notes,
      scheduled_at: new Date(2030, 5, 12, 9, 30).toISOString(),
      details: {},
    });
    expect(submit.disabled).toBe(true);
    expect(wrapper.emitted('saved')).toBeUndefined();

    request.resolve({ data: { id: 45 } });
    await flushPromises();
    expect(wrapper.emitted('saved')).toEqual([[{ id: 45 }]]);
    expect(wrapper.find('#booking-service').exists()).toBe(false);
  });

  it('keeps oversized notes editable when the server rejects the booking', async () => {
    const notes = 'a'.repeat(5001);
    post.mockRejectedValueOnce({ response: { status: 422 } });
    await wrapper.get('#booking-service').setValue('Repair');
    await wrapper.get('#booking-notes').setValue(notes);
    submit.click();
    await flushPromises();

    expect(post).toHaveBeenCalledWith(url, expect.objectContaining({ notes }));
    expect(wrapper.emitted('saved')).toBeUndefined();
    expect(wrapper.get('#booking-notes').element.value).toBe(notes);
    expect(submit.disabled).toBe(false);
  });

  it.each([
    ['a network interruption', new Error('Network Error')],
    ['an expired session', { response: { status: 401 } }],
  ])(
    'keeps the draft without retrying automatically after %s',
    async (_, error) => {
      const request = Promise.withResolvers();
      post.mockReturnValueOnce(request.promise);
      await wrapper.get('#booking-service').setValue('Repair');
      submit.click();
      await flushPromises();
      expect(submit.disabled).toBe(true);

      request.reject(error);
      await flushPromises();

      expect(post).toHaveBeenCalledTimes(1);
      expect(useAlert).toHaveBeenCalledWith('BOOKINGS.FORM.SAVE_ERROR');
      expect(wrapper.emitted('saved')).toBeUndefined();
      expect(wrapper.get('#booking-service').element.value).toBe('Repair');
      expect(submit.disabled).toBe(false);
    }
  );
});
