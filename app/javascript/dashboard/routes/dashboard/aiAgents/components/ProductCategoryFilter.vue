<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

import Button from 'dashboard/components-next/button/Button.vue';
import { UNCATEGORIZED } from '../constants';

// Picks the products the list shows by category (#321): all of them (''), those of a category (its id), or those without
// one (UNCATEGORIZED), each chip with the count of the products the list has there. Every category is a chip, an empty one
// too, so a new category can be opened and filled; the products without one get a chip while there are some.
const props = defineProps({
  // The categories of the AI agent: { id, name }.
  categories: {
    type: Array,
    required: true,
  },
  // The count of the products of each category by its id, and of those without one by UNCATEGORIZED.
  counts: {
    type: Object,
    required: true,
  },
});

const emit = defineEmits(['manage']);

const category = defineModel({ type: [String, Number], default: '' });

const { t } = useI18n();

const countOf = key => props.counts[key] || 0;

const chips = computed(() => {
  const total = Object.values(props.counts).reduce(
    (sum, count) => sum + count,
    0
  );
  return [
    {
      value: '',
      label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.CATEGORY_FILTER.ALL', {
        count: total,
      }),
    },
    ...props.categories.map(each => ({
      value: each.id,
      label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.CATEGORY_FILTER.ITEM', {
        name: each.name,
        count: countOf(each.id),
      }),
    })),
    ...(countOf(UNCATEGORIZED) || category.value === UNCATEGORIZED
      ? [
          {
            value: UNCATEGORIZED,
            label: t(
              'AI_AGENTS.KNOWLEDGE.PRODUCT.CATEGORY_FILTER.UNCATEGORIZED',
              { count: countOf(UNCATEGORIZED) }
            ),
          },
        ]
      : []),
  ];
});
</script>

<template>
  <div
    role="group"
    :aria-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.CATEGORY_FILTER.LABEL')"
    class="flex items-center min-w-0 gap-2 p-1 -m-1 overflow-x-auto no-scrollbar"
  >
    <Button
      v-for="chip in chips"
      :key="chip.value"
      :label="chip.label"
      :aria-pressed="category === chip.value"
      variant="outline"
      :color="category === chip.value ? 'blue' : 'slate'"
      size="sm"
      data-testid="category-chip"
      class="shrink-0 !h-7 !px-2"
      :class="{ 'text-n-slate-11': category !== chip.value }"
      @click="category = chip.value"
    />
    <Button
      :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.CATEGORY_FILTER.MANAGE')"
      icon="i-lucide-settings-2"
      variant="ghost"
      color="slate"
      size="sm"
      data-testid="manage-categories"
      class="shrink-0 !h-7 !px-2"
      @click="emit('manage')"
    />
  </div>
</template>
