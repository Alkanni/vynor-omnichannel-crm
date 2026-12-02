import { nextTick, ref } from 'vue';
import { flushPromises, shallowMount } from '@vue/test-utils';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import ComboBox from 'dashboard/components-next/combobox/ComboBox.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import DurationInput from 'next/input/DurationInput.vue';
import Switch from 'next/switch/Switch.vue';
import AutoResolve from '../AutoResolve.vue';

const currentAccount = ref({ settings: {} });
const updateAccount = vi.fn();
const useAlert = vi.fn();

vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key }),
}));

vi.mock('dashboard/composables/useAccount', () => ({
  useAccount: () => ({ currentAccount, updateAccount }),
}));

vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => ref([]),
}));

vi.mock('dashboard/composables', () => ({
  useAlert: (...args) => useAlert(...args),
}));

const mountWith = settings => {
  currentAccount.value = { settings };
  return shallowMount(AutoResolve, {
    global: { stubs: { WithLabel: false, 'fluent-icon': true } },
  });
};

const submitForm = async wrapper => {
  await wrapper.find('form').trigger('submit');
  await flushPromises();
};

describe('AutoResolve', () => {
  beforeEach(() => {
    updateAccount.mockReset();
    useAlert.mockReset();
  });

  it('keeps the inactivity form for accounts without a mode', async () => {
    const wrapper = mountWith({ auto_resolve_after: 60 });

    expect(wrapper.findComponent(Select).props('modelValue')).toBe(
      'inactivity'
    );
    expect(wrapper.findComponent(Input).exists()).toBe(false);
    expect(wrapper.findComponent(ComboBox).exists()).toBe(false);
    expect(wrapper.text()).toContain(
      'GENERAL_SETTINGS.FORM.AUTO_RESOLVE.DURATION.LABEL'
    );

    await submitForm(wrapper);

    expect(updateAccount).toHaveBeenCalledWith(
      {
        auto_resolve_after: 60,
        auto_resolve_message: undefined,
        auto_resolve_ignore_waiting: undefined,
        auto_resolve_label: null,
        auto_resolve_mode: 'inactivity',
      },
      { silent: true }
    );
  });

  it('shows the saved daily schedule and saves it back', async () => {
    const wrapper = mountWith({
      auto_resolve_after: 30,
      auto_resolve_mode: 'daily',
      auto_resolve_time: '18:00',
      auto_resolve_timezone: 'Asia/Jakarta',
    });

    expect(wrapper.findComponent(Select).props('modelValue')).toBe('daily');
    expect(wrapper.findComponent(Input).props('modelValue')).toBe('18:00');
    expect(wrapper.findComponent(ComboBox).props('modelValue')).toBe(
      'Asia/Jakarta'
    );
    expect(wrapper.findComponent(DurationInput).props('modelValue')).toBe(30);
    expect(wrapper.text()).toContain(
      'GENERAL_SETTINGS.FORM.AUTO_RESOLVE.DAILY.INACTIVITY.LABEL'
    );

    await submitForm(wrapper);

    expect(updateAccount).toHaveBeenCalledWith(
      expect.objectContaining({
        auto_resolve_after: 30,
        auto_resolve_mode: 'daily',
        auto_resolve_time: '18:00',
        auto_resolve_timezone: 'Asia/Jakarta',
      }),
      { silent: true }
    );
  });

  it('defaults a new daily schedule to 30 minutes and Asia/Jakarta', async () => {
    const wrapper = mountWith({});

    wrapper.findComponent(Switch).vm.$emit('update:modelValue', true);
    await nextTick();
    wrapper.findComponent(Select).vm.$emit('update:modelValue', 'daily');
    await nextTick();

    expect(wrapper.findComponent(DurationInput).props('modelValue')).toBe(30);
    expect(wrapper.findComponent(ComboBox).props('modelValue')).toBe(
      'Asia/Jakarta'
    );
  });

  it('requires a time before saving the daily mode', async () => {
    const wrapper = mountWith({ auto_resolve_after: 60 });

    wrapper.findComponent(Select).vm.$emit('update:modelValue', 'daily');
    await nextTick();
    await submitForm(wrapper);

    expect(useAlert).toHaveBeenCalledWith(
      'GENERAL_SETTINGS.FORM.AUTO_RESOLVE.DAILY.TIME.ERROR'
    );
    expect(updateAccount).not.toHaveBeenCalled();

    wrapper.findComponent(Input).vm.$emit('update:modelValue', '17:45');
    await nextTick();
    await submitForm(wrapper);

    expect(updateAccount).toHaveBeenCalledWith(
      expect.objectContaining({
        auto_resolve_after: 60,
        auto_resolve_mode: 'daily',
        auto_resolve_time: '17:45',
        auto_resolve_timezone: 'Asia/Jakarta',
      }),
      { silent: true }
    );
  });
});
