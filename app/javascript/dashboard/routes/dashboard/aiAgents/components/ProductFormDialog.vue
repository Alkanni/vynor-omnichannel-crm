<script setup>
import { computed, onBeforeUnmount, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';

import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import ManageProductOptionsDialog from './ManageProductOptionsDialog.vue';
import ProductOptionSelect from './ProductOptionSelect.vue';

const props = defineProps({
  agentId: {
    type: Number,
    required: true,
  },
  // ISO 4217 code of the prices, blank until the product list has loaded.
  currency: {
    type: String,
    default: '',
  },
});

// optionsChanged: an option was renamed or deleted, which the product list shows.
const emit = defineEmits(['saved', 'optionsChanged']);

const MAX_IMAGE_SIZE = 5 * 1024 * 1024;
const IMAGE_TYPES = 'image/jpeg,image/png,image/gif,image/webp';
const MAX_TEXT_LENGTH = 5000;
const MAX_SKU_LENGTH = 64;
const CONTACT_FOR_PRICE = 'contact_for_price';
const DEFAULT_PRICE_TYPE = 'fixed';
// What the form sends besides the SKU and the image.
const FIELDS = [
  'name',
  'description',
  'brand_id',
  'category_id',
  'price_type',
  'price',
  'price_unit_id',
  'stock',
  'bonus',
];

const { t } = useI18n();

const dialogRef = ref(null);
const manageDialogRef = ref(null);
const fileInputRef = ref(null);
const productId = ref(null);
const productSku = ref('');
// What each field would send when the form opened. An edit sends only the fields that changed, so saving without changes
// changes nothing, even where the form shows a blank or default for a value the product does not have (a product without a
// price type has a fixed price).
const openedValues = ref({});
const imageFile = ref(null);
const imagePreview = ref('');
const isSaving = ref(false);
const options = ref([]);
// Stock stays blank when it is not recorded; the API stores a blank one as null. A blank SKU is generated.
const form = reactive({
  sku: '',
  name: '',
  description: '',
  brand_id: '',
  category_id: '',
  price_type: DEFAULT_PRICE_TYPE,
  price: '',
  price_unit_id: '',
  stock: '',
  bonus: '',
});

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

const isEditing = computed(() => Boolean(productId.value));
const isContactForPrice = computed(() => form.price_type === CONTACT_FOR_PRICE);
const priceLabel = computed(() =>
  props.currency
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_IN_CURRENCY', {
        currency: props.currency,
      })
    : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE')
);
const canSubmit = computed(
  () =>
    Boolean(form.name.trim()) &&
    (isContactForPrice.value || String(form.price).trim() !== '')
);
const optionsOf = kind => options.value.filter(option => option.kind === kind);

const revokePreview = () => {
  if (imagePreview.value.startsWith('blob:')) {
    URL.revokeObjectURL(imagePreview.value);
  }
};

// An option picked in the form may have been deleted meanwhile.
const fetchOptions = async () => {
  try {
    const { data } = await AiAgentKnowledgeAPI.getProductOptions(props.agentId);
    options.value = data.payload;
    const ids = new Set(data.payload.map(option => option.id));
    ['brand_id', 'category_id', 'price_unit_id'].forEach(field => {
      if (form[field] && !ids.has(form[field])) form[field] = '';
    });
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.LOAD_ERROR'));
  }
};

const fieldValue = field => {
  if (field === 'name') return form.name.trim();
  if (field === 'price' && isContactForPrice.value) return '';
  return form[field];
};

const open = (product = null) => {
  revokePreview();
  productId.value = product?.id || null;
  productSku.value = product?.sku || '';
  Object.assign(form, {
    sku: '',
    name: product?.name || '',
    description: product?.description || '',
    brand_id: product?.brand?.id || '',
    category_id: product?.category?.id || '',
    price_type: product?.price_type || DEFAULT_PRICE_TYPE,
    price: product?.price ?? '',
    price_unit_id: product?.price_unit?.id || '',
    stock: product?.stock ?? '',
    bonus: product?.bonus || '',
  });
  openedValues.value = Object.fromEntries(
    FIELDS.map(field => [field, String(fieldValue(field))])
  );
  imageFile.value = null;
  imagePreview.value = product?.image_url || '';
  fetchOptions();
  dialogRef.value.open();
};

const setPriceType = priceType => {
  form.price_type = priceType;
  if (priceType === CONTACT_FOR_PRICE) form.price = '';
};

const createOption = async (kind, name) => {
  try {
    const { data } = await AiAgentKnowledgeAPI.createProductOption(
      props.agentId,
      { kind, name }
    );
    options.value = [...options.value, data];
    form[`${kind}_id`] = data.id;
  } catch (error) {
    const message = parseAPIErrorResponse(error);
    useAlert(
      typeof message === 'string'
        ? message
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.CREATE_ERROR')
    );
  }
};

const onOptionsChanged = async () => {
  await fetchOptions();
  emit('optionsChanged');
};

const onImageSelected = event => {
  const [file] = event.target.files;
  event.target.value = '';
  if (!file) return;
  if (file.size > MAX_IMAGE_SIZE) {
    useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.IMAGE_TOO_LARGE'));
    return;
  }

  revokePreview();
  imageFile.value = file;
  imagePreview.value = URL.createObjectURL(file);
};

const buildFormData = () => {
  const formData = new FormData();
  if (!isEditing.value) formData.append('sku', form.sku.trim());
  FIELDS.forEach(field => {
    const value = fieldValue(field);
    if (!isEditing.value || String(value) !== openedValues.value[field]) {
      formData.append(field, value);
    }
  });
  if (imageFile.value) formData.append('image', imageFile.value);
  return formData;
};

const submit = async () => {
  if (!canSubmit.value) return;

  isSaving.value = true;
  try {
    const formData = buildFormData();
    if (isEditing.value) {
      await AiAgentKnowledgeAPI.updateProduct(
        props.agentId,
        productId.value,
        formData
      );
    } else {
      await AiAgentKnowledgeAPI.createProduct(props.agentId, formData);
    }
    useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SAVE_SUCCESS'));
    dialogRef.value.close();
    emit('saved');
  } catch (error) {
    const message = parseAPIErrorResponse(error);
    useAlert(
      typeof message === 'string'
        ? message
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SAVE_ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

onBeforeUnmount(revokePreview);

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="xl"
    overflow-y-auto
    :title="
      isEditing
        ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.EDIT_TITLE')
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CREATE_TITLE')
    "
    :confirm-button-label="
      isEditing
        ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.EDIT_CONFIRM')
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CREATE_CONFIRM')
    "
    :disable-confirm-button="!canSubmit"
    :is-loading="isSaving"
    @confirm="submit"
  >
    <div class="flex flex-col gap-4">
      <div class="flex items-center gap-4">
        <div
          class="flex items-center justify-center overflow-hidden rounded-lg size-16 shrink-0 bg-n-alpha-2 text-n-slate-10"
        >
          <img
            v-if="imagePreview"
            :src="imagePreview"
            alt=""
            class="object-cover size-full"
          />
          <Icon v-else icon="i-lucide-image" class="size-6" />
        </div>
        <div class="flex flex-col items-start gap-1">
          <Button
            type="button"
            :label="
              imagePreview
                ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CHANGE_IMAGE')
                : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.UPLOAD_IMAGE')
            "
            icon="i-lucide-upload"
            color="slate"
            variant="faded"
            size="sm"
            @click="fileInputRef.click()"
          />
          <span class="text-label-small text-n-slate-11">
            {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.IMAGE_HINT') }}
          </span>
          <input
            ref="fileInputRef"
            type="file"
            :accept="IMAGE_TYPES"
            class="hidden"
            @change="onImageSelected"
          />
        </div>
      </div>
      <p
        v-if="isEditing"
        data-testid="product-sku"
        class="text-body-main text-n-slate-11"
      >
        {{
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU_READONLY', {
            sku: productSku,
          })
        }}
      </p>
      <Input
        v-else
        id="ai-agent-product-sku"
        v-model="form.sku"
        :maxlength="MAX_SKU_LENGTH"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU')"
        :placeholder="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU_PLACEHOLDER')"
        :message="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU_HINT')"
      />
      <Input
        id="ai-agent-product-name"
        v-model="form.name"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.NAME')"
        :placeholder="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.NAME_PLACEHOLDER')"
      />
      <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <ProductOptionSelect
          v-model="form.brand_id"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND')"
          :options="optionsOf('brand')"
          @create="createOption('brand', $event)"
          @manage="manageDialogRef.open('brand')"
        />
        <ProductOptionSelect
          v-model="form.category_id"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CATEGORY')"
          :options="optionsOf('category')"
          @create="createOption('category', $event)"
          @manage="manageDialogRef.open('category')"
        />
      </div>
      <TextArea
        id="ai-agent-product-description"
        v-model="form.description"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.DESCRIPTION')"
        :placeholder="
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.DESCRIPTION_PLACEHOLDER')
        "
        :max-length="MAX_TEXT_LENGTH"
        show-character-count
        auto-height
        min-height="5rem"
      />
      <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <div class="flex flex-col gap-1">
          <span class="mb-0.5 text-heading-3 text-n-slate-12">
            {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPE') }}
          </span>
          <Select
            :model-value="form.price_type"
            :options="priceTypes"
            :aria-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_TYPE')"
            @update:model-value="setPriceType"
          />
        </div>
        <Input
          id="ai-agent-product-price"
          v-model="form.price"
          type="number"
          min="0"
          :disabled="isContactForPrice"
          :label="priceLabel"
        />
        <ProductOptionSelect
          v-model="form.price_unit_id"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_UNIT')"
          :options="optionsOf('price_unit')"
          @create="createOption('price_unit', $event)"
          @manage="manageDialogRef.open('price_unit')"
        />
        <Input
          id="ai-agent-product-stock"
          v-model="form.stock"
          type="number"
          min="0"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.STOCK')"
        />
      </div>
      <p class="-mt-2 text-label-small text-n-slate-11">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.OPTIONAL_NUMBERS_HINT') }}
      </p>
      <TextArea
        id="ai-agent-product-bonus"
        v-model="form.bonus"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BONUS')"
        :placeholder="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BONUS_PLACEHOLDER')"
        :max-length="MAX_TEXT_LENGTH"
        show-character-count
        auto-height
        min-height="3rem"
      />
    </div>
    <ManageProductOptionsDialog
      ref="manageDialogRef"
      :agent-id="agentId"
      :options="options"
      @changed="onOptionsChanged"
    />
  </Dialog>
</template>
