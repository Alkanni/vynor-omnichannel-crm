<script>
import SearchResultItem from './ArticleSearchResultItem.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';

export default {
  name: 'SearchResults',
  components: {
    SearchResultItem,
    NextButton,
  },
  props: {
    articles: {
      type: Array,
      default: () => [],
    },
    isLoading: {
      type: Boolean,
      default: false,
    },
    hasError: {
      type: Boolean,
      default: false,
    },
    searchQuery: {
      type: String,
      default: '',
    },
  },
  emits: ['preview', 'insert', 'retry'],
  computed: {
    showNoResults() {
      return this.searchQuery && this.articles.length === 0;
    },
  },
  methods: {
    handlePreview(id) {
      this.$emit('preview', id);
    },
    handleInsert(id) {
      this.$emit('insert', id);
    },
  },
};
</script>

<template>
  <div
    class="flex justify-end h-full gap-1 py-4 overflow-y-auto bg-n-background"
  >
    <div class="flex flex-col w-full gap-1">
      <div
        v-if="isLoading"
        class="text-center flex items-center justify-center px-4 py-8 text-n-slate-10 text-sm"
      >
        {{ $t('HELP_CENTER.ARTICLE_SEARCH_RESULT.SEARCH_LOADER') }}
      </div>
      <div
        v-else-if="hasError"
        class="flex flex-col items-center justify-center gap-3 px-4 py-8 text-center text-sm text-n-ruby-11"
      >
        {{ $t('HELP_CENTER.ARTICLE_SEARCH_RESULT.LOAD_ERROR') }}
        <NextButton
          :label="$t('HELP_CENTER.ARTICLE_SEARCH_RESULT.RETRY')"
          icon="i-lucide-refresh-cw"
          ruby
          sm
          faded
          @click="$emit('retry')"
        />
      </div>
      <div
        v-else-if="showNoResults"
        class="text-center flex items-center justify-center px-4 py-8 text-n-slate-10 text-sm"
      >
        {{ $t('HELP_CENTER.ARTICLE_SEARCH_RESULT.NO_RESULT') }}
      </div>
      <template v-else>
        <SearchResultItem
          v-for="article in articles"
          :id="article.id"
          :key="article.id"
          :title="article.title"
          :body="article.content"
          :url="article.url"
          :category="article.category.name"
          :locale="article.localeName"
          @preview="handlePreview"
          @insert="handleInsert"
        />
      </template>
    </div>
  </div>
</template>
