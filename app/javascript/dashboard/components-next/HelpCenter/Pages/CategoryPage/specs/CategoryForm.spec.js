import { ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import CategoryForm from '../CategoryForm.vue';

vi.mock('dashboard/composables/store', () => ({
  useStoreGetters: () => ({ 'categories/uiFlags': ref(() => ({})) }),
  useMapGetter: () => ref(false),
}));
vi.mock('vue-router', () => ({
  useRoute: () => ({ params: { portalSlug: 'bantuan', locale: 'id' } }),
}));

const mountEditForm = description =>
  mount(CategoryForm, {
    props: {
      mode: 'edit',
      selectedCategory: {
        id: 7,
        name: 'Pengiriman',
        icon: '',
        slug: 'pengiriman',
        description,
      },
    },
  });

describe('CategoryForm', () => {
  it('renders an empty Description field for a category whose description is null', async () => {
    const wrapper = mountEditForm(null);

    expect(wrapper.find('textarea').exists()).toBe(true);
    expect(wrapper.find('textarea').element.value).toBe('');

    await wrapper.find('textarea').setValue('Informasi ongkir');
    const buttons = wrapper.findAll('button');
    await buttons[buttons.length - 1].trigger('click');
    await flushPromises();

    expect(wrapper.emitted('submit')[0][0]).toMatchObject({
      id: 7,
      description: 'Informasi ongkir',
    });
  });

  it('keeps an existing description in the Description field', () => {
    const wrapper = mountEditForm('Metode pembayaran');

    expect(wrapper.find('textarea').element.value).toBe('Metode pembayaran');
  });
});
