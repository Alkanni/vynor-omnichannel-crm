<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';

import Button from 'dashboard/components-next/button/Button.vue';
import ComboBox from 'dashboard/components-next/combobox/ComboBox.vue';

// Picks a brand, category, or price unit of a product. Typing a name no option has offers to create it, which the
// parent does (create), as it does Manage options (manage).
const props = defineProps({
  label: {
    type: String,
    required: true,
  },
  // The options of the kind: { id, name }.
  options: {
    type: Array,
    required: true,
  },
});

const emit = defineEmits(['create', 'manage']);

// The id of the option picked, '' for none.
const modelValue = defineModel({ type: [Number, String], default: '' });

const CREATE_VALUE = 'create';

const { t } = useI18n();

const search = ref('');

const comboOptions = computed(() => {
  const name = search.value.trim();
  const term = name.toLowerCase();
  const matches = props.options
    .filter(option => option.name.toLowerCase().includes(term))
    .map(option => ({ value: option.id, label: option.name }));
  const exists = props.options.some(
    option => option.name.toLowerCase() === term
  );
  if (!name || exists) return matches;

  return [
    {
      value: CREATE_VALUE,
      label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.CREATE', { name }),
    },
    ...matches,
  ];
});

// The options are filtered while searching, so the picked one may be left out of them.
const selectedName = computed(
  () => props.options.find(option => option.id === modelValue.value)?.name
);

const select = value => {
  if (value === CREATE_VALUE) {
    emit('create', search.value.trim());
  } else {
    modelValue.value = value;
  }
  search.value = '';
};
</script>

<template>
  <div class="flex flex-col min-w-0 gap-1">
    <div class="flex items-center justify-between gap-2">
      <span class="mb-0.5 text-heading-3 text-n-slate-12">{{ label }}</span>
      <Button
        type="button"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.MANAGE')"
        variant="link"
        size="xs"
        @click="emit('manage')"
      />
    </div>
    <ComboBox
      :model-value="modelValue"
      :options="comboOptions"
      :placeholder="t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.PLACEHOLDER')"
      :display-label="selectedName"
      :search-placeholder="
        t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.SEARCH_PLACEHOLDER')
      "
      :empty-state="t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.EMPTY')"
      use-api-results
      @update:model-value="select"
      @search="search = $event"
      @open="search = ''"
    />
  </div>
</template>
