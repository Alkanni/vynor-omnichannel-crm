import { flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import axios from 'axios';
import { useAlert } from 'dashboard/composables';
import csat from 'dashboard/store/modules/csat';
import CsatResponses from '../CsatResponses.vue';
import CsatMetrics from '../components/CsatMetrics.vue';
import CsatTable from '../components/CsatTable.vue';

vi.mock('dashboard/composables', () => ({
  useAlert: vi.fn(),
  useTrack: vi.fn(),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/useAccount', () => ({
  useAccount: () => ({
    isCloudFeatureEnabled: () => false,
    isOnChatwootCloud: { value: false },
  }),
}));
global.axios = axios;
vi.mock('axios');

const FIRST_METRICS = {
  total_count: 29,
  ratings_count: { 1: 10, 2: 10, 3: 3, 4: 3, 5: 3 },
  total_sent_messages_count: 120,
};
const FIRST_ROWS = [
  {
    id: 1,
    rating: 5,
    feedback_message: 'Great help',
    contact: { id: 1, name: 'Jane' },
    conversation_id: 1,
    created_at: 1766400000,
  },
];

// The CSAT API: metrics and responses share csat_survey_responses, so route by path.
const respond = ({ metrics, rows }) => {
  axios.get.mockImplementation(url => {
    const body = url.includes('metrics') ? metrics : rows;
    return body instanceof Error
      ? Promise.reject(body)
      : Promise.resolve({ data: body });
  });
};

const mountPage = () =>
  mount(CsatResponses, {
    global: {
      plugins: [
        createStore({
          getters: {
            getCurrentAccountId: () => 1,
            'accounts/isFeatureEnabledonAccount': () => () => false,
          },
          actions: { 'agents/get': () => {} },
          modules: {
            csat: {
              ...csat,
              state: () => JSON.parse(JSON.stringify(csat.state)),
            },
          },
        }),
      ],
      mocks: { $t: key => key },
      directives: { tooltip: {} },
      stubs: {
        ReportHeader: { template: '<div><slot /></div>' },
        CsatFilters: true,
        CsatRatingDistribution: true,
        CsatContactCell: true,
        CsatExpandedRow: true,
        UserAvatarWithName: true,
        Pagination: true,
      },
    },
  });

const applyFilter = async (wrapper, from) => {
  wrapper.vm.onFilterChange({
    from,
    to: from + 86400,
    selectedAgents: [],
    selectedInbox: null,
    selectedTeam: null,
    selectedRating: null,
  });
  await flushPromises();
};

describe('CsatResponses', () => {
  it("does not show the first filter's numbers or rows when the second filter fails", async () => {
    respond({ metrics: FIRST_METRICS, rows: FIRST_ROWS });
    const wrapper = mountPage();
    await applyFilter(wrapper, 1766000000);

    expect(wrapper.text()).toContain('29');
    expect(wrapper.text()).toContain('Great help');

    respond({ metrics: new Error('500'), rows: new Error('500') });
    await applyFilter(wrapper, 1766100000);

    expect(wrapper.text()).toContain('CSAT_REPORTS.METRICS_LOAD_FAILED');
    expect(wrapper.text()).toContain('CSAT_REPORTS.RESPONSES_LOAD_FAILED');
    expect(wrapper.text()).not.toContain('29');
    expect(wrapper.text()).not.toContain('Great help');
    expect(wrapper.text()).not.toContain('CSAT_REPORTS.NO_RECORDS');
  });

  it('loads the failed part again from its retry button', async () => {
    respond({ metrics: new Error('500'), rows: FIRST_ROWS });
    const wrapper = mountPage();
    await applyFilter(wrapper, 1766000000);
    expect(wrapper.text()).toContain('CSAT_REPORTS.METRICS_LOAD_FAILED');

    respond({ metrics: FIRST_METRICS, rows: FIRST_ROWS });
    await wrapper.findComponent(CsatMetrics).find('button').trigger('click');
    await flushPromises();

    expect(wrapper.text()).not.toContain('CSAT_REPORTS.METRICS_LOAD_FAILED');
    expect(wrapper.text()).toContain('29');
  });

  it('loads the responses again from the table retry button', async () => {
    respond({ metrics: FIRST_METRICS, rows: new Error('500') });
    const wrapper = mountPage();
    await applyFilter(wrapper, 1766000000);
    expect(wrapper.text()).toContain('CSAT_REPORTS.RESPONSES_LOAD_FAILED');

    respond({ metrics: FIRST_METRICS, rows: FIRST_ROWS });
    await wrapper.findComponent(CsatTable).find('button').trigger('click');
    await flushPromises();

    expect(wrapper.text()).not.toContain('CSAT_REPORTS.RESPONSES_LOAD_FAILED');
    expect(wrapper.text()).toContain('Great help');
  });

  it('says so when the download fails, and downloads with the current filters', async () => {
    respond({ metrics: FIRST_METRICS, rows: FIRST_ROWS });
    const wrapper = mountPage();
    await applyFilter(wrapper, 1766000000);
    axios.get.mockRejectedValueOnce(new Error('500'));

    await wrapper.vm.downloadReports();

    const [url, { params }] = axios.get.mock.calls.at(-1);
    expect(url).toContain('download');
    expect(params).toMatchObject({ since: 1766000000, until: 1766086400 });
    expect(useAlert).toHaveBeenCalledWith('CSAT_REPORTS.DOWNLOAD_FAILED');
  });
});
