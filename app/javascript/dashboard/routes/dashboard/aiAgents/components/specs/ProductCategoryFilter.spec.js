import { mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import ProductCategoryFilter from '../ProductCategoryFilter.vue';

vi.mock('dashboard/components-next/button/Button.vue', () => ({
  default: {
    name: 'Button',
    props: ['label', 'icon', 'color', 'variant', 'size'],
    emits: ['click'],
    template: '<span />',
  },
}));

const i18n = createI18n({
  legacy: false,
  locale: 'en',
  messages: {
    en: {
      AI_AGENTS: {
        KNOWLEDGE: {
          PRODUCT: {
            CATEGORY_FILTER: {
              LABEL: 'Filter products by category',
              ALL: 'All ({count})',
              ITEM: '{name} ({count})',
              UNCATEGORIZED: 'Without category ({count})',
              MANAGE: 'Manage categories',
            },
          },
        },
      },
    },
  },
});

const categories = [
  { id: 2, kind: 'category', name: 'Oli' },
  { id: 4, kind: 'category', name: 'Layanan' },
  { id: 7, kind: 'category', name: 'Ban' },
];

const mountFilter = (props = {}) =>
  mount(ProductCategoryFilter, {
    props: { categories, counts: { 2: 3, 4: 12, none: 2 }, ...props },
    global: { plugins: [i18n] },
  });

const chipsOf = wrapper =>
  wrapper
    .findAllComponents({ name: 'Button' })
    .filter(button => button.attributes('data-testid') === 'category-chip');

describe('ProductCategoryFilter', () => {
  it('shows every category with its count, an empty one with 0, and the products without one after them (AC2, AC3)', () => {
    const wrapper = mountFilter({ modelValue: 4 });

    expect(
      chipsOf(wrapper).map(chip => [
        chip.props('label'),
        chip.props('color'),
        chip.attributes('aria-pressed'),
      ])
    ).toEqual([
      ['All (17)', 'slate', 'false'],
      ['Oli (3)', 'slate', 'false'],
      ['Layanan (12)', 'blue', 'true'],
      ['Ban (0)', 'slate', 'false'],
      ['Without category (2)', 'slate', 'false'],
    ]);
  });

  it('leaves out the products without a category while there are none, unless they are shown', async () => {
    const wrapper = mountFilter({ counts: { 2: 3 } });
    expect(chipsOf(wrapper).map(chip => chip.props('label'))).toEqual([
      'All (3)',
      'Oli (3)',
      'Layanan (0)',
      'Ban (0)',
    ]);

    await wrapper.setProps({ modelValue: 'none' });
    expect(chipsOf(wrapper).at(-1).props('label')).toBe('Without category (0)');
  });

  it('picks the products of a chip, and asks to manage the categories', async () => {
    const wrapper = mountFilter();

    await chipsOf(wrapper)[1].vm.$emit('click');
    await chipsOf(wrapper)[4].vm.$emit('click');
    await chipsOf(wrapper)[0].vm.$emit('click');
    expect(wrapper.emitted('update:modelValue')).toEqual([[2], ['none'], ['']]);

    await wrapper
      .findAllComponents({ name: 'Button' })
      .find(button => button.attributes('data-testid') === 'manage-categories')
      .vm.$emit('click');
    expect(wrapper.emitted('manage')).toHaveLength(1);
  });
});
