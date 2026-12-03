import { mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import ProductOptionSelect from '../ProductOptionSelect.vue';

const i18n = createI18n({
  legacy: false,
  locale: 'en',
  messages: {
    en: {
      AI_AGENTS: {
        KNOWLEDGE: {
          PRODUCT: { OPTIONS: { CREATE: 'Create "{name}"' } },
        },
      },
    },
  },
  missingWarn: false,
});

const mountSelect = (modelValue = '') =>
  mount(ProductOptionSelect, {
    props: {
      label: 'Brand',
      modelValue,
      options: [
        { id: 1, name: 'Shell' },
        { id: 2, name: 'Castrol' },
      ],
    },
    global: {
      plugins: [i18n],
      stubs: {
        Button: true,
        ComboBox: {
          name: 'ComboBox',
          props: ['modelValue', 'options', 'displayLabel'],
          emits: ['update:modelValue', 'search', 'open'],
          template: '<div />',
        },
      },
    },
  });

describe('ProductOptionSelect', () => {
  it('filters the options while searching and offers to create a name no option has, regardless of case', async () => {
    const wrapper = mountSelect(1);
    const comboBox = wrapper.findComponent({ name: 'ComboBox' });
    expect(comboBox.props('displayLabel')).toBe('Shell');

    await comboBox.vm.$emit('search', ' shell ');
    expect(comboBox.props('options')).toEqual([{ value: 1, label: 'Shell' }]);

    await comboBox.vm.$emit('search', ' Pertamina ');
    expect(comboBox.props('options')).toEqual([
      { value: 'create', label: 'Create "Pertamina"' },
    ]);

    await comboBox.vm.$emit('update:modelValue', 'create');
    expect(wrapper.emitted('create')).toEqual([['Pertamina']]);
    expect(wrapper.emitted('update:modelValue')).toBeUndefined();
    expect(comboBox.props('options')).toHaveLength(2);
  });

  it('picks an option and asks to manage the options', async () => {
    const wrapper = mountSelect();

    await wrapper
      .findComponent({ name: 'ComboBox' })
      .vm.$emit('update:modelValue', 2);
    await wrapper.findComponent({ name: 'Button' }).trigger('click');

    expect(wrapper.emitted('update:modelValue')).toEqual([[2]]);
    expect(wrapper.emitted('manage')).toHaveLength(1);
  });
});
