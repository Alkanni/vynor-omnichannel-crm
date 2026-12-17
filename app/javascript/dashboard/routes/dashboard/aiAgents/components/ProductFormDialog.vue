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
import ProductPricingFields from './ProductPricingFields.vue';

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
const MAX_VARIANT_NAME_LENGTH = 255;
const CONTACT_FOR_PRICE = 'contact_for_price';
const DEFAULT_PRICE_TYPE = 'fixed';
const PRICING_FIELDS = [
  'price_type',
  'price',
  'price_unit_id',
  'stock',
  'bonus',
];
// What the form sends of each product type besides the SKU and the image: a variable product has what its variants share,
// and a variant what is its own.
const FIELDS = {
  simple: ['name', 'description', 'brand_id', 'category_id', ...PRICING_FIELDS],
  variable: ['name', 'description', 'brand_id', 'category_id'],
  variant: ['variant_name', ...PRICING_FIELDS],
};
// What each variant of a new variable product sends, the variant name first, which starts each variant in the form data.
const VARIANT_FIELDS = ['variant_name', 'sku', ...PRICING_FIELDS];

const { t } = useI18n();

const dialogRef = ref(null);
const manageDialogRef = ref(null);
const fileInputRef = ref(null);
const productId = ref(null);
const productSku = ref('');
const productType = ref('simple');
// The variable product of a variant being added or edited: { id, name, image_url }.
const parent = ref(null);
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
  variant_name: '',
  description: '',
  brand_id: '',
  category_id: '',
  price_type: DEFAULT_PRICE_TYPE,
  price: '',
  price_unit_id: '',
  stock: '',
  bonus: '',
});
// The variants of a new variable product.
const variants = ref([]);
let nextVariantKey = 0;

const productTypes = computed(() => [
  {
    value: 'simple',
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPES.SIMPLE'),
  },
  {
    value: 'variable',
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPES.VARIABLE'),
  },
]);

const isEditing = computed(() => Boolean(productId.value));
const isVariant = computed(() => productType.value === 'variant');
const isVariable = computed(() => productType.value === 'variable');
const title = computed(() => {
  if (isVariant.value) {
    return isEditing.value
      ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.EDIT_VARIANT_TITLE', {
          name: parent.value.name,
        })
      : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.ADD_VARIANT_TITLE', {
          name: parent.value.name,
        });
  }
  return isEditing.value
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.EDIT_TITLE')
    : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CREATE_TITLE');
});
const confirmLabel = computed(() => {
  if (isEditing.value)
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.EDIT_CONFIRM');
  return isVariant.value
    ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.ADD_VARIANT_CONFIRM')
    : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CREATE_CONFIRM');
});
// A variant without an image shows the image of its parent.
const shownImage = computed(
  () => imagePreview.value || parent.value?.image_url || ''
);

const isPriced = item =>
  item.price_type === CONTACT_FOR_PRICE || String(item.price).trim() !== '';
const canSubmit = computed(() => {
  if (isVariant.value)
    return Boolean(form.variant_name.trim()) && isPriced(form);
  if (!form.name.trim()) return false;
  if (!isVariable.value) return isPriced(form);
  return (
    isEditing.value ||
    variants.value.every(
      variant => Boolean(variant.variant_name.trim()) && isPriced(variant)
    )
  );
});
const optionsOf = kind => options.value.filter(option => option.kind === kind);

const newVariant = () => {
  nextVariantKey += 1;
  return {
    key: nextVariantKey,
    variant_name: '',
    sku: '',
    price_type: DEFAULT_PRICE_TYPE,
    price: '',
    price_unit_id: '',
    stock: '',
    bonus: '',
  };
};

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
    [form, ...variants.value].forEach(item => {
      ['brand_id', 'category_id', 'price_unit_id'].forEach(field => {
        if (item[field] && !ids.has(item[field])) item[field] = '';
      });
    });
  } catch {
    useAlert(t('AI_AGENTS.KNOWLEDGE.LOAD_ERROR'));
  }
};

const valueOf = (item, field) => {
  if (field === 'name' || field === 'variant_name' || field === 'sku') {
    return item[field].trim();
  }
  if (field === 'price' && item.price_type === CONTACT_FOR_PRICE) return '';
  return item[field];
};

// product: the product or variant to edit, else a new one. parent: the variable product of a variant to add or edit.
// categoryId: the category a new product starts in, the one the product list shows (#321).
const open = (
  product = null,
  { parent: variableProduct = null, categoryId = '' } = {}
) => {
  revokePreview();
  productId.value = product?.id || null;
  productSku.value = product?.sku || '';
  productType.value = variableProduct
    ? 'variant'
    : product?.product_type || 'simple';
  parent.value = variableProduct;
  Object.assign(form, {
    sku: '',
    name: product?.name || '',
    variant_name: product?.variant_name || '',
    description: product?.description || '',
    brand_id: product?.brand?.id || '',
    category_id: product ? product.category?.id || '' : categoryId,
    price_type: product?.price_type || DEFAULT_PRICE_TYPE,
    price: product?.price ?? '',
    price_unit_id: product?.price_unit?.id || '',
    stock: product?.stock ?? '',
    bonus: product?.bonus || '',
  });
  variants.value = [newVariant()];
  openedValues.value = Object.fromEntries(
    FIELDS[productType.value].map(field => [
      field,
      String(valueOf(form, field)),
    ])
  );
  imageFile.value = null;
  imagePreview.value = product?.image_url || '';
  fetchOptions();
  dialogRef.value.open();
};

const addVariant = () => {
  variants.value = [...variants.value, newVariant()];
};

const removeVariant = key => {
  variants.value = variants.value.filter(variant => variant.key !== key);
};

// target: the form or the variant row whose option of the kind becomes the new one.
const createOption = async (kind, name, target = form) => {
  try {
    const { data } = await AiAgentKnowledgeAPI.createProductOption(
      props.agentId,
      { kind, name }
    );
    options.value = [...options.value, data];
    target[`${kind}_id`] = data.id;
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
  if (!isEditing.value) {
    formData.append('sku', valueOf(form, 'sku'));
    if (!isVariant.value) formData.append('product_type', productType.value);
  }
  FIELDS[productType.value].forEach(field => {
    const value = valueOf(form, field);
    if (!isEditing.value || String(value) !== openedValues.value[field]) {
      formData.append(field, value);
    }
  });
  if (!isEditing.value && isVariable.value) {
    variants.value.forEach(variant => {
      VARIANT_FIELDS.forEach(field => {
        formData.append(`variants[][${field}]`, valueOf(variant, field));
      });
    });
  }
  if (imageFile.value) formData.append('image', imageFile.value);
  return formData;
};

const save = formData => {
  if (isEditing.value) {
    return AiAgentKnowledgeAPI.updateProduct(
      props.agentId,
      productId.value,
      formData
    );
  }
  if (isVariant.value) {
    return AiAgentKnowledgeAPI.createProductVariant(
      props.agentId,
      parent.value.id,
      formData
    );
  }
  return AiAgentKnowledgeAPI.createProduct(props.agentId, formData);
};

const submit = async () => {
  if (!canSubmit.value) return;

  isSaving.value = true;
  try {
    await save(buildFormData());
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
    :title="title"
    :confirm-button-label="confirmLabel"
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
            v-if="shownImage"
            :src="shownImage"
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
            {{
              isVariant
                ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_IMAGE_HINT')
                : t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.IMAGE_HINT')
            }}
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
      <div v-if="!isEditing && !isVariant" class="flex flex-col gap-1">
        <span class="mb-0.5 text-heading-3 text-n-slate-12">
          {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPE') }}
        </span>
        <Select
          v-model="productType"
          data-testid="product-type"
          :options="productTypes"
          :aria-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPE')"
        />
        <span class="text-label-small text-n-slate-11">
          {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRODUCT_TYPE_HINT') }}
        </span>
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
        v-if="isVariant"
        id="ai-agent-product-variant-name"
        v-model="form.variant_name"
        :maxlength="MAX_VARIANT_NAME_LENGTH"
        :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME')"
        :placeholder="
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME_PLACEHOLDER')
        "
      />
      <template v-else>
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
      </template>
      <ProductPricingFields
        v-if="!isVariable"
        v-model:price-type="form.price_type"
        v-model:price="form.price"
        v-model:price-unit-id="form.price_unit_id"
        v-model:stock="form.stock"
        v-model:bonus="form.bonus"
        id-prefix="ai-agent-product"
        :price-units="optionsOf('price_unit')"
        :currency="currency"
        @create-unit="createOption('price_unit', $event)"
        @manage-units="manageDialogRef.open('price_unit')"
      />
      <p
        v-else-if="isEditing"
        class="text-body-main text-n-slate-11"
        data-testid="variants-hint"
      >
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANTS_EDIT_HINT') }}
      </p>
      <section v-else class="flex flex-col gap-3">
        <div class="flex flex-col gap-1">
          <h3 class="text-heading-3 text-n-slate-12">
            {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANTS') }}
          </h3>
          <p class="text-label-small text-n-slate-11">
            {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANTS_HINT') }}
          </p>
        </div>
        <div
          v-for="(variant, index) in variants"
          :key="variant.key"
          data-testid="variant-row"
          class="flex flex-col gap-4 p-4 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak"
        >
          <div class="flex items-center justify-between gap-2">
            <span class="text-heading-3 text-n-slate-12">
              {{
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NUMBER', {
                  number: index + 1,
                })
              }}
            </span>
            <Button
              v-if="variants.length > 1"
              type="button"
              :aria-label="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.REMOVE_VARIANT', {
                  number: index + 1,
                })
              "
              icon="i-lucide-trash-2"
              color="slate"
              variant="ghost"
              size="sm"
              @click="removeVariant(variant.key)"
            />
          </div>
          <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
            <Input
              :id="`ai-agent-variant-${variant.key}-name`"
              v-model="variant.variant_name"
              :maxlength="MAX_VARIANT_NAME_LENGTH"
              :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME')"
              :placeholder="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME_PLACEHOLDER')
              "
            />
            <Input
              :id="`ai-agent-variant-${variant.key}-sku`"
              v-model="variant.sku"
              :maxlength="MAX_SKU_LENGTH"
              :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU')"
              :placeholder="
                t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_SKU_PLACEHOLDER')
              "
            />
          </div>
          <ProductPricingFields
            v-model:price-type="variant.price_type"
            v-model:price="variant.price"
            v-model:price-unit-id="variant.price_unit_id"
            v-model:stock="variant.stock"
            v-model:bonus="variant.bonus"
            :id-prefix="`ai-agent-variant-${variant.key}`"
            :price-units="optionsOf('price_unit')"
            :currency="currency"
            @create-unit="createOption('price_unit', $event, variant)"
            @manage-units="manageDialogRef.open('price_unit')"
          />
        </div>
        <Button
          type="button"
          class="self-start"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.ADD_ANOTHER_VARIANT')"
          icon="i-lucide-plus"
          color="slate"
          variant="faded"
          size="sm"
          @click="addVariant"
        />
      </section>
    </div>
    <ManageProductOptionsDialog
      ref="manageDialogRef"
      :agent-id="agentId"
      :options="options"
      @changed="onOptionsChanged"
    />
  </Dialog>
</template>
