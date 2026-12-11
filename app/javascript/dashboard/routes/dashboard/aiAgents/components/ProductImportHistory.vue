<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';

import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import ProductImportRows from './ProductImportRows.vue';

// The confirmed product imports of an AI agent, newest first a page at a time, each with who confirmed it, when, and the
// count of each result, and opened to the result of each row. The file itself is not kept.
const props = defineProps({
  agentId: {
    type: Number,
    required: true,
  },
  currency: {
    type: String,
    required: true,
  },
});

// The page size of the product imports API.
const IMPORTS_PER_PAGE = 25;
const STATUS_LABELS = Object.freeze({
  queued: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.STATUSES.QUEUED',
  processing: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.STATUSES.PROCESSING',
  completed: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.STATUSES.COMPLETED',
  failed: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.STATUSES.FAILED',
});
const RESULT_LABELS = Object.freeze({
  created: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.CREATED',
  updated: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.UPDATED',
  unchanged: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.UNCHANGED',
  invalid: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.INVALID',
  skipped: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.SKIPPED',
  conflict: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.CONFLICT',
  failed: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.FAILED',
});

const { t, locale } = useI18n();
const { run, abort, isPending } = useAbortableRequest();

const dialogRef = ref(null);
const imports = ref([]);
const totalCount = ref(0);
const currentPage = ref(1);
// The import opened, with its rows.
const selected = ref(null);
const hasError = ref(false);

const formatTime = seconds =>
  new Intl.DateTimeFormat(locale.value, {
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(new Date(seconds * 1000));

const byline = productImport =>
  t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.BY', {
    actor:
      productImport.user?.name ||
      t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.UNKNOWN_ACTOR'),
    time: formatTime(productImport.confirmed_at || productImport.created_at),
  });

const statusLabel = status => t(STATUS_LABELS[status]);

// The count of each result of the import.
const counts = productImport =>
  Object.entries(productImport.summary.result || {})
    .map(([status, count]) =>
      t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.COUNT', {
        status: t(RESULT_LABELS[status]),
        count,
      })
    )
    .join(' · ');

const items = computed(() =>
  imports.value.map(productImport => ({
    id: productImport.id,
    filename: productImport.filename,
    byline: byline(productImport),
    status: statusLabel(productImport.status),
    counts: counts(productImport),
  }))
);

const load = async request => {
  hasError.value = false;
  try {
    return await run(request);
  } catch {
    hasError.value = true;
    return null;
  }
};

const fetchPage = async page => {
  currentPage.value = page;
  const data = await load(async signal => {
    const response = await AiAgentKnowledgeAPI.getProductImports(
      props.agentId,
      { page, signal }
    );
    return response.data;
  });
  if (!data) return;
  imports.value = data.payload;
  totalCount.value = data.meta.count;
};

const openImport = async id => {
  const data = await load(async signal => {
    const response = await AiAgentKnowledgeAPI.getProductImport(
      props.agentId,
      id,
      { signal }
    );
    return response.data;
  });
  if (data) selected.value = data;
};

const open = () => {
  imports.value = [];
  selected.value = null;
  dialogRef.value.open();
  fetchPage(1);
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.TITLE')"
    :description="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.DESCRIPTION')"
    :cancel-button-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.CLOSE')"
    :show-confirm-button="false"
    width="3xl"
    overflow-y-auto
    @close="abort"
  >
    <div v-if="isPending" class="flex justify-center py-6">
      <Spinner />
    </div>
    <p v-else-if="hasError" class="text-body-main text-n-ruby-11">
      {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.LOAD_ERROR') }}
    </p>
    <div v-else-if="selected" class="flex flex-col gap-3">
      <div>
        <Button
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.BACK')"
          icon="i-lucide-arrow-left"
          color="slate"
          variant="ghost"
          size="sm"
          type="button"
          @click="selected = null"
        />
      </div>
      <p class="text-body-main text-n-slate-12" data-testid="import-detail">
        {{
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.SUMMARY', {
            filename: selected.filename,
            rows: selected.summary.rows,
            groups: selected.summary.groups,
          })
        }}
      </p>
      <p class="text-label-small text-n-slate-11">
        {{
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.DETAIL', {
            byline: byline(selected),
            status: statusLabel(selected.status),
          })
        }}
      </p>
      <ProductImportRows
        :rows="selected.rows"
        :groups="selected.groups"
        :currency="currency"
      />
    </div>
    <p v-else-if="!items.length" class="text-body-main text-n-slate-11">
      {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY.EMPTY') }}
    </p>
    <div v-else class="flex flex-col gap-3">
      <ul class="flex flex-col divide-y divide-n-weak list-none">
        <li v-for="item in items" :key="item.id">
          <button
            type="button"
            class="flex flex-col w-full gap-1 py-3 text-start hover:bg-n-alpha-1"
            data-testid="import-entry"
            @click="openImport(item.id)"
          >
            <span class="flex flex-wrap items-baseline justify-between gap-2">
              <span class="text-body-main text-n-slate-12 break-all">
                {{ item.filename }}
              </span>
              <span class="text-label-small text-n-slate-11">
                {{ item.status }}
              </span>
            </span>
            <span class="text-label-small text-n-slate-11">
              {{ item.byline }}
            </span>
            <span v-if="item.counts" class="text-body-main text-n-slate-11">
              {{ item.counts }}
            </span>
          </button>
        </li>
      </ul>
      <!-- The buttons of the footer would submit the form of the dialog around it. -->
      <div v-if="totalCount > IMPORTS_PER_PAGE" @click.prevent>
        <PaginationFooter
          :current-page="currentPage"
          :total-items="totalCount"
          :items-per-page="IMPORTS_PER_PAGE"
          @update:current-page="fetchPage"
        />
      </div>
    </div>
  </Dialog>
</template>
