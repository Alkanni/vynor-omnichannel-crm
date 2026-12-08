<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';

import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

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

// What a field without a value shows.
const EMPTY_VALUE = '-';
// The fields an entry lists (see AiAgent::Product::HISTORY_FIELDS), besides archived_at, which the entry's summary names
// instead. The product type and the variable product of a variant are set on create, which leaves them out, and changed
// only by a convert or a move.
const CHANGED_ONLY_FIELDS = ['product_type', 'parent_id'];
const FIELD_LABELS = Object.freeze({
  product_type: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPE',
  parent_id: 'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.PARENT',
  sku: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU',
  name: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.NAME',
  variant_name: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME',
  description: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.DESCRIPTION',
  brand_id: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND',
  category_id: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CATEGORY',
  price: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE',
  price_type: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPE',
  price_unit_id: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_UNIT',
  stock: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.STOCK',
  bonus: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BONUS',
});
const PRODUCT_TYPE_LABELS = Object.freeze({
  simple: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPES.SIMPLE',
  variable: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPES.VARIABLE',
});
const PRICE_TYPE_LABELS = Object.freeze({
  fixed: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.FIXED',
  starting_from: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.STARTING_FROM',
  negotiable: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.NEGOTIABLE',
  contact_for_price:
    'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.CONTACT_FOR_PRICE',
});
// By the action of an entry, or by its comment for an archive, a restore, a convert, or a move (see
// AiAgents::Catalog::Lifecycle).
const SUMMARIES = Object.freeze({
  create: 'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.CREATED',
  update: 'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.UPDATED',
  archive: 'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.ARCHIVED',
  restore: 'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.RESTORED',
  convert: 'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.CONVERTED',
  move: 'AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.MOVED',
});

const { t, locale } = useI18n();
const { run, abort, isPending } = useAbortableRequest();

const dialogRef = ref(null);
const product = ref(null);
const entries = ref([]);
const hasError = ref(false);

const formatValue = (field, value) => {
  if (value === null || value === '') return EMPTY_VALUE;
  if (field === 'price') {
    return new Intl.NumberFormat(locale.value, {
      style: 'currency',
      currency: props.currency,
    }).format(Number(value));
  }
  if (field === 'stock') {
    return new Intl.NumberFormat(locale.value).format(value);
  }
  if (field === 'price_type') return t(PRICE_TYPE_LABELS[value]);
  if (field === 'product_type') return t(PRODUCT_TYPE_LABELS[value]);
  return value;
};

const formatTime = time =>
  new Intl.DateTimeFormat(locale.value, {
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(new Date(time));

const targetName = target =>
  target.id === product.value.id
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.THE_PRODUCT')
    : t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.VARIANT_TARGET', {
        name: target.variant_name,
        sku: target.sku,
      });

const items = computed(() =>
  entries.value.map(entry => ({
    id: entry.id,
    summary: t(
      SUMMARIES[SUMMARIES[entry.comment] ? entry.comment : entry.action],
      {
        actor:
          entry.actor?.name ||
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.UNKNOWN_ACTOR'),
        target: targetName(entry.target),
      }
    ),
    time: formatTime(entry.created_at),
    createdAt: entry.created_at,
    // A created product lists the fields it was given; a change, each changed field before and after.
    lines: entry.changes
      .filter(({ field, to }) => {
        if (!FIELD_LABELS[field]) return false;
        if (entry.action !== 'create') return true;
        return !CHANGED_ONLY_FIELDS.includes(field) && to !== null && to !== '';
      })
      .map(({ field, from, to }) =>
        entry.action === 'create'
          ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_VALUE', {
              field: t(FIELD_LABELS[field]),
              value: formatValue(field, to),
            })
          : t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE', {
              field: t(FIELD_LABELS[field]),
              from: formatValue(field, from),
              to: formatValue(field, to),
            })
      ),
  }))
);

const open = async selected => {
  product.value = selected;
  entries.value = [];
  hasError.value = false;
  dialogRef.value.open();
  try {
    const data = await run(async signal => {
      const response = await AiAgentKnowledgeAPI.getProductHistory(
        props.agentId,
        selected.id,
        { signal }
      );
      return response.data;
    });
    if (!data) return;
    entries.value = data.payload;
  } catch {
    hasError.value = true;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="
      t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.TITLE', { name: product?.name })
    "
    :description="t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.DESCRIPTION')"
    :cancel-button-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.CLOSE')"
    :show-confirm-button="false"
    width="2xl"
    overflow-y-auto
    @close="abort"
  >
    <div v-if="isPending" class="flex justify-center py-6">
      <Spinner />
    </div>
    <p v-else-if="hasError" class="text-body-main text-n-ruby-11">
      {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.LOAD_ERROR') }}
    </p>
    <p v-else-if="!items.length" class="text-body-main text-n-slate-11">
      {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.EMPTY') }}
    </p>
    <ol v-else class="flex flex-col gap-4 list-none">
      <li
        v-for="item in items"
        :key="item.id"
        data-testid="history-entry"
        class="flex flex-col gap-1 border-s-2 border-n-strong ps-3"
      >
        <div
          class="flex flex-wrap items-baseline justify-between gap-x-3 gap-y-1"
        >
          <span class="text-body-main text-n-slate-12">{{ item.summary }}</span>
          <time
            :datetime="item.createdAt"
            class="text-label-small text-n-slate-11"
          >
            {{ item.time }}
          </time>
        </div>
        <ul class="flex flex-col gap-0.5 list-none">
          <li
            v-for="(line, index) in item.lines"
            :key="index"
            class="break-words whitespace-pre-wrap text-body-main text-n-slate-11"
          >
            {{ line }}
          </li>
        </ul>
      </li>
    </ol>
  </Dialog>
</template>
