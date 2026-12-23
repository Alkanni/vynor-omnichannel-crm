import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import ContactLabels from '../ContactLabels.vue';

vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('vue-router', () => ({ useRoute: () => ({ params: {} }) }));

const labels = [
  { id: 1, title: 'vip', color: '#f00' },
  { id: 2, title: 'lead', color: '#0f0' },
];

const updateLabels = vi.fn();

const mountLabels = () =>
  mount(ContactLabels, {
    props: { contactId: 7 },
    global: {
      plugins: [
        createStore({
          getters: {
            'labels/getLabels': () => labels,
            'contactLabels/getContactLabels': () => () => ['vip'],
          },
          actions: {
            'contactLabels/get': vi.fn(),
            'contactLabels/update': updateLabels,
          },
        }),
      ],
      stubs: {
        LabelItem: { name: 'LabelItem', props: ['label'], template: '<i />' },
        AddLabel: { name: 'AddLabel', template: '<i />' },
      },
    },
  });

describe('ContactLabels', () => {
  beforeEach(() => {
    useAlert.mockClear();
  });

  it('saves the added label without an error', async () => {
    updateLabels.mockResolvedValue();
    const wrapper = mountLabels();

    wrapper.findComponent({ name: 'AddLabel' }).vm.$emit('updateLabel', {
      value: 2,
    });
    await flushPromises();

    expect(updateLabels).toHaveBeenCalledWith(expect.anything(), {
      contactId: 7,
      labels: ['vip', 'lead'],
    });
    expect(useAlert).not.toHaveBeenCalled();
  });

  it('reports the failure and keeps the saved labels when the update is rejected', async () => {
    updateLabels.mockRejectedValue(new Error('Forbidden'));
    const wrapper = mountLabels();

    wrapper.findComponent({ name: 'AddLabel' }).vm.$emit('updateLabel', {
      value: 2,
    });
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith('CONTACT_PANEL.LABELS.CONTACT.ERROR');
    expect(
      wrapper
        .findAllComponents({ name: 'LabelItem' })
        .map(item => item.props('label').title)
    ).toEqual(['vip']);
  });
});
