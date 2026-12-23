import { mount } from '@vue/test-utils';
import { describe, it, expect, vi } from 'vitest';
import SearchSuggestions from '../components/SearchSuggestions.vue';

vi.mock('dashboard/composables/useKeyboardNavigableList', () => ({
  useKeyboardNavigableList: vi.fn(() => ({})),
}));

vi.mock('shared/composables/useMessageFormatter', () => ({
  useMessageFormatter: () => ({
    highlightContent: content => content,
    getPlainText: content => content,
  }),
}));

describe('SearchSuggestions', () => {
  it('renders suggestion links from the backend-provided link field', () => {
    const wrapper = mount(SearchSuggestions, {
      props: {
        items: [
          {
            id: 1,
            title: 'Chatwoot Glossary',
            content: 'Access Token',
            link: '/hc/user-guide/articles/1677141565-chatwoot-glossary',
          },
        ],
        isLoading: false,
        searchTerm: 'chatwoot',
      },
      global: {
        directives: {
          dompurifyHtml: (element, binding) => {
            element.innerHTML = binding.value;
          },
        },
      },
    });

    expect(wrapper.find('a').attributes('href')).toBe(
      '/hc/user-guide/articles/1677141565-chatwoot-glossary'
    );
  });

  it('shows the error text instead of "no results" when the search failed', () => {
    const wrapper = mount(SearchSuggestions, {
      props: {
        items: [],
        isLoading: false,
        hasError: true,
        emptyPlaceholder: 'No results found.',
        errorPlaceholder: 'Could not load search results.',
      },
      global: { directives: { dompurifyHtml: {} } },
    });

    expect(wrapper.text()).toContain('Could not load search results.');
    expect(wrapper.text()).not.toContain('No results found.');
  });

  it('still says nothing was found after a successful empty search', () => {
    const wrapper = mount(SearchSuggestions, {
      props: {
        items: [],
        isLoading: false,
        emptyPlaceholder: 'No results found.',
        errorPlaceholder: 'Could not load search results.',
      },
      global: { directives: { dompurifyHtml: {} } },
    });

    expect(wrapper.text()).toContain('No results found.');
    expect(wrapper.text()).not.toContain('Could not load search results.');
  });
});
