import { mount } from '@vue/test-utils';
import CategoryCard from '../CategoryCard.vue';

const baseProps = {
  id: 1,
  title: 'Pengiriman',
  icon: '',
  articlesCount: 0,
  slug: 'pengiriman',
};

const mountCard = description =>
  mount(CategoryCard, {
    props: { ...baseProps, description },
    global: { directives: { onClickaway: {} } },
  });

describe('CategoryCard', () => {
  it('renders a category whose description is null from the API', () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => {});
    const wrapper = mountCard(null);

    expect(wrapper.text()).toContain('Pengiriman');
    expect(wrapper.text()).toContain('No description added');
    expect(wrapper.find('.line-clamp-3').classes()).toContain('text-n-slate-9');
    expect(warn).not.toHaveBeenCalled();
    warn.mockRestore();
  });

  it('shows the description when the category has one', () => {
    const wrapper = mountCard('Informasi ongkir dan estimasi tiba');

    expect(wrapper.text()).toContain('Informasi ongkir dan estimasi tiba');
    expect(wrapper.text()).not.toContain('No description added');
    expect(wrapper.find('.line-clamp-3').classes()).toContain(
      'text-n-slate-11'
    );
  });
});
