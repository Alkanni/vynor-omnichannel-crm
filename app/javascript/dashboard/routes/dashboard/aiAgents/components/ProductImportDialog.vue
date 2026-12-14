<script setup>
import { computed, onBeforeUnmount, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';

import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import ProductImportRows from './ProductImportRows.vue';

// Imports products from a spreadsheet (see AiAgent::ProductImport): the template, the upload, the preview of what each
// row would do, which is cancelled or confirmed, and the result, polled while the import is saved in the background.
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

const emit = defineEmits(['imported']);

const POLL_INTERVAL_MS = 2000;
const TEMPLATE_LABELS = Object.freeze({
  xlsx: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.TEMPLATE_XLSX',
  csv: 'AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.TEMPLATE_CSV',
});
const ACCEPTED_FILES = '.xlsx,.csv';
const FINISHED_STATUSES = ['completed', 'failed'];
const OPTION_KIND_LABELS = Object.freeze({
  brand: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND',
  category: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CATEGORY',
  price_unit: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.PRICE_UNIT',
});

const { t } = useI18n();
const { run, abort } = useAbortableRequest();

const dialogRef = ref(null);
const fileInputRef = ref(null);
const productImport = ref(null);
const isUploading = ref(false);
const isConfirming = ref(false);
const errorMessage = ref('');
let pollTimer = null;

// upload, then preview, processing while the import is saved, and result.
const step = computed(() => {
  const status = productImport.value?.status;
  if (!status) return 'upload';
  if (status === 'previewed') return 'preview';
  return FINISHED_STATUSES.includes(status) ? 'result' : 'processing';
});
const hasChanges = computed(() =>
  (productImport.value?.groups || []).some(group => group.status === 'valid')
);
// The options the valid groups create, each once.
const newOptions = computed(() => {
  const groups = (productImport.value?.groups || []).filter(
    group => group.status === 'valid'
  );
  const names = groups.flatMap(group =>
    group.new_options.map(
      option => `${t(OPTION_KIND_LABELS[option.kind])}: ${option.name}`
    )
  );
  return [...new Set(names)];
});
const description = computed(() => {
  if (step.value === 'preview') {
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.PREVIEW_DESCRIPTION');
  }
  if (step.value === 'result') {
    return t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.RESULT_DESCRIPTION');
  }
  if (step.value === 'processing') return '';
  return t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.UPLOAD_DESCRIPTION');
});

const stopPolling = () => {
  clearTimeout(pollTimer);
  pollTimer = null;
  abort();
};

const poll = () => {
  pollTimer = setTimeout(async () => {
    try {
      const data = await run(async signal => {
        const response = await AiAgentKnowledgeAPI.getProductImport(
          props.agentId,
          productImport.value.id,
          { signal }
        );
        return response.data;
      });
      if (!data) return;
      productImport.value = data;
      if (FINISHED_STATUSES.includes(data.status)) {
        emit('imported');
      } else {
        poll();
      }
    } catch {
      errorMessage.value = t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.LOAD_ERROR');
    }
  }, POLL_INTERVAL_MS);
};

const open = () => {
  productImport.value = null;
  errorMessage.value = '';
  dialogRef.value.open();
};

const downloadTemplate = async format => {
  try {
    const { data } = await AiAgentKnowledgeAPI.getProductImportTemplate(
      props.agentId,
      format
    );
    const url = URL.createObjectURL(data);
    const link = document.createElement('a');
    link.href = url;
    link.download = `products-template.${format}`;
    link.click();
    URL.revokeObjectURL(url);
  } catch {
    errorMessage.value = t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.TEMPLATE_ERROR');
  }
};

const onFileChosen = async event => {
  const [file] = event.target.files;
  if (!file) return;
  isUploading.value = true;
  errorMessage.value = '';
  try {
    const { data } = await AiAgentKnowledgeAPI.previewProductImport(
      props.agentId,
      file
    );
    productImport.value = data;
  } catch (error) {
    errorMessage.value = parseAPIErrorResponse(error);
  } finally {
    isUploading.value = false;
    // The same file can be chosen again after it is fixed.
    fileInputRef.value.value = '';
  }
};

const confirmImport = async () => {
  isConfirming.value = true;
  errorMessage.value = '';
  try {
    const { data } = await AiAgentKnowledgeAPI.confirmProductImport(
      props.agentId,
      productImport.value.id
    );
    productImport.value = data;
    poll();
  } catch (error) {
    errorMessage.value = parseAPIErrorResponse(error);
  } finally {
    isConfirming.value = false;
  }
};

// Closing a preview cancels it; an import being saved goes on, and its result is in the import history.
const onClose = () => {
  stopPolling();
  if (step.value === 'preview') {
    AiAgentKnowledgeAPI.cancelProductImport(
      props.agentId,
      productImport.value.id
    ).catch(() => {});
  }
  productImport.value = null;
};

onBeforeUnmount(stopPolling);

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.TITLE')"
    :description="description"
    :cancel-button-label="
      step === 'preview'
        ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.CANCEL')
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.CLOSE')
    "
    :confirm-button-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.CONFIRM')"
    :show-confirm-button="step === 'preview'"
    :disable-confirm-button="!hasChanges"
    :is-loading="isConfirming"
    width="3xl"
    overflow-y-auto
    @confirm="confirmImport"
    @close="onClose"
  >
    <div v-if="step === 'upload'" class="flex flex-col gap-4">
      <div class="flex flex-wrap gap-2">
        <Button
          v-for="(label, format) in TEMPLATE_LABELS"
          :key="format"
          :label="t(label)"
          :data-testid="`template-${format}`"
          icon="i-lucide-download"
          color="slate"
          variant="faded"
          size="sm"
          type="button"
          @click="downloadTemplate(format)"
        />
      </div>
      <button
        type="button"
        class="flex flex-col items-center justify-center gap-2 p-6 border border-dashed rounded-xl border-n-weak hover:bg-n-alpha-1 disabled:cursor-wait"
        :disabled="isUploading"
        data-testid="choose-file"
        @click="fileInputRef.click()"
      >
        <Spinner v-if="isUploading" />
        <Icon v-else icon="i-lucide-upload" class="size-6 text-n-slate-10" />
        <span class="text-heading-3 text-n-slate-12">
          {{
            isUploading
              ? t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.UPLOADING')
              : t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.CHOOSE_FILE')
          }}
        </span>
      </button>
      <input
        ref="fileInputRef"
        type="file"
        :accept="ACCEPTED_FILES"
        class="hidden"
        data-testid="file-input"
        @change="onFileChosen"
      />
    </div>

    <div
      v-else-if="step === 'processing'"
      class="flex flex-col items-center gap-3 py-6 text-center"
    >
      <Spinner />
      <p class="text-body-main text-n-slate-11">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.PROCESSING') }}
      </p>
    </div>

    <div v-else class="flex flex-col gap-3">
      <p class="text-body-main text-n-slate-12" data-testid="import-summary">
        {{
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.SUMMARY', {
            filename: productImport.filename,
            rows: productImport.summary.rows,
            groups: productImport.summary.groups,
          })
        }}
      </p>
      <p class="text-label-small text-n-slate-11">
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.COUNTS_NOTE') }}
      </p>
      <p
        v-if="step === 'preview' && newOptions.length"
        class="text-body-main text-n-slate-11"
        data-testid="new-options"
      >
        {{
          t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.NEW_OPTIONS', {
            options: newOptions.join(', '),
          })
        }}
      </p>
      <p
        v-if="step === 'preview' && !hasChanges"
        class="text-body-main text-n-amber-11"
        data-testid="no-changes"
      >
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.NO_CHANGES') }}
      </p>
      <p
        v-if="productImport.status === 'failed'"
        class="text-body-main text-n-ruby-11"
      >
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.IMPORT.FAILED') }}
      </p>
      <ProductImportRows
        :rows="productImport.rows"
        :groups="productImport.groups"
        :currency="currency"
      />
    </div>

    <p
      v-if="errorMessage"
      class="text-body-main text-n-ruby-11"
      data-testid="import-error"
    >
      {{ errorMessage }}
    </p>
  </Dialog>
</template>
