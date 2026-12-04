<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { debounce } from '@chatwoot/utils';
import { useAlert } from 'dashboard/composables';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';

import Button from 'dashboard/components-next/button/Button.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import ConfirmDeleteDialog from '../../components/ConfirmDeleteDialog.vue';
import ProductFormDialog from '../../components/ProductFormDialog.vue';

const props = defineProps({
  agent: {
    type: Object,
    required: true,
  },
});

const emit = defineEmits(['knowledgeChanged']);

const SEARCH_DEBOUNCE_MS = 300;
// The page size of the products API.
const PRODUCTS_PER_PAGE = 25;

const { t, locale } = useI18n();

const products = ref([]);
const currency = ref('');
const searchQuery = ref('');
const currentPage = ref(1);
const totalCount = ref(0);
const selectedIds = ref([]);
const isLoading = ref(true);
const isDeleting = ref(false);
const deletingIds = ref([]);
// The variable products whose variants are shown.
const expandedIds = ref([]);
const formDialogRef = ref(null);
const deleteDialogRef = ref(null);

const allSelected = computed(
  () =>
    products.value.length > 0 &&
    selectedIds.value.length === products.value.length
);
const someSelected = computed(
  () => selectedIds.value.length > 0 && !allSelected.value
);
const deleteDialogTitle = computed(() => {
  if (deletingIds.value.length === 1) {
    const product = products.value.find(
      item => item.id === deletingIds.value[0]
    );
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE_TITLE', {
      name: product?.name,
    });
  }
  return t('AI_AGENTS.KNOWLEDGE.PRODUCT.BULK_DELETE_TITLE', {
    count: deletingIds.value.length,
  });
});
const deleteDialogDescription = computed(() => {
  if (deletingIds.value.length > 1) {
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.BULK_DELETE_DESCRIPTION');
  }
  const product = products.value.find(item => item.id === deletingIds.value[0]);
  return product?.product_type === 'variable'
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE_VARIABLE_DESCRIPTION')
    : t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE_DESCRIPTION');
});

const formatNumber = value => new Intl.NumberFormat(locale.value).format(value);
const formatPrice = product => {
  if (product.price_type === 'contact_for_price') {
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.PRICE_CONTACT');
  }

  let price = new Intl.NumberFormat(locale.value, {
    style: 'currency',
    currency: currency.value,
  }).format(product.price);
  if (product.price_unit) {
    price = t('AI_AGENTS.KNOWLEDGE.PRODUCT.PRICE_PER_UNIT', {
      price,
      unit: product.price_unit.name,
    });
  }
  if (product.price_type === 'starting_from') {
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.PRICE_STARTING_FROM', { price });
  }
  if (product.price_type === 'negotiable') {
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.PRICE_NEGOTIABLE', { price });
  }
  return price;
};

const fetchProducts = async () => {
  isLoading.value = true;
  try {
    const { data } = await AiAgentKnowledgeAPI.getProducts(props.agent.id, {
      query: searchQuery.value.trim(),
      page: currentPage.value,
    });
    products.value = data.payload;
    currency.value = data.currency;
    totalCount.value = data.meta.count;
    // Deleting the last products of the last page leaves it empty.
    if (!data.payload.length && currentPage.value > 1) {
      currentPage.value -= 1;
      await fetchProducts();
      return;
    }
    const ids = new Set(data.payload.map(product => product.id));
    selectedIds.value = selectedIds.value.filter(id => ids.has(id));
    // A search may match a variant, so the variants of the variable products it finds are shown.
    if (searchQuery.value.trim()) {
      expandedIds.value = data.payload
        .filter(product => product.product_type === 'variable')
        .map(product => product.id);
    }
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};
const debouncedFetch = debounce(() => {
  currentPage.value = 1;
  fetchProducts();
}, SEARCH_DEBOUNCE_MS);

const changePage = page => {
  currentPage.value = page;
  fetchProducts();
};

const toggleAll = checked => {
  selectedIds.value = checked ? products.value.map(product => product.id) : [];
};

const toggleProduct = (productId, checked) => {
  selectedIds.value = checked
    ? [...selectedIds.value, productId]
    : selectedIds.value.filter(id => id !== productId);
};

const isExpanded = product => expandedIds.value.includes(product.id);

const toggleVariants = product => {
  expandedIds.value = isExpanded(product)
    ? expandedIds.value.filter(id => id !== product.id)
    : [...expandedIds.value, product.id];
};

// A variant is edited, and one is added, with its variable product.
const openVariantDialog = (parent, variant = null) => {
  formDialogRef.value.open(variant, { parent });
};

const openDeleteDialog = ids => {
  deletingIds.value = ids;
  deleteDialogRef.value.open();
};

const deleteProducts = async () => {
  isDeleting.value = true;
  try {
    if (deletingIds.value.length === 1) {
      await AiAgentKnowledgeAPI.deleteProduct(
        props.agent.id,
        deletingIds.value[0]
      );
    } else {
      await AiAgentKnowledgeAPI.bulkDeleteProducts(
        props.agent.id,
        deletingIds.value
      );
    }
    deleteDialogRef.value.close();
    useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE_SUCCESS'));
    await fetchProducts();
    emit('knowledgeChanged');
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE_ERROR'));
  } finally {
    isDeleting.value = false;
  }
};

const onProductSaved = async () => {
  await fetchProducts();
  emit('knowledgeChanged');
};

watch(searchQuery, debouncedFetch);
watch(
  () => props.agent.id,
  () => {
    currentPage.value = 1;
    fetchProducts();
  },
  { immediate: true }
);
</script>

<template>
  <section class="flex flex-col gap-4">
    <header class="flex flex-col gap-1">
      <h2 class="text-heading-2 text-n-slate-12">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.TITLE') }}
      </h2>
      <p class="max-w-3xl text-body-para text-n-slate-11">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.DESCRIPTION') }}
      </p>
    </header>

    <div class="flex flex-wrap items-center gap-3">
      <label class="flex items-center gap-2 cursor-pointer shrink-0">
        <Checkbox
          :model-value="allSelected"
          :indeterminate="someSelected"
          :disabled="!products.length"
          @update:model-value="toggleAll"
        />
        <span class="text-body-main text-n-blue-11">
          {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.SELECT') }}
        </span>
      </label>
      <Input
        v-model="searchQuery"
        type="search"
        :placeholder="t('AI_AGENTS.KNOWLEDGE.PRODUCT.SEARCH_PLACEHOLDER')"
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
      <Button
        v-if="selectedIds.length"
        :label="
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE_SELECTED', {
            count: selectedIds.length,
          })
        "
        icon="i-lucide-trash-2"
        color="ruby"
        variant="faded"
        @click="openDeleteDialog(selectedIds)"
      />
      <Button
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.ADD')"
        icon="i-lucide-package-plus"
        @click="formDialogRef.open()"
      />
    </div>

    <div v-if="isLoading && !products.length" class="flex justify-center py-10">
      <Spinner />
    </div>
    <p
      v-else-if="!products.length"
      class="px-6 py-12 text-center rounded-xl text-body-main text-n-slate-11 outline outline-1 -outline-offset-1 outline-n-weak"
    >
      {{
        searchQuery
          ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.NO_RESULTS')
          : t('AI_AGENTS.KNOWLEDGE.PRODUCT.EMPTY')
      }}
    </p>
    <ul v-else class="flex flex-col divide-y divide-n-weak">
      <li v-for="product in products" :key="product.id" class="flex flex-col">
        <div class="flex flex-wrap items-center gap-x-4 gap-y-2 py-4">
          <Checkbox
            :model-value="selectedIds.includes(product.id)"
            @update:model-value="toggleProduct(product.id, $event)"
          />
          <Button
            v-if="product.product_type === 'variable'"
            :aria-label="
              isExpanded(product)
                ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.HIDE_VARIANTS', {
                    name: product.name,
                  })
                : t('AI_AGENTS.KNOWLEDGE.PRODUCT.SHOW_VARIANTS', {
                    name: product.name,
                  })
            "
            :aria-expanded="isExpanded(product)"
            :icon="
              isExpanded(product)
                ? 'i-lucide-chevron-down'
                : 'i-lucide-chevron-right'
            "
            data-testid="toggle-variants"
            color="slate"
            variant="ghost"
            size="xs"
            @click="toggleVariants(product)"
          />
          <span v-else class="size-6 shrink-0" />
          <button
            type="button"
            class="flex items-center flex-1 gap-3 min-w-56 text-start"
            :aria-label="
              t('AI_AGENTS.KNOWLEDGE.PRODUCT.EDIT', { name: product.name })
            "
            @click="formDialogRef.open(product)"
          >
            <span
              class="flex items-center justify-center overflow-hidden rounded-lg size-11 shrink-0 bg-n-alpha-2 text-n-brand"
            >
              <img
                v-if="product.image_url"
                :src="product.image_url"
                alt=""
                class="object-cover size-full"
              />
              <Icon v-else icon="i-lucide-image" class="size-5" />
            </span>
            <span class="flex flex-col min-w-0">
              <span class="truncate text-heading-3 text-n-slate-12">
                {{ product.name }}
              </span>
              <span
                data-testid="product-identity"
                class="flex flex-wrap gap-x-3 text-body-main text-n-slate-11"
              >
                <span>
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.SKU') }}
                  <span class="text-n-slate-12">{{ product.sku }}</span>
                </span>
                <span v-if="product.brand">
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.BRAND') }}
                  <span class="text-n-slate-12">{{ product.brand.name }}</span>
                </span>
                <span v-if="product.category">
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.CATEGORY') }}
                  <span class="text-n-slate-12">{{
                    product.category.name
                  }}</span>
                </span>
              </span>
              <span class="truncate text-body-main text-n-slate-11">
                {{ product.description }}
              </span>
            </span>
          </button>
          <dl
            v-if="product.product_type === 'variable'"
            class="flex gap-1 text-body-main tabular-nums sm:w-[28rem]"
          >
            <dt class="text-n-slate-10">
              {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.VARIANTS') }}
            </dt>
            <dd class="text-n-slate-12">
              {{
                t(
                  'AI_AGENTS.KNOWLEDGE.PRODUCT.VARIANT_COUNT',
                  { count: product.variants.length },
                  product.variants.length
                )
              }}
            </dd>
          </dl>
          <dl
            v-else
            class="grid grid-cols-[minmax(0,1fr)_minmax(0,2fr)] gap-4 text-body-main tabular-nums sm:w-[28rem]"
          >
            <div class="flex gap-1">
              <template v-if="product.stock !== null">
                <dt class="text-n-slate-10">
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.STOCK') }}
                </dt>
                <dd class="text-n-slate-12">
                  {{ formatNumber(product.stock) }}
                </dd>
              </template>
            </div>
            <div class="flex gap-1">
              <dt class="shrink-0 text-n-slate-10">
                {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.PRICE') }}
              </dt>
              <dd class="text-n-slate-12">{{ formatPrice(product) }}</dd>
            </div>
          </dl>
          <div class="flex items-center justify-end gap-1 shrink-0 w-[4.25rem]">
            <Button
              v-if="product.product_type === 'variable'"
              v-tooltip.top="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.ADD_VARIANT', {
                  name: product.name,
                })
              "
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.ADD_VARIANT', {
                  name: product.name,
                })
              "
              data-testid="add-variant"
              icon="i-lucide-plus"
              color="slate"
              variant="ghost"
              size="sm"
              @click="openVariantDialog(product)"
            />
            <Button
              v-tooltip.top="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE', { name: product.name })
              "
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.DELETE', { name: product.name })
              "
              icon="i-lucide-trash-2"
              color="slate"
              variant="ghost"
              size="sm"
              @click="openDeleteDialog([product.id])"
            />
          </div>
        </div>
        <ul
          v-if="product.product_type === 'variable' && isExpanded(product)"
          class="flex flex-col pb-4 border-t divide-y ps-[4.5rem] divide-n-weak border-n-weak"
        >
          <li
            v-for="variant in product.variants"
            :key="variant.id"
            data-testid="variant-row"
            class="flex flex-wrap items-center gap-x-4 gap-y-2 py-3"
          >
            <button
              type="button"
              class="flex items-center flex-1 gap-3 min-w-56 text-start"
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.EDIT_VARIANT', {
                  name: variant.variant_name,
                })
              "
              @click="openVariantDialog(product, variant)"
            >
              <span
                class="flex items-center justify-center overflow-hidden rounded-lg size-9 shrink-0 bg-n-alpha-2 text-n-brand"
              >
                <img
                  v-if="variant.image_url || product.image_url"
                  :src="variant.image_url || product.image_url"
                  alt=""
                  class="object-cover size-full"
                />
                <Icon v-else icon="i-lucide-image" class="size-4" />
              </span>
              <span class="flex flex-col min-w-0">
                <span class="truncate text-body-main text-n-slate-12">
                  {{ variant.variant_name }}
                </span>
                <span class="text-body-main text-n-slate-11">
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.SKU') }}
                  <span class="text-n-slate-12">{{ variant.sku }}</span>
                </span>
              </span>
            </button>
            <dl
              class="grid grid-cols-[minmax(0,1fr)_minmax(0,2fr)] gap-4 text-body-main tabular-nums sm:w-[28rem]"
            >
              <div class="flex gap-1">
                <template v-if="variant.stock !== null">
                  <dt class="text-n-slate-10">
                    {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.STOCK') }}
                  </dt>
                  <dd class="text-n-slate-12">
                    {{ formatNumber(variant.stock) }}
                  </dd>
                </template>
              </div>
              <div class="flex gap-1">
                <dt class="shrink-0 text-n-slate-10">
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.PRICE') }}
                </dt>
                <dd class="text-n-slate-12">{{ formatPrice(variant) }}</dd>
              </div>
            </dl>
            <span class="shrink-0 w-[4.25rem]" />
          </li>
        </ul>
      </li>
    </ul>
    <PaginationFooter
      v-if="totalCount > PRODUCTS_PER_PAGE"
      :current-page="currentPage"
      :total-items="totalCount"
      :items-per-page="PRODUCTS_PER_PAGE"
      @update:current-page="changePage"
    />

    <ProductFormDialog
      ref="formDialogRef"
      :agent-id="agent.id"
      :currency="currency"
      @saved="onProductSaved"
      @options-changed="fetchProducts"
    />
    <ConfirmDeleteDialog
      ref="deleteDialogRef"
      :title="deleteDialogTitle"
      :description="deleteDialogDescription"
      :is-loading="isDeleting"
      @confirm="deleteProducts"
    />
  </section>
</template>
