<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { onBeforeRouteLeave, onBeforeRouteUpdate } from 'vue-router';
import { debounce } from '@chatwoot/utils';
import { useAlert } from 'dashboard/composables';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import { useNumberFormatter } from 'shared/composables/useNumberFormatter';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';

import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import ConfirmDeleteDialog from '../../components/ConfirmDeleteDialog.vue';
import SourceIndexStatus from '../../components/SourceIndexStatus.vue';

const props = defineProps({
  agent: {
    type: Object,
    required: true,
  },
});

const emit = defineEmits(['knowledgeChanged', 'viewChunks']);

const SOURCE_TYPE = 'qa';
const MAX_QUESTION_LENGTH = 1000;
const MAX_ANSWER_LENGTH = 5000;
// The page size of the knowledge sources API: an agent may have thousands of Q&A, too many to render at once (#337).
const QA_PER_PAGE = 25;
const SEARCH_DEBOUNCE_MS = 300;

const { t } = useI18n();
const { formatFullNumber } = useNumberFormatter();

const items = ref([]);
const searchQuery = ref('');
// The search the shown page was fetched with.
const appliedQuery = ref('');
const currentPage = ref(1);
const totalCount = ref(0);
const isSaving = ref(false);
const isDeleting = ref(false);
const deleteDialogRef = ref(null);
const deletingItem = ref(null);
const discardDialogRef = ref(null);
let resolveDiscard = null;
let newItemCount = 0;

// Only the latest fetch shows: a late page, search, or Q&A of another agent never replaces it.
const { run: runFetch, isPending: isLoading } = useAbortableRequest();

const toItem = source => ({
  key: `qa-${source.id}`,
  id: source.id,
  question: source.title,
  answer: source.content,
  savedQuestion: source.title,
  savedAnswer: source.content,
  index: source.index,
});

const isChanged = item =>
  !item.id ||
  item.question !== item.savedQuestion ||
  item.answer !== item.savedAnswer;
const isComplete = item =>
  Boolean(item.question.trim()) && Boolean(item.answer.trim());

const changedItems = computed(() => items.value.filter(isChanged));
const hasIncompleteChanges = computed(() =>
  changedItems.value.some(item => !isComplete(item))
);
const canSave = computed(
  () =>
    changedItems.value.length > 0 &&
    !hasIncompleteChanges.value &&
    !isSaving.value
);
// The exact count of every Q&A, or of those the search found; the pagination footer rounds it from 1,000 on.
const countLabel = computed(() => {
  const count = formatFullNumber(totalCount.value);
  return appliedQuery.value
    ? t('AI_AGENTS.KNOWLEDGE.QA.FOUND', { count })
    : t('AI_AGENTS.KNOWLEDGE.QA.TOTAL', { count });
});

// The page is set inside the request, before isLoading turns false, so the page before it never renders again in between.
const fetchItems = async () => {
  try {
    await runFetch(async signal => {
      const { data } = await AiAgentKnowledgeAPI.getSources(
        props.agent.id,
        SOURCE_TYPE,
        { query: appliedQuery.value, page: currentPage.value, signal }
      );
      items.value = data.payload.map(toItem);
      totalCount.value = data.meta.count;
    });
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.LOAD_ERROR'));
  }
};

// Resolves whether to go on: at once without unsaved changes, else once staff discard them or cancel.
const confirmDiscard = () => {
  if (!changedItems.value.length) return Promise.resolve(true);
  discardDialogRef.value.open();
  return new Promise(resolve => {
    resolveDiscard = resolve;
  });
};

const settleDiscard = discard => {
  resolveDiscard?.(discard);
  resolveDiscard = null;
};

const discardChanges = () => {
  settleDiscard(true);
  discardDialogRef.value.close();
};

const changePage = async page => {
  if (!(await confirmDiscard())) return;
  currentPage.value = page;
  fetchItems();
};

// A search staff cancel to keep their changes puts the shown search back.
const applySearch = debounce(async () => {
  const query = searchQuery.value.trim();
  if (query === appliedQuery.value) return;
  if (!(await confirmDiscard())) {
    searchQuery.value = appliedQuery.value;
    return;
  }
  appliedQuery.value = query;
  currentPage.value = 1;
  fetchItems();
}, SEARCH_DEBOUNCE_MS);

const addItem = () => {
  newItemCount += 1;
  items.value = [
    {
      key: `new-${newItemCount}`,
      id: null,
      question: '',
      answer: '',
      savedQuestion: '',
      savedAnswer: '',
    },
    ...items.value,
  ];
};

const saveItem = item => {
  const payload = { title: item.question.trim(), content: item.answer.trim() };
  if (item.id) {
    return AiAgentKnowledgeAPI.updateSource(props.agent.id, item.id, payload);
  }
  return AiAgentKnowledgeAPI.createSource(props.agent.id, {
    ...payload,
    source_type: SOURCE_TYPE,
  });
};

// Saved Q&A stay where staff edited them, so a failed one keeps its changes; the API lists a new one first, on page 1.
const saveAll = async () => {
  isSaving.value = true;
  const pending = changedItems.value;
  const results = await Promise.allSettled(pending.map(saveItem));
  const savedByKey = {};
  results.forEach((result, index) => {
    if (result.status === 'fulfilled') {
      savedByKey[pending[index].key] = toItem(result.value.data);
      if (!pending[index].id) totalCount.value += 1;
    }
  });
  items.value = items.value.map(item => savedByKey[item.key] || item);
  const hasFailure = results.some(result => result.status === 'rejected');
  useAlert(
    hasFailure
      ? t('AI_AGENTS.KNOWLEDGE.QA.SAVE_ERROR')
      : t('AI_AGENTS.KNOWLEDGE.QA.SAVE_SUCCESS')
  );
  isSaving.value = false;
  emit('knowledgeChanged');
};

const removeItem = item => {
  items.value = items.value.filter(current => current.key !== item.key);
};

const requestDelete = item => {
  if (!item.id) {
    removeItem(item);
    return;
  }
  deletingItem.value = item;
  deleteDialogRef.value.open();
};

// Deleting the last Q&A of a page shows the page in its place, or the one before it after the last page.
const deleteItem = async () => {
  isDeleting.value = true;
  try {
    await AiAgentKnowledgeAPI.deleteSource(
      props.agent.id,
      deletingItem.value.id
    );
    removeItem(deletingItem.value);
    totalCount.value -= 1;
    deleteDialogRef.value.close();
    useAlert(t('AI_AGENTS.KNOWLEDGE.QA.DELETE_SUCCESS'));
    emit('knowledgeChanged');
    if (!items.value.length && totalCount.value) {
      currentPage.value = Math.min(
        currentPage.value,
        Math.ceil(totalCount.value / QA_PER_PAGE)
      );
      fetchItems();
    }
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.QA.DELETE_ERROR'));
  } finally {
    isDeleting.value = false;
  }
};

onBeforeRouteLeave(confirmDiscard);
onBeforeRouteUpdate(confirmDiscard);

watch(searchQuery, applySearch);
watch(
  () => props.agent.id,
  () => {
    appliedQuery.value = '';
    searchQuery.value = '';
    currentPage.value = 1;
    fetchItems();
  },
  { immediate: true }
);
</script>

<template>
  <section class="flex flex-col gap-4">
    <header class="flex flex-wrap items-start justify-between gap-3">
      <div class="flex flex-col gap-1 min-w-0">
        <h2 class="text-heading-2 text-n-slate-12">
          {{ t('AI_AGENTS.KNOWLEDGE.QA.TITLE') }}
        </h2>
        <p class="max-w-xl text-body-para text-n-slate-11">
          {{ t('AI_AGENTS.KNOWLEDGE.QA.DESCRIPTION') }}
        </p>
      </div>
      <div class="flex items-center gap-2">
        <Button
          :label="t('AI_AGENTS.KNOWLEDGE.QA.ADD')"
          icon="i-lucide-plus"
          color="slate"
          variant="faded"
          @click="addItem"
        />
        <Button
          :label="t('AI_AGENTS.KNOWLEDGE.QA.SAVE')"
          :disabled="!canSave"
          :is-loading="isSaving"
          @click="saveAll"
        />
      </div>
    </header>

    <div class="flex flex-wrap items-center gap-3">
      <Input
        v-model="searchQuery"
        type="search"
        :placeholder="t('AI_AGENTS.KNOWLEDGE.QA.SEARCH_PLACEHOLDER')"
        :custom-input-class="['ltr:!pl-8 rtl:!pr-8']"
        class="flex-1 min-w-48"
      >
        <template #prefix>
          <Icon
            icon="i-lucide-search"
            class="absolute -translate-y-1/2 text-n-slate-11 size-4 top-1/2 ltr:left-2 rtl:right-2"
          />
        </template>
      </Input>
      <span
        v-if="!isLoading"
        data-testid="qa-count"
        class="tabular-nums text-body-main text-n-slate-11"
      >
        {{ countLabel }}
      </span>
    </div>

    <p v-if="hasIncompleteChanges" class="text-label-small text-n-amber-11">
      {{ t('AI_AGENTS.KNOWLEDGE.QA.INCOMPLETE') }}
    </p>

    <div v-if="isLoading" class="flex justify-center py-10">
      <Spinner />
    </div>
    <p
      v-else-if="!items.length"
      class="px-6 py-12 text-center rounded-xl text-body-main text-n-slate-11 outline outline-1 -outline-offset-1 outline-n-weak"
    >
      {{
        appliedQuery
          ? t('AI_AGENTS.KNOWLEDGE.QA.NO_RESULTS')
          : t('AI_AGENTS.KNOWLEDGE.QA.EMPTY')
      }}
    </p>

    <template v-else>
      <article
        v-for="item in items"
        :key="item.key"
        class="flex flex-col gap-3 p-5 rounded-xl bg-n-solid-2 outline outline-1 -outline-offset-1"
        :class="isChanged(item) ? 'outline-n-brand' : 'outline-n-container'"
      >
        <TextArea
          :id="`ai-agent-${item.key}-question`"
          v-model="item.question"
          :label="t('AI_AGENTS.KNOWLEDGE.QA.QUESTION')"
          :placeholder="t('AI_AGENTS.KNOWLEDGE.QA.QUESTION_PLACEHOLDER')"
          :max-length="MAX_QUESTION_LENGTH"
          show-character-count
          auto-height
          resize
          min-height="3rem"
        />
        <TextArea
          :id="`ai-agent-${item.key}-answer`"
          v-model="item.answer"
          :label="t('AI_AGENTS.KNOWLEDGE.QA.ANSWER')"
          :placeholder="t('AI_AGENTS.KNOWLEDGE.QA.ANSWER_PLACEHOLDER')"
          :max-length="MAX_ANSWER_LENGTH"
          show-character-count
          auto-height
          resize
          min-height="4rem"
        />
        <div class="flex justify-end gap-1">
          <SourceIndexStatus v-if="item.index" :index="item.index" />
          <Button
            v-if="item.id"
            v-tooltip.top="
              t('AI_AGENTS.KNOWLEDGE.CHUNKS.VIEW', {
                title: item.savedQuestion,
              })
            "
            :aria-label="
              t('AI_AGENTS.KNOWLEDGE.CHUNKS.VIEW', {
                title: item.savedQuestion,
              })
            "
            icon="i-lucide-layers"
            color="slate"
            variant="ghost"
            size="sm"
            @click="
              emit('viewChunks', { id: item.id, title: item.savedQuestion })
            "
          />
          <Button
            v-tooltip.top="t('AI_AGENTS.KNOWLEDGE.QA.DELETE')"
            :aria-label="t('AI_AGENTS.KNOWLEDGE.QA.DELETE')"
            icon="i-lucide-trash-2"
            color="ruby"
            variant="ghost"
            size="sm"
            @click="requestDelete(item)"
          />
        </div>
      </article>
    </template>

    <PaginationFooter
      v-if="totalCount > QA_PER_PAGE"
      :current-page="currentPage"
      :total-items="totalCount"
      :items-per-page="QA_PER_PAGE"
      @update:current-page="changePage"
    />

    <ConfirmDeleteDialog
      ref="deleteDialogRef"
      :title="t('AI_AGENTS.KNOWLEDGE.QA.DELETE_TITLE')"
      :description="t('AI_AGENTS.KNOWLEDGE.QA.DELETE_DESCRIPTION')"
      :is-loading="isDeleting"
      @confirm="deleteItem"
    />
    <Dialog
      ref="discardDialogRef"
      type="alert"
      :title="t('AI_AGENTS.KNOWLEDGE.QA.DISCARD_TITLE')"
      :description="t('AI_AGENTS.KNOWLEDGE.QA.DISCARD_DESCRIPTION')"
      :confirm-button-label="t('AI_AGENTS.KNOWLEDGE.QA.DISCARD_CONFIRM')"
      @confirm="discardChanges"
      @close="settleDiscard(false)"
    />
  </section>
</template>
