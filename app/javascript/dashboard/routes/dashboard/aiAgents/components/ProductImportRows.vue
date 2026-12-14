<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';

import Button from 'dashboard/components-next/button/Button.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';

// The rows of a product import (see AiAgent::ProductImport), each with its status in the preview, or its result once the
// import is saved, its errors, and the changes it makes, filtered by status a page at a time. A row of a group that could
// not be saved shows why, from its group.
const props = defineProps({
  rows: {
    type: Array,
    required: true,
  },
  groups: {
    type: Array,
    default: () => [],
  },
  currency: {
    type: String,
    required: true,
  },
});

const ROWS_PER_PAGE = 50;
// What a field without a value shows.
const EMPTY_VALUE = '-';
// By status, in the order of the filters: those of a preview and the results of a saved import (see
// AiAgents::Catalog::ImportExecutor), saved before not saved.
const STATUS_LABELS = Object.freeze({
  create: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.CREATE',
  created: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.CREATED',
  update: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.UPDATE',
  updated: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.UPDATED',
  unchanged: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.UNCHANGED',
  invalid: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.INVALID',
  skipped: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.SKIPPED',
  conflict: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.CONFLICT',
  failed: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.STATUSES.FAILED',
});
const STATUS_CLASSES = Object.freeze({
  create: 'bg-n-teal-3 text-n-teal-11',
  created: 'bg-n-teal-3 text-n-teal-11',
  update: 'bg-n-blue-3 text-n-blue-11',
  updated: 'bg-n-blue-3 text-n-blue-11',
  unchanged: 'bg-n-slate-3 text-n-slate-11',
  skipped: 'bg-n-amber-3 text-n-amber-11',
  conflict: 'bg-n-amber-3 text-n-amber-11',
  invalid: 'bg-n-ruby-3 text-n-ruby-11',
  failed: 'bg-n-ruby-3 text-n-ruby-11',
});
const FIELD_LABELS = Object.freeze({
  product_type: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPE',
  parent_sku: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.PARENT_SKU',
  sku: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU',
  name: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.NAME',
  variant_name: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME',
  description: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.DESCRIPTION',
  brand: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND',
  category: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CATEGORY',
  price: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE',
  price_type: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPE',
  price_unit: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_UNIT',
  stock: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.STOCK',
  bonus: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BONUS',
});
const PRICE_TYPE_LABELS = Object.freeze({
  fixed: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.FIXED',
  starting_from: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.STARTING_FROM',
  negotiable: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.NEGOTIABLE',
  contact_for_price:
    'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.CONTACT_FOR_PRICE',
});

const { t, locale } = useI18n();

// The status shown, none for all of them.
const statusFilter = ref(null);
const currentPage = ref(1);

const statusOf = row => row.result || row.status;
const statusLabel = status => t(STATUS_LABELS[status]);

const counts = computed(() =>
  props.rows.reduce((tally, row) => {
    const status = statusOf(row);
    return { ...tally, [status]: (tally[status] || 0) + 1 };
  }, {})
);
const filters = computed(() => [
  { status: null, count: props.rows.length },
  ...Object.keys(STATUS_LABELS)
    .filter(status => counts.value[status])
    .map(status => ({
      status,
      count: counts.value[status],
    })),
]);
const filteredRows = computed(() =>
  statusFilter.value
    ? props.rows.filter(row => statusOf(row) === statusFilter.value)
    : props.rows
);
const pageRows = computed(() =>
  filteredRows.value.slice(
    (currentPage.value - 1) * ROWS_PER_PAGE,
    currentPage.value * ROWS_PER_PAGE
  )
);

watch([statusFilter, () => props.rows], () => {
  currentPage.value = 1;
});

const fieldLabel = field => t(FIELD_LABELS[field] || field);

const formatValue = (field, value) => {
  if (value === null || value === undefined || value === '') return EMPTY_VALUE;
  if (field === 'price') {
    return new Intl.NumberFormat(locale.value, {
      style: 'currency',
      currency: props.currency,
    }).format(Number(value));
  }
  if (field === 'stock')
    return new Intl.NumberFormat(locale.value).format(value);
  if (field === 'price_type') return t(PRICE_TYPE_LABELS[value]);
  return value;
};

const errorLine = ({ field, message }) =>
  field
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FIELD_ERROR', {
        field: fieldLabel(field),
        message,
      })
    : message;

// A new product lists the values it gets; a changed one, each change before and after.
const changeLine = (row, { field, from, to }) =>
  row.status === 'create'
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FIELD_VALUE', {
        field: fieldLabel(field),
        value: formatValue(field, to),
      })
    : t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FIELD_CHANGE', {
        field: fieldLabel(field),
        from: formatValue(field, from),
        to: formatValue(field, to),
      });

const items = computed(() =>
  pageRows.value.map(row => {
    const status = statusOf(row);
    const values = row.values || {};
    return {
      row: row.row,
      status,
      sku: values.sku || EMPTY_VALUE,
      parentSku: values.parent_sku,
      name: values.name || values.variant_name,
      errors: (row.errors || []).map(errorLine),
      groupMessage: ['conflict', 'failed'].includes(status)
        ? props.groups[row.group]?.result?.message
        : null,
      // A row that was not saved changes nothing, so its changes show only while they are planned or once saved.
      changes: ['invalid', 'skipped', 'conflict', 'failed'].includes(status)
        ? []
        : (row.changes || []).map(change => changeLine(row, change)),
    };
  })
);
</script>

<template>
  <div class="flex flex-col gap-3">
    <div class="flex flex-wrap gap-2" role="group">
      <Button
        v-for="filter in filters"
        :key="filter.status || 'all'"
        :label="
          filter.status
            ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FILTER', {
                status: statusLabel(filter.status),
                count: filter.count,
              })
            : t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FILTER_ALL', {
                count: filter.count,
              })
        "
        :aria-pressed="statusFilter === filter.status"
        data-testid="import-filter"
        type="button"
        :color="statusFilter === filter.status ? 'blue' : 'slate'"
        :variant="statusFilter === filter.status ? 'solid' : 'faded'"
        size="xs"
        @click="statusFilter = filter.status"
      />
    </div>
    <ul class="flex flex-col divide-y divide-n-weak list-none">
      <li
        v-for="item in items"
        :key="item.row"
        data-testid="import-row"
        class="flex flex-col gap-1 py-3"
      >
        <div class="flex flex-wrap items-center gap-x-3 gap-y-1">
          <span class="text-label-small text-n-slate-11 shrink-0">
            {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.ROW', { row: item.row }) }}
          </span>
          <span
            class="px-2 py-0.5 rounded-md text-label-small shrink-0"
            :class="STATUS_CLASSES[item.status]"
          >
            {{ statusLabel(item.status) }}
          </span>
          <span class="font-mono text-body-main text-n-slate-12 break-all">
            {{ item.sku }}
          </span>
          <span
            v-if="item.parentSku"
            class="text-label-small text-n-slate-11 break-all"
          >
            {{
              t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.OF_PARENT', {
                sku: item.parentSku,
              })
            }}
          </span>
          <span
            v-if="item.name"
            class="text-body-main text-n-slate-11 break-words min-w-0"
          >
            {{ item.name }}
          </span>
        </div>
        <ul
          v-if="item.errors.length"
          class="flex flex-col gap-0.5 list-none ps-1"
        >
          <li
            v-for="(error, index) in item.errors"
            :key="index"
            class="break-words text-body-main text-n-ruby-11"
          >
            {{ error }}
          </li>
        </ul>
        <p
          v-else-if="item.status === 'skipped'"
          class="text-body-main text-n-amber-11 ps-1"
        >
          {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.SKIPPED_NOTE') }}
        </p>
        <p
          v-else-if="item.groupMessage"
          class="break-words text-body-main text-n-ruby-11 ps-1"
        >
          {{ item.groupMessage }}
        </p>
        <ul
          v-if="item.changes.length"
          class="flex flex-col gap-0.5 list-none ps-1"
        >
          <li
            v-for="(change, index) in item.changes"
            :key="index"
            class="break-words whitespace-pre-wrap text-body-main text-n-slate-11"
          >
            {{ change }}
          </li>
        </ul>
      </li>
    </ul>
    <!-- The buttons of the footer would submit the form of the dialog around it, which confirms it. -->
    <div v-if="filteredRows.length > ROWS_PER_PAGE" @click.prevent>
      <PaginationFooter
        :current-page="currentPage"
        :total-items="filteredRows.length"
        :items-per-page="ROWS_PER_PAGE"
        @update:current-page="page => (currentPage = page)"
      />
    </div>
  </div>
</template>
