import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import aiAgents from 'dashboard/i18n/locale/en/aiAgents.json';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import { useAlert } from 'dashboard/composables';
import AiAgentGeneralPage from '../AiAgentGeneralPage.vue';
import BookingFieldsEditor from '../../components/BookingFieldsEditor.vue';
import AiAgentInboxStatusField from '../../components/AiAgentInboxStatusField.vue';

const dispatch = vi.fn();
const leave = vi.hoisted(() => ({ guard: null }));

vi.mock('vuex', () => ({ useStore: () => ({ dispatch }) }));
vi.mock('vue-router', () => ({
  onBeforeRouteLeave: guard => {
    leave.guard = guard;
  },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));
const mockInboxes = [];
vi.mock('dashboard/composables/store', async () => {
  const { ref } = await import('vue');
  return {
    useMapGetter: getter =>
      ref(getter === 'inboxes/getInboxes' ? mockInboxes : []),
    useStore: () => ({ dispatch }),
  };
});
vi.mock('dashboard/composables/useAccount', () => ({
  useAccount: () => ({ isCloudFeatureEnabled: () => true }),
}));
vi.mock('dashboard/api/aiAgents', () => ({
  default: {
    getModels: vi.fn(() => Promise.resolve({ data: { models: [] } })),
    train: vi.fn(),
  },
}));

const STARTER_TEMPLATE = [
  'Booking summary',
  'Name: {{booking.customer_name}}',
  'Service: {{booking.service}}',
  'Date: {{booking.date}}',
  'Time: {{booking.time}}',
  '{% if booking.extra_fields != blank %}{{booking.extra_fields}}\n{% endif %}' +
    '{% if booking.notes != blank %}Notes: {{booking.notes}}\n{% endif %}',
  'Reply "Yes" if this is correct.',
].join('\n');

const i18n = createI18n({
  legacy: false,
  locale: 'en',
  messages: { en: aiAgents },
});

const agent = {
  id: 7,
  name: 'CS Bengkel',
  llm_configured: true,
  inbox_ids: [],
  allowed_label_ids: [],
  model: 'gpt-4.1-mini',
  temperature: 'precise',
  timezone: 'Asia/Jakarta',
  scope_mode: 'off',
  booking_enabled: true,
  booking_conditions: 'Saat customer ingin datang ke bengkel.',
  booking_label_id: null,
  booking_fields: [
    {
      name: 'Plate number',
      description: '',
      type: 'text',
      options: [],
      required: false,
    },
  ],
  booking_services: [],
  booking_summary_template: null,
};

const openLeaveDialog = vi.fn();

const mountPage = (overrides = {}) =>
  mount(AiAgentGeneralPage, {
    props: { agent: { ...agent, ...overrides } },
    global: {
      plugins: [i18n],
      stubs: {
        // Like the real dialog, closing it emits close.
        Dialog: {
          name: 'Dialog',
          props: ['title', 'confirmButtonLabel', 'cancelButtonLabel'],
          emits: ['confirm', 'close'],
          template: '<div />',
          methods: {
            open: openLeaveDialog,
            close() {
              this.$emit('close');
            },
          },
        },
        AiAgentPlayground: true,
        Banner: true,
        ComboBox: true,
        Input: true,
        TagInput: true,
        TagMultiSelectComboBox: true,
        ToggleField: true,
        CollapsiblePanel: { template: '<section><slot /></section>' },
        Button: {
          props: ['label'],
          template: '<button v-bind="$attrs">{{ label }}</button>',
        },
        TextArea: {
          props: ['modelValue'],
          emits: ['update:modelValue'],
          template:
            '<textarea :value="modelValue" @input="$emit(\'update:modelValue\', $event.target.value)" />',
        },
      },
    },
  });

// A page left mounted keeps its window listener, which would answer for the next example.
enableAutoUnmount(afterEach);

const starterButton = wrapper =>
  wrapper
    .findAll('button')
    .find(button => button.text() === 'Fill in a starter template');

describe('AiAgentGeneralPage booking summary template', () => {
  beforeEach(() => {
    dispatch.mockReset();
    dispatch.mockImplementation((action, payload) =>
      Promise.resolve(
        action === 'aiAgents/update' ? { ...agent, ...payload } : agent
      )
    );
  });

  it('fills an empty template with the starter and saves it', async () => {
    const wrapper = mountPage();
    await flushPromises();

    await starterButton(wrapper).trigger('click');

    expect(
      wrapper.find('#ai-agent-booking-summary-template').element.value
    ).toBe(STARTER_TEMPLATE);
    expect(starterButton(wrapper)).toBeUndefined();

    await wrapper.find('form').trigger('submit');
    await flushPromises();

    expect(dispatch).toHaveBeenCalledWith(
      'aiAgents/update',
      expect.objectContaining({
        id: 7,
        booking_summary_template: STARTER_TEMPLATE,
      })
    );
  });

  it('shows a saved template without the starter, and the variables a summary can use', async () => {
    const wrapper = mountPage({
      booking_summary_template: 'Ringkasan {{booking.service}}',
    });
    await flushPromises();

    expect(
      wrapper.find('#ai-agent-booking-summary-template').element.value
    ).toBe('Ringkasan {{booking.service}}');
    expect(starterButton(wrapper)).toBeUndefined();
    expect(wrapper.text()).toContain(
      'You can use {{booking.customer_name}}, {{booking.service}}, {{booking.date}}, {{booking.time}}, ' +
        '{{booking.notes}}, {{booking.extra_fields}}, and {{booking.details["Plate number"]}} for one extra field.'
    );
  });
});

describe('AiAgentGeneralPage connected inboxes', () => {
  beforeEach(() => {
    dispatch.mockReset();
    dispatch.mockImplementation((action, payload) =>
      Promise.resolve(
        action === 'aiAgents/update' ? { ...agent, ...payload } : agent
      )
    );
    mockInboxes.splice(
      0,
      mockInboxes.length,
      {
        id: 1,
        name: 'WhatsApp',
        ai_agent: { id: 7, name: 'CS Bengkel', status: 'inactive' },
      },
      {
        id: 2,
        name: 'Email',
        ai_agent: { id: 9, name: 'Sales AI', status: 'active' },
      },
      { id: 3, name: 'Web' }
    );
  });

  afterEach(() => {
    mockInboxes.splice(0, mockInboxes.length);
  });

  it('shows an on/off switch for each inbox connected to the agent', async () => {
    const wrapper = mountPage({ inbox_ids: [1] });
    await flushPromises();

    const fields = wrapper.findAllComponents(AiAgentInboxStatusField);
    expect(fields.map(field => field.props('inbox').id)).toEqual([1]);
    expect(wrapper.text()).toContain(
      aiAgents.AI_AGENTS.INBOX_STATUS.OFF_DESCRIPTION
    );
  });

  it('reloads the inboxes after a save that changed the connections', async () => {
    const wrapper = mountPage({ inbox_ids: [1] });
    await flushPromises();

    await wrapper.find('form').trigger('submit');
    await flushPromises();
    expect(dispatch).not.toHaveBeenCalledWith('inboxes/get');

    wrapper
      .findComponent({ name: 'TagMultiSelectComboBox' })
      .vm.$emit('update:modelValue', [1, 3]);
    await wrapper.find('form').trigger('submit');
    await flushPromises();
    expect(dispatch).toHaveBeenCalledWith('inboxes/get');
  });
});

describe('AiAgentGeneralPage booking fields and services', () => {
  beforeEach(() => {
    dispatch.mockReset();
    dispatch.mockImplementation((action, payload) =>
      Promise.resolve(
        action === 'aiAgents/update' ? { ...agent, ...payload } : agent
      )
    );
  });

  it('saves the fields of the editor and the services, and shows them as saved', async () => {
    const fields = [
      ...agent.booking_fields,
      {
        name: 'Vehicle',
        description: 'Car or motorbike',
        type: 'choice',
        options: ['Car', 'Motorbike'],
        required: true,
      },
    ];
    const wrapper = mountPage();
    await flushPromises();

    const editor = wrapper.findComponent(BookingFieldsEditor);
    expect(editor.props('modelValue')).toEqual(agent.booking_fields);
    editor.vm.$emit('update:modelValue', fields);
    wrapper
      .findComponent({ name: 'TagInput' })
      .vm.$emit('update:modelValue', ['Regular service']);
    await wrapper.find('form').trigger('submit');
    await flushPromises();

    expect(dispatch).toHaveBeenCalledWith(
      'aiAgents/update',
      expect.objectContaining({
        booking_fields: fields,
        booking_services: ['Regular service'],
      })
    );
    expect(
      wrapper.findComponent(BookingFieldsEditor).props('modelValue')
    ).toEqual(fields);
    expect(
      wrapper.findComponent({ name: 'TagInput' }).props('modelValue')
    ).toEqual(['Regular service']);
  });
});

describe('AiAgentGeneralPage promotion offers', () => {
  const strictAgent = {
    scope_mode: 'strict',
    business_description: 'Bengkel mobil',
    allowed_topics: 'Servis',
    off_topic_message: 'Maaf.',
    clarification_message: 'Yang mana?',
    knowledge_gap_message: 'Belum ada info.',
  };
  const offersToggle = wrapper =>
    wrapper
      .findAllComponents({ name: 'ToggleField' })
      .find(toggle => toggle.props('title') === 'Offer Promotions Proactively');
  const submit = async wrapper => {
    await wrapper.find('form').trigger('submit');
    await flushPromises();
    return dispatch.mock.calls.find(
      ([action]) => action === 'aiAgents/update'
    )[1];
  };

  beforeEach(() => {
    dispatch.mockReset();
    dispatch.mockImplementation((action, payload) =>
      Promise.resolve(
        action === 'aiAgents/update' ? { ...agent, ...payload } : agent
      )
    );
  });

  it('is offered for a strict agent only and saves the choice', async () => {
    expect(offersToggle(mountPage())).toBeUndefined();

    const wrapper = mountPage({
      ...strictAgent,
      promotion_offers_enabled: false,
    });
    await flushPromises();
    offersToggle(wrapper).vm.$emit('update:modelValue', true);

    expect(await submit(wrapper)).toMatchObject({
      promotion_offers_enabled: true,
    });
  });

  it('turns off with web search when Strict is turned off', async () => {
    const wrapper = mountPage({
      ...strictAgent,
      web_search_enabled: true,
      promotion_offers_enabled: true,
    });
    await flushPromises();
    expect(offersToggle(wrapper).props('modelValue')).toBe(true);

    wrapper
      .findAllComponents({ name: 'ComboBox' })
      .find(comboBox => comboBox.props('modelValue') === 'strict')
      .vm.$emit('update:modelValue', 'off');
    await flushPromises();

    expect(offersToggle(wrapper)).toBeUndefined();
    expect(await submit(wrapper)).toMatchObject({
      scope_mode: 'off',
      web_search_enabled: false,
      promotion_offers_enabled: false,
    });
  });
});

describe('AiAgentGeneralPage navigation (#338)', () => {
  const editTemplate = wrapper =>
    wrapper.find('#ai-agent-booking-summary-template').setValue('Changed');

  beforeEach(() => {
    dispatch.mockReset();
    dispatch.mockResolvedValue(agent);
    openLeaveDialog.mockClear();
  });

  it('keeps the current model and says so when the model list fails to load', async () => {
    AiAgentsAPI.getModels.mockRejectedValueOnce(new Error('Network Error'));
    mountPage();
    await flushPromises();

    expect(useAlert).toHaveBeenCalledWith(
      aiAgents.AI_AGENTS.GENERAL.AI_MODEL.LOAD_FAILED
    );
  });

  it('leaves loading the agent to the detail page, which opened it already', async () => {
    mountPage();
    await flushPromises();

    expect(dispatch).not.toHaveBeenCalledWith('aiAgents/show', 7);
  });

  it('leaves at once without unsaved changes', async () => {
    mountPage();
    await flushPromises();

    expect(leave.guard()).toBe(true);
    expect(openLeaveDialog).not.toHaveBeenCalled();
  });

  it('asks before leaving with unsaved changes, and Keep editing stays with them (AC9)', async () => {
    const wrapper = mountPage();
    await flushPromises();
    await editTemplate(wrapper);

    const leaving = leave.guard();
    expect(openLeaveDialog).toHaveBeenCalledTimes(1);
    wrapper.findComponent({ name: 'Dialog' }).vm.$emit('close');

    await expect(leaving).resolves.toBe(false);
    expect(
      wrapper.find('#ai-agent-booking-summary-template').element.value
    ).toBe('Changed');
  });

  it('leaves once the user discards the unsaved changes', async () => {
    const wrapper = mountPage();
    await flushPromises();
    await editTemplate(wrapper);

    const leaving = leave.guard();
    wrapper.findComponent({ name: 'Dialog' }).vm.$emit('confirm');

    await expect(leaving).resolves.toBe(true);
  });

  it('has the browser ask before a reload or a closed tab drops unsaved changes', async () => {
    const wrapper = mountPage();
    await flushPromises();
    const unload = () => {
      const event = new Event('beforeunload', { cancelable: true });
      window.dispatchEvent(event);
      return event;
    };

    expect(unload().defaultPrevented).toBe(false);
    await editTemplate(wrapper);
    expect(unload().defaultPrevented).toBe(true);

    wrapper.unmount();
    expect(unload().defaultPrevented).toBe(false);
  });
});
