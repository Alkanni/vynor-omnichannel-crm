<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';

import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import ProductOptionSelect from './ProductOptionSelect.vue';

// The price type, price, price unit, stock, and bonus of a simple product or a variant. Creating or managing a price unit
// is left to the parent (createUnit, manageUnits), which keeps the options.
const props = defineProps({
  // Prefix of the ids of the inputs, unique in the form.
  idPrefix: {
    type: String,
    required: true,
  },
  // The price unit options: { id, name }.
  priceUnits: {
    type: Array,
    required: true,
  },
  // ISO 4217 code of the prices, blank until the product list has loaded.
  currency: {
    type: String,
    default: '',
  },
});

const emit = defineEmits(['createUnit', 'manageUnits']);

const priceType = defineModel('priceType', { type: String, required: true });
const price = defineModel('price', { type: [Number, String], default: '' });
// The id of the price unit, '' for none.
const priceUnitId = defineModel('priceUnitId', {
  type: [Number, String],
  default: '',
});
// Blank when the stock is not recorded.
const stock = defineModel('stock', { type: [Number, String], default: '' });
const bonus = defineModel('bonus', { type: String, default: '' });

const MAX_TEXT_LENGTH = 5000;
const CONTACT_FOR_PRICE = 'contact_for_price';

const { t } = useI18n();

const priceTypes = computed(() => [
  {
    value: 'fixed',
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.FIXED'),
  },
  {
    value: 'starting_from',
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.STARTING_FROM'),
  },
  {
    value: 'negotiable',
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.NEGOTIABLE'),
  },
  {
    value: CONTACT_FOR_PRICE,
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPES.CONTACT_FOR_PRICE'),
  },
]);
const isContactForPrice = computed(() => priceType.value === CONTACT_FOR_PRICE);
const priceLabel = computed(() =>
  props.currency
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_IN_CURRENCY', {
        currency: props.currency,
      })
    : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE')
);

const setPriceType = value => {
  priceType.value = value;
  if (value === CONTACT_FOR_PRICE) price.value = '';
};
</script>

<template>
  <div class="flex flex-col gap-4">
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
      <div class="flex flex-col gap-1">
        <span class="mb-0.5 text-heading-3 text-n-slate-12">
          {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPE') }}
        </span>
        <Select
          :model-value="priceType"
          :options="priceTypes"
          :aria-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPE')"
          @update:model-value="setPriceType"
        />
      </div>
      <Input
        :id="`${idPrefix}-price`"
        v-model="price"
        type="number"
        min="0"
        :disabled="isContactForPrice"
        :label="priceLabel"
      />
      <ProductOptionSelect
        v-model="priceUnitId"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_UNIT')"
        :options="priceUnits"
        @create="emit('createUnit', $event)"
        @manage="emit('manageUnits')"
      />
      <Input
        :id="`${idPrefix}-stock`"
        v-model="stock"
        type="number"
        min="0"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.STOCK')"
      />
    </div>
    <p class="-mt-2 text-label-small text-n-slate-11">
      {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.OPTIONAL_NUMBERS_HINT') }}
    </p>
    <TextArea
      :id="`${idPrefix}-bonus`"
      v-model="bonus"
      :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BONUS')"
      :placeholder="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BONUS_PLACEHOLDER')"
      :max-length="MAX_TEXT_LENGTH"
      show-character-count
      auto-height
      min-height="3rem"
    />
  </div>
</template>
