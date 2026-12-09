<script setup>
import { computed, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';

import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';

const props = defineProps({
  agentId: {
    type: Number,
    required: true,
  },
});

// converted: the product, now a variable one with its first variant.
const emit = defineEmits(['converted']);

const MAX_SKU_LENGTH = 64;
const MAX_VARIANT_NAME_LENGTH = 255;

const { t } = useI18n();

const dialogRef = ref(null);
// The simple product being converted.
const product = ref(null);
const isSaving = ref(false);
// A blank SKU is generated.
const form = reactive({ variantName: '', sku: '' });

const canSubmit = computed(() => Boolean(form.variantName.trim()));

const open = selected => {
  product.value = selected;
  form.variantName = '';
  form.sku = '';
  dialogRef.value.open();
};

const submit = async () => {
  if (!canSubmit.value) return;

  isSaving.value = true;
  try {
    const { data } = await AiAgentKnowledgeAPI.convertProduct(
      props.agentId,
      product.value.id,
      { variantName: form.variantName.trim(), sku: form.sku.trim() }
    );
    useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.SUCCESS'));
    dialogRef.value.close();
    emit('converted', data);
  } catch (error) {
    const message = parseAPIErrorResponse(error);
    useAlert(
      typeof message === 'string'
        ? message
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="xl"
    overflow-y-auto
    :title="
      t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.TITLE', { name: product?.name })
    "
    :description="t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.DESCRIPTION')"
    :confirm-button-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.CONFIRM')"
    :disable-confirm-button="!canSubmit"
    :is-loading="isSaving"
    @confirm="submit"
  >
    <div class="flex flex-col gap-4">
      <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <Input
          id="ai-agent-convert-variant-name"
          v-model="form.variantName"
          :maxlength="MAX_VARIANT_NAME_LENGTH"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME')"
          :placeholder="
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_NAME_PLACEHOLDER')
          "
        />
        <Input
          id="ai-agent-convert-variant-sku"
          v-model="form.sku"
          :maxlength="MAX_SKU_LENGTH"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.SKU')"
          :placeholder="
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.VARIANT_SKU_PLACEHOLDER')
          "
        />
      </div>
      <section
        data-testid="convert-impact"
        class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-2"
      >
        <h3 class="text-heading-3 text-n-slate-12">
          {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.IMPACT_TITLE') }}
        </h3>
        <ul
          class="flex flex-col gap-1 list-disc ps-4 text-body-main text-n-slate-11"
        >
          <li>
            {{
              t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.KEEPS', {
                name: product?.name,
                sku: product?.sku,
              })
            }}
          </li>
          <li>{{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.MOVES') }}</li>
          <li>{{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.CONVERT.ONE_WAY') }}</li>
        </ul>
      </section>
    </div>
  </Dialog>
</template>
