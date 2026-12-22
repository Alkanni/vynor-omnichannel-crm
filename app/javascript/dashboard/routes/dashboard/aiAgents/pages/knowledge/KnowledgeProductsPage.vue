<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import { debounce } from '@chatwoot/utils';
import { vOnClickOutside } from '@vueuse/components';
import format from 'date-fns/format';
import { useAlert } from 'dashboard/composables';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import {
  positiveIntegerFromQuery,
  textFromQuery,
  useFiltersQuery,
} from 'dashboard/composables/useFiltersQuery';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';

import Button from 'dashboard/components-next/button/Button.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import DropdownMenu from 'dashboard/components-next/dropdown-menu/DropdownMenu.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import ConvertProductDialog from '../../components/ConvertProductDialog.vue';
import ManageProductOptionsDialog from '../../components/ManageProductOptionsDialog.vue';
import MoveVariantDialog from '../../components/MoveVariantDialog.vue';
import ProductCategoryFilter from '../../components/ProductCategoryFilter.vue';
import ProductFormDialog from '../../components/ProductFormDialog.vue';
import ProductHistoryDialog from '../../components/ProductHistoryDialog.vue';
import ProductImportDialog from '../../components/ProductImportDialog.vue';
import ProductImportHistory from '../../components/ProductImportHistory.vue';
import { UNCATEGORIZED } from '../../constants';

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
// The lists of the products API: products are archived, never deleted (#238).
const STATUSES = ['active', 'archived'];
const STATUS_LABELS = Object.freeze({
  active: 'AI_AGENTS.KNOWLEDGE.PRODUCT.TABS.ACTIVE',
  archived: 'AI_AGENTS.KNOWLEDGE.PRODUCT.TABS.ARCHIVED',
});
// The formats of an export, as the import reads them back (#241).
const EXPORT_FORMATS = Object.freeze({
  xlsx: 'AI_AGENTS.KNOWLEDGE.PRODUCT.EXPORT.XLSX',
  csv: 'AI_AGENTS.KNOWLEDGE.PRODUCT.EXPORT.CSV',
});
const ARCHIVE_DESCRIPTIONS = Object.freeze({
  simple: 'AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_DESCRIPTION',
  variable: 'AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_VARIABLE_DESCRIPTION',
  variant: 'AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_VARIANT_DESCRIPTION',
});

const { t, locale } = useI18n();
const route = useRoute();

const products = ref([]);
const currency = ref('');
// The filters start from the URL, which follows them.
const searchQuery = ref(textFromQuery(route.query.q));
// The search the list shows, set a moment after typing stops.
const appliedSearch = ref(searchQuery.value);
const status = ref(
  STATUSES.includes(route.query.status) ? route.query.status : 'active'
);
const currentPage = ref(positiveIntegerFromQuery(route.query.page) ?? 1);
const totalCount = ref(0);
// The products chosen whole, and the variants chosen without their variable product.
const selectedIds = ref([]);
const selectedVariantIds = ref([]);
const isLoading = ref(true);
// The variable products whose variants are shown.
const expandedIds = ref([]);
// The archive, restore, or bulk archive waiting for its confirmation: its kind, and its product or ids.
const pendingAction = ref(null);
const isSubmitting = ref(false);
// The products the last bulk archive or category change left out, each with its name and the reason, and the translated
// message that lists them.
const rejectedItems = ref([]);
const rejectedMessage = ref('');
// The category the list shows: '' for all products, a category id, or UNCATEGORIZED (#321).
// A category of the URL deleted since no longer filters (see fetchCategories).
const categoryFilter = ref(
  route.query.category === UNCATEGORIZED
    ? UNCATEGORIZED
    : (positiveIntegerFromQuery(route.query.category) ?? '')
);
useFiltersQuery(() => {
  const query = {};
  if (status.value !== 'active') query.status = status.value;
  if (categoryFilter.value) query.category = String(categoryFilter.value);
  if (appliedSearch.value) query.q = appliedSearch.value;
  if (currentPage.value > 1) query.page = String(currentPage.value);
  return query;
});
// The categories of the AI agent ({ id, kind, name }), and the products the list has in each (see ProductCategoryFilter).
const categories = ref([]);
const categoryCounts = ref({});
const manageCategoriesRef = ref(null);
const isCategoryMenuOpen = ref(false);
const isChangingCategory = ref(false);
const formDialogRef = ref(null);
const historyDialogRef = ref(null);
const convertDialogRef = ref(null);
const moveDialogRef = ref(null);
const confirmDialogRef = ref(null);
const importDialogRef = ref(null);
const importHistoryRef = ref(null);
const isExportMenuOpen = ref(false);
const isExporting = ref(false);

const isArchivedList = computed(() => status.value === 'archived');
// The category a new product starts in: the one the list shows, if any.
const shownCategoryId = computed(() =>
  categoryFilter.value === UNCATEGORIZED ? '' : categoryFilter.value
);
const isFiltered = computed(() =>
  Boolean(searchQuery.value.trim() || categoryFilter.value)
);
const categoryMenuItems = computed(() => [
  ...categories.value.map(category => ({
    label: category.name,
    value: category.id,
    action: 'changeCategory',
  })),
  {
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.CHANGE_CATEGORY.NONE'),
    value: UNCATEGORIZED,
    action: 'changeCategory',
  },
]);
const tabs = computed(() =>
  STATUSES.map(value => ({ value, label: t(STATUS_LABELS[value]) }))
);
const allSelected = computed(
  () =>
    products.value.length > 0 &&
    selectedIds.value.length === products.value.length
);
const chosenIds = computed(() => [
  ...selectedIds.value,
  ...selectedVariantIds.value,
]);
const someSelected = computed(
  () => chosenIds.value.length > 0 && !allSelected.value
);

const isSelected = product => selectedIds.value.includes(product.id);
const isVariantSelected = (parent, variant) =>
  isSelected(parent) || selectedVariantIds.value.includes(variant.id);
// A variable product with only some of its variants chosen is not chosen itself.
const isPartlySelected = product =>
  !isSelected(product) &&
  (product.variants || []).some(variant =>
    selectedVariantIds.value.includes(variant.id)
  );

const productName = product =>
  product.product_type === 'variant' ? product.variant_name : product.name;

const confirmation = computed(() => {
  const action = pendingAction.value;
  if (!action) return {};
  if (action.kind === 'bulkArchive') {
    return {
      title: t('AI_AGENTS.KNOWLEDGE.PRODUCT.BULK_ARCHIVE_TITLE', {
        count: action.ids.length,
      }),
      description: t('AI_AGENTS.KNOWLEDGE.PRODUCT.BULK_ARCHIVE_DESCRIPTION'),
      confirm: t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_CONFIRM'),
    };
  }
  const name = productName(action.product);
  if (action.kind === 'restore') {
    return {
      title: t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE_TITLE', { name }),
      description:
        action.product.product_type === 'variable'
          ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE_VARIABLE_DESCRIPTION')
          : t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE_DESCRIPTION'),
      confirm: t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE_CONFIRM'),
    };
  }
  return {
    title: t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_TITLE', { name }),
    description: t(ARCHIVE_DESCRIPTIONS[action.product.product_type]),
    confirm: t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_CONFIRM'),
  };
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

// A new fetch, for other filters or another agent, cancels the one still running.
const productsRequest = useAbortableRequest();
const fetchProducts = async () => {
  isLoading.value = true;
  try {
    const response = await productsRequest.run(signal =>
      AiAgentKnowledgeAPI.getProducts(props.agent.id, {
        query: appliedSearch.value,
        page: currentPage.value,
        status: status.value,
        categoryId: categoryFilter.value || undefined,
        signal,
      })
    );
    if (!response) return;
    const { data } = response;
    products.value = data.payload;
    currency.value = data.currency;
    totalCount.value = data.meta.count;
    categoryCounts.value = data.meta.category_counts;
    // Archiving or restoring the last products of the last page leaves it empty.
    if (!data.payload.length && currentPage.value > 1) {
      currentPage.value -= 1;
      await fetchProducts();
      return;
    }
    const ids = new Set(data.payload.map(product => product.id));
    selectedIds.value = selectedIds.value.filter(id => ids.has(id));
    const variantIds = new Set(
      data.payload.flatMap(product =>
        (product.variants || []).map(variant => variant.id)
      )
    );
    selectedVariantIds.value = selectedVariantIds.value.filter(id =>
      variantIds.has(id)
    );
    // A search may match a variant, and the archived list may list a product for its archived variants, so the
    // variants of the variable products found there are shown.
    if (appliedSearch.value || isArchivedList.value) {
      expandedIds.value = data.payload
        .filter(product => product.product_type === 'variable')
        .map(product => product.id);
    }
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.LOAD_ERROR'));
  } finally {
    if (!productsRequest.isPending.value) isLoading.value = false;
  }
};
// A category deleted meanwhile no longer filters the list; the caller fetches the products then.
const optionsRequest = useAbortableRequest();
const fetchCategories = async () => {
  try {
    const response = await optionsRequest.run(signal =>
      AiAgentKnowledgeAPI.getProductOptions(props.agent.id, { signal })
    );
    if (!response) return;
    const { data } = response;
    categories.value = data.payload.filter(
      option => option.kind === 'category'
    );
    const shown = categoryFilter.value;
    if (
      shown &&
      shown !== UNCATEGORIZED &&
      !categories.value.some(category => category.id === shown)
    ) {
      categoryFilter.value = '';
    }
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.LOAD_ERROR'));
  }
};

const debouncedFetch = debounce(() => {
  appliedSearch.value = searchQuery.value.trim();
  currentPage.value = 1;
  fetchProducts();
}, SEARCH_DEBOUNCE_MS);

const changePage = page => {
  currentPage.value = page;
  fetchProducts();
};

const filterByCategory = category => {
  categoryFilter.value = category;
  currentPage.value = 1;
  fetchProducts();
};

const toggleAll = checked => {
  selectedIds.value = checked ? products.value.map(product => product.id) : [];
  selectedVariantIds.value = [];
};

// Choosing a variable product chooses all its variants, so they are not chosen on their own.
const toggleProduct = (product, checked) => {
  const variantIds = (product.variants || []).map(variant => variant.id);
  selectedVariantIds.value = selectedVariantIds.value.filter(
    id => !variantIds.includes(id)
  );
  selectedIds.value = checked
    ? [...selectedIds.value, product.id]
    : selectedIds.value.filter(id => id !== product.id);
};

// Leaving out one variant of a chosen variable product keeps its other variants chosen, and choosing its last variant
// chooses the variable product.
const toggleVariant = (parent, variant, checked) => {
  const others = parent.variants
    .map(each => each.id)
    .filter(id => id !== variant.id);
  if (!checked && isSelected(parent)) {
    selectedIds.value = selectedIds.value.filter(id => id !== parent.id);
    selectedVariantIds.value = [...selectedVariantIds.value, ...others];
    return;
  }
  if (checked && others.every(id => selectedVariantIds.value.includes(id))) {
    toggleProduct(parent, true);
    return;
  }
  selectedVariantIds.value = checked
    ? [...selectedVariantIds.value, variant.id]
    : selectedVariantIds.value.filter(id => id !== variant.id);
};

const exportSections = computed(() => {
  const items = (mode, disabled) =>
    Object.entries(EXPORT_FORMATS).map(([value, label]) => ({
      label: t(label),
      value: `${mode}-${value}`,
      action: 'export',
      mode,
      format: value,
      disabled,
    }));
  return [
    { title: t('AI_AGENTS.KNOWLEDGE.PRODUCT.EXPORT.ALL'), items: items('all') },
    {
      title: t('AI_AGENTS.KNOWLEDGE.PRODUCT.EXPORT.SELECTED', {
        count: chosenIds.value.length,
      }),
      items: items('selected', !chosenIds.value.length),
    },
    {
      title: t('AI_AGENTS.KNOWLEDGE.PRODUCT.EXPORT.FILTERED'),
      items: items('filtered', !isFiltered.value),
    },
  ];
});

const exportProducts = async ({ mode, format: fileFormat }) => {
  isExportMenuOpen.value = false;
  isExporting.value = true;
  try {
    const { data } = await AiAgentKnowledgeAPI.exportProducts(props.agent.id, {
      format: fileFormat,
      mode,
      ids: mode === 'selected' ? chosenIds.value : undefined,
      query: mode === 'filtered' ? searchQuery.value.trim() : undefined,
      categoryId:
        mode === 'filtered' ? categoryFilter.value || undefined : undefined,
    });
    const url = URL.createObjectURL(data);
    const link = document.createElement('a');
    link.href = url;
    link.download = `products-${format(new Date(), 'yyyy-MM-dd')}.${fileFormat}`;
    link.click();
    URL.revokeObjectURL(url);
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.EXPORT.ERROR'));
  } finally {
    isExporting.value = false;
  }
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

const openConfirmation = action => {
  pendingAction.value = action;
  confirmDialogRef.value.open();
};

const alertError = (error, fallback) => {
  const message = parseAPIErrorResponse(error);
  useAlert(typeof message === 'string' ? message : fallback);
};

// Lists the products a bulk action left out ({ id, message } each), under message.
const showRejected = (rejected, message) => {
  const names = new Map(
    products.value
      .flatMap(product => [product, ...(product.variants || [])])
      .map(product => [product.id, product])
  );
  rejectedItems.value = rejected.map(item => ({
    id: item.id,
    name: productName(names.get(item.id)),
    reason: item.message,
  }));
  rejectedMessage.value = message;
};

const bulkArchive = async ids => {
  const { data } = await AiAgentKnowledgeAPI.bulkArchiveProducts(
    props.agent.id,
    ids
  );
  showRejected(
    data.rejected,
    t(
      'AI_AGENTS.KNOWLEDGE.PRODUCT.BULK_REJECTED',
      { count: data.rejected.length },
      data.rejected.length
    )
  );
  if (data.archived.length) {
    useAlert(
      t(
        'AI_AGENTS.KNOWLEDGE.PRODUCT.BULK_ARCHIVE_SUCCESS',
        { count: data.archived.length },
        data.archived.length
      )
    );
  }
};

const runAction = async () => {
  const { kind, ids, product } = pendingAction.value;
  isSubmitting.value = true;
  try {
    if (kind === 'bulkArchive') {
      await bulkArchive(ids);
    } else if (kind === 'archive') {
      await AiAgentKnowledgeAPI.archiveProduct(props.agent.id, product.id);
      useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_SUCCESS'));
    } else {
      await AiAgentKnowledgeAPI.restoreProduct(props.agent.id, product.id);
      useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE_SUCCESS'));
    }
    confirmDialogRef.value.close();
    await fetchProducts();
    emit('knowledgeChanged');
  } catch (error) {
    confirmDialogRef.value.close();
    alertError(
      error,
      kind === 'restore'
        ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE_ERROR')
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_ERROR')
    );
  } finally {
    isSubmitting.value = false;
  }
};

const onProductSaved = async () => {
  await Promise.all([fetchProducts(), fetchCategories()]);
  emit('knowledgeChanged');
};

const onCategoriesChanged = async () => {
  await fetchCategories();
  await fetchProducts();
};

// Sets the category of the chosen products; the variants chosen without their variable product are refused, with the
// reason, because they have its category.
const changeCategory = async ({ value }) => {
  isCategoryMenuOpen.value = false;
  isChangingCategory.value = true;
  try {
    const { data } = await AiAgentKnowledgeAPI.bulkUpdateProductCategory(
      props.agent.id,
      chosenIds.value,
      value
    );
    showRejected(
      data.rejected,
      t(
        'AI_AGENTS.KNOWLEDGE.PRODUCT.CHANGE_CATEGORY.REJECTED',
        { count: data.rejected.length },
        data.rejected.length
      )
    );
    if (data.updated.length) {
      useAlert(
        t(
          'AI_AGENTS.KNOWLEDGE.PRODUCT.CHANGE_CATEGORY.SUCCESS',
          { count: data.updated.length },
          data.updated.length
        )
      );
    }
    await fetchProducts();
    emit('knowledgeChanged');
  } catch (error) {
    alertError(error, t('AI_AGENTS.KNOWLEDGE.PRODUCT.CHANGE_CATEGORY.ERROR'));
  } finally {
    isChangingCategory.value = false;
  }
};

// A converted product and the target of a move show their variants, among them the new or moved one.
const onVariantsChanged = async variableProductId => {
  if (!expandedIds.value.includes(variableProductId)) {
    expandedIds.value = [...expandedIds.value, variableProductId];
  }
  await onProductSaved();
};

watch(searchQuery, debouncedFetch);
watch(status, () => {
  currentPage.value = 1;
  selectedIds.value = [];
  selectedVariantIds.value = [];
  expandedIds.value = [];
  rejectedItems.value = [];
  fetchProducts();
});
// The first list is the one of the URL; another agent's starts from the first page of all its categories.
watch(
  () => props.agent.id,
  async (agentId, previousAgentId) => {
    if (previousAgentId) {
      currentPage.value = 1;
      categoryFilter.value = '';
    }
    const categoriesLoaded = fetchCategories();
    // A category of the URL may be gone, which only the categories tell.
    if (categoryFilter.value) await categoriesLoaded;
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

    <div class="min-w-0 p-1 -m-1 overflow-x-auto no-scrollbar">
      <TabBar
        :tabs="tabs"
        :initial-active-tab="STATUSES.indexOf(status)"
        @tab-changed="tab => (status = tab.value)"
      />
    </div>

    <ProductCategoryFilter
      :model-value="categoryFilter"
      :categories="categories"
      :counts="categoryCounts"
      @update:model-value="filterByCategory"
      @manage="manageCategoriesRef.open('category')"
    />

    <div class="flex flex-wrap items-center gap-3">
      <label
        v-if="!isArchivedList"
        class="flex items-center gap-2 cursor-pointer shrink-0"
      >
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
        v-if="!isArchivedList && chosenIds.length"
        :label="
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE_SELECTED', {
            count: chosenIds.length,
          })
        "
        data-testid="bulk-archive"
        icon="i-lucide-archive"
        color="slate"
        variant="faded"
        @click="openConfirmation({ kind: 'bulkArchive', ids: [...chosenIds] })"
      />
      <div
        v-if="!isArchivedList && chosenIds.length"
        v-on-click-outside="() => (isCategoryMenuOpen = false)"
        class="relative"
      >
        <Button
          :label="
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.CHANGE_CATEGORY.BUTTON', {
              count: chosenIds.length,
            })
          "
          data-testid="change-category"
          icon="i-lucide-folder-tree"
          color="slate"
          variant="faded"
          :is-loading="isChangingCategory"
          :disabled="isChangingCategory"
          @click="isCategoryMenuOpen = !isCategoryMenuOpen"
        />
        <DropdownMenu
          v-if="isCategoryMenuOpen"
          :menu-items="categoryMenuItems"
          show-search
          :search-placeholder="
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.CHANGE_CATEGORY.SEARCH')
          "
          data-testid="category-menu"
          class="mt-2 min-w-56 max-h-80 top-full start-0"
          @action="changeCategory"
        />
      </div>
      <div
        v-if="!isArchivedList"
        v-on-click-outside="() => (isExportMenuOpen = false)"
        class="relative"
      >
        <Button
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.EXPORT.BUTTON')"
          data-testid="export-products"
          icon="i-lucide-file-down"
          color="slate"
          variant="faded"
          :is-loading="isExporting"
          :disabled="isExporting"
          @click="isExportMenuOpen = !isExportMenuOpen"
        />
        <DropdownMenu
          v-if="isExportMenuOpen"
          :menu-sections="exportSections"
          data-testid="export-menu"
          class="mt-2 min-w-56 top-full end-0"
          @action="exportProducts"
        />
      </div>
      <Button
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.HISTORY_BUTTON')"
        data-testid="import-history"
        icon="i-lucide-history"
        color="slate"
        variant="faded"
        @click="importHistoryRef.open()"
      />
      <Button
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.BUTTON')"
        data-testid="import-products"
        icon="i-lucide-file-up"
        color="slate"
        variant="faded"
        @click="importDialogRef.open()"
      />
      <Button
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.ADD')"
        icon="i-lucide-package-plus"
        @click="formDialogRef.open(null, { categoryId: shownCategoryId })"
      />
    </div>

    <div
      v-if="rejectedItems.length"
      data-testid="bulk-rejected"
      class="flex items-start gap-2 p-3 rounded-lg bg-n-amber-2 text-n-amber-11"
    >
      <Icon icon="i-lucide-triangle-alert" class="size-4 mt-0.5 shrink-0" />
      <div class="flex flex-col flex-1 min-w-0 gap-1 text-body-main">
        <p>
          {{ rejectedMessage }}
        </p>
        <ul class="flex flex-col gap-0.5 list-disc ps-4">
          <li v-for="item in rejectedItems" :key="item.id" class="break-words">
            {{
              t('AI_AGENTS.KNOWLEDGE.PRODUCT.REJECTED_ITEM', {
                name: item.name,
                reason: item.reason,
              })
            }}
          </li>
        </ul>
      </div>
      <Button
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.DISMISS')"
        color="slate"
        variant="ghost"
        size="xs"
        @click="rejectedItems = []"
      />
    </div>

    <div v-if="isLoading && !products.length" class="flex justify-center py-10">
      <Spinner />
    </div>
    <p
      v-else-if="!products.length"
      class="px-6 py-12 text-center rounded-xl text-body-main text-n-slate-11 outline outline-1 -outline-offset-1 outline-n-weak"
    >
      <template v-if="searchQuery">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.NO_RESULTS') }}
      </template>
      <template v-else-if="categoryFilter">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.CATEGORY_FILTER.EMPTY') }}
      </template>
      <template v-else-if="isArchivedList">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.EMPTY_ARCHIVED') }}
      </template>
      <template v-else>
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.EMPTY') }}
      </template>
    </p>
    <ul v-else class="flex flex-col divide-y divide-n-weak">
      <li
        v-for="product in products"
        :key="product.id"
        data-testid="product-row"
        class="flex flex-col"
      >
        <div class="flex flex-wrap items-center gap-x-4 gap-y-2 py-4">
          <Checkbox
            v-if="!isArchivedList"
            :model-value="isSelected(product)"
            :indeterminate="isPartlySelected(product)"
            data-testid="select-product"
            @update:model-value="toggleProduct(product, $event)"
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
          <!-- An archived product cannot be edited until it is restored. -->
          <component
            :is="isArchivedList ? 'div' : 'button'"
            :type="isArchivedList ? undefined : 'button'"
            class="flex items-center flex-1 gap-3 min-w-56 text-start"
            :aria-label="
              isArchivedList
                ? undefined
                : t('AI_AGENTS.KNOWLEDGE.PRODUCT.EDIT', { name: product.name })
            "
            @click="isArchivedList || formDialogRef.open(product)"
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
              <span class="flex items-center min-w-0 gap-2">
                <span class="truncate text-heading-3 text-n-slate-12">
                  {{ product.name }}
                </span>
                <!-- The archived list shows an active product for its archived variants. -->
                <span
                  v-if="isArchivedList && !product.archived_at"
                  data-testid="active-badge"
                  class="px-1.5 rounded shrink-0 text-label-small bg-n-teal-3 text-n-teal-11"
                >
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.TABS.ACTIVE') }}
                </span>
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
          </component>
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
          <div class="flex items-center justify-end gap-1 shrink-0 w-[6.5rem]">
            <Button
              v-if="!isArchivedList && product.product_type === 'variable'"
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
              v-if="!isArchivedList && product.product_type === 'simple'"
              v-tooltip.top="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.TITLE', {
                  name: product.name,
                })
              "
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.TITLE', {
                  name: product.name,
                })
              "
              data-testid="convert-product"
              icon="i-lucide-layers"
              color="slate"
              variant="ghost"
              size="sm"
              @click="convertDialogRef.open(product)"
            />
            <Button
              v-tooltip.top="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.SHOW_HISTORY', {
                  name: product.name,
                })
              "
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.SHOW_HISTORY', {
                  name: product.name,
                })
              "
              data-testid="show-history"
              icon="i-lucide-history"
              color="slate"
              variant="ghost"
              size="sm"
              @click="historyDialogRef.open(product)"
            />
            <Button
              v-if="!isArchivedList"
              v-tooltip.top="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE', { name: product.name })
              "
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE', { name: product.name })
              "
              data-testid="archive-product"
              icon="i-lucide-archive"
              color="slate"
              variant="ghost"
              size="sm"
              @click="openConfirmation({ kind: 'archive', product })"
            />
            <Button
              v-else-if="product.archived_at"
              v-tooltip.top="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE', { name: product.name })
              "
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE', { name: product.name })
              "
              data-testid="restore-product"
              icon="i-lucide-archive-restore"
              color="slate"
              variant="ghost"
              size="sm"
              @click="openConfirmation({ kind: 'restore', product })"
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
            <Checkbox
              v-if="!isArchivedList"
              :model-value="isVariantSelected(product, variant)"
              data-testid="select-variant"
              @update:model-value="toggleVariant(product, variant, $event)"
            />
            <component
              :is="isArchivedList ? 'div' : 'button'"
              :type="isArchivedList ? undefined : 'button'"
              class="flex items-center flex-1 gap-3 min-w-56 text-start"
              :aria-label="
                isArchivedList
                  ? undefined
                  : t('AI_AGENTS.KNOWLEDGE.PRODUCT.EDIT_VARIANT', {
                      name: variant.variant_name,
                    })
              "
              @click="isArchivedList || openVariantDialog(product, variant)"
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
                <span
                  v-if="product.archived_at && variant.archived_at"
                  data-testid="archived-separately"
                  class="text-label-small text-n-slate-10"
                >
                  {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVED_SEPARATELY') }}
                </span>
              </span>
            </component>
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
            <!-- A variant of an archived product is restored with it. -->
            <div
              class="flex items-center justify-end gap-1 shrink-0 w-[6.5rem]"
            >
              <Button
                v-if="!isArchivedList"
                v-tooltip.top="
                  t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TITLE', {
                    name: variant.variant_name,
                  })
                "
                :aria-label="
                  t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TITLE', {
                    name: variant.variant_name,
                  })
                "
                data-testid="move-variant"
                icon="i-lucide-folder-input"
                color="slate"
                variant="ghost"
                size="sm"
                @click="moveDialogRef.open(variant, product)"
              />
              <Button
                v-if="!isArchivedList"
                v-tooltip.top="
                  t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE', {
                    name: variant.variant_name,
                  })
                "
                :aria-label="
                  t('AI_AGENTS.KNOWLEDGE.PRODUCT.ARCHIVE', {
                    name: variant.variant_name,
                  })
                "
                data-testid="archive-variant"
                icon="i-lucide-archive"
                color="slate"
                variant="ghost"
                size="sm"
                @click="openConfirmation({ kind: 'archive', product: variant })"
              />
              <Button
                v-else-if="!product.archived_at"
                v-tooltip.top="
                  t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE', {
                    name: variant.variant_name,
                  })
                "
                :aria-label="
                  t('AI_AGENTS.KNOWLEDGE.PRODUCT.RESTORE', {
                    name: variant.variant_name,
                  })
                "
                data-testid="restore-variant"
                icon="i-lucide-archive-restore"
                color="slate"
                variant="ghost"
                size="sm"
                @click="openConfirmation({ kind: 'restore', product: variant })"
              />
            </div>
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
      @options-changed="onCategoriesChanged"
    />
    <ManageProductOptionsDialog
      ref="manageCategoriesRef"
      :agent-id="agent.id"
      :options="categories"
      @changed="onCategoriesChanged"
    />
    <ProductHistoryDialog
      ref="historyDialogRef"
      :agent-id="agent.id"
      :currency="currency"
    />
    <ConvertProductDialog
      ref="convertDialogRef"
      :agent-id="agent.id"
      @converted="product => onVariantsChanged(product.id)"
    />
    <MoveVariantDialog
      ref="moveDialogRef"
      :agent-id="agent.id"
      @moved="variant => onVariantsChanged(variant.parent_id)"
    />
    <ProductImportDialog
      ref="importDialogRef"
      :agent-id="agent.id"
      :currency="currency"
      @imported="onProductSaved"
    />
    <ProductImportHistory
      ref="importHistoryRef"
      :agent-id="agent.id"
      :currency="currency"
    />
    <Dialog
      ref="confirmDialogRef"
      :type="pendingAction?.kind === 'restore' ? 'edit' : 'alert'"
      :title="confirmation.title"
      :description="confirmation.description"
      :confirm-button-label="confirmation.confirm"
      :is-loading="isSubmitting"
      @confirm="runAction"
    />
  </section>
</template>
