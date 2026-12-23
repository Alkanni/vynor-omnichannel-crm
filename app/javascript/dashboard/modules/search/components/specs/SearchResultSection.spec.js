import { mount } from '@vue/test-utils';
import SearchResultSection from '../SearchResultSection.vue';

const mountSection = props =>
  mount(SearchResultSection, {
    props: { title: 'Messages', query: 'jane', isFetching: false, ...props },
    global: {
      mocks: { $t: (key, params) => `${key} ${JSON.stringify(params ?? {})}` },
      stubs: { WootLoadingState: true },
    },
  });

describe('SearchResultSection', () => {
  it('shows the failure with a retry instead of "no results"', async () => {
    const wrapper = mountSection({ empty: true, hasError: true });

    expect(wrapper.text()).toContain('SEARCH.ERROR_STATE');
    expect(wrapper.text()).not.toContain('SEARCH.EMPTY_STATE');

    await wrapper.find('button').trigger('click');
    expect(wrapper.emitted('retry')).toHaveLength(1);
  });

  it('keeps the loaded records above the failure of a later page', () => {
    const wrapper = mount(SearchResultSection, {
      props: {
        title: 'Messages',
        empty: false,
        hasError: true,
        isFetching: false,
      },
      slots: { default: '<ul><li>loaded record</li></ul>' },
      global: { mocks: { $t: key => key }, stubs: { WootLoadingState: true } },
    });

    expect(wrapper.text()).toContain('loaded record');
    expect(wrapper.text()).toContain('SEARCH.ERROR_STATE');
  });

  it('still says nothing was found when the search succeeded empty', () => {
    const wrapper = mountSection({ empty: true, hasError: false });

    expect(wrapper.text()).toContain('SEARCH.EMPTY_STATE');
    expect(wrapper.text()).not.toContain('SEARCH.ERROR_STATE');
    expect(wrapper.find('button').exists()).toBe(false);
  });
});
