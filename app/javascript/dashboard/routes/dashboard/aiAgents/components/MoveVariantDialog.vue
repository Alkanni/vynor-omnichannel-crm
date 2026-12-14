<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';

import ComboBox from 'dashboard/components-next/combobox/ComboBox.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

const props = defineProps({
  agentId: {
    type: Number,
    required: true,
  },
});

// moved: the variant, now of its target variable product.
const emit = defineEmits(['moved']);

// What a field without a value shows.
const EMPTY_VALUE = '-';
// What a variant shares with its variable product, so takes from its target (see AiAgents::Catalog::Lifecycle#move!).
const SHARED_FIELDS = Object.freeze([
  { label: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.NAME', value: p => p.name },
  {
    label: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.DESCRIPTION',
    value: p => p.description,
  },
  {
    label: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.BRAND',
    value: p => p.brand?.name,
  },
  {
    label: 'AI_AGENTS.KNOWLEDGE.PRODUCT.FORM.CATEGORY',
    value: p => p.category?.name,
  },
]);

const { t } = useI18n();
const { run, abort, isPending } = useAbortableRequest();

const dialogRef = ref(null);
const variant = ref(null);
// The variable product the variant belongs to.
const parent = ref(null);
// The active variable products the variant can move to.
const targets = ref([]);
const targetId = ref('');
const hasError = ref(false);
const isSaving = ref(false);

const target = computed(() =>
  targets.value.find(product => product.id === targetId.value)
);
const targetOptions = computed(() =>
  targets.value.map(product => ({
    value: product.id,
    label: t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TARGET_OPTION', {
      name: product.name,
      sku: product.sku,
    }),
  }))
);
const changes = computed(() =>
  SHARED_FIELDS.map(({ label, value }) =>
    t('AI_AGENTS.KNOWLEDGE.PRODUCT.HISTORY.FIELD_CHANGE', {
      field: t(label),
      from: value(parent.value) || EMPTY_VALUE,
      to: value(target.value) || EMPTY_VALUE,
    })
  )
);

const open = async (selected, currentParent) => {
  variant.value = selected;
  parent.value = currentParent;
  targets.value = [];
  targetId.value = '';
  hasError.value = false;
  dialogRef.value.open();
  try {
    const data = await run(async signal => {
      const response = await AiAgentKnowledgeAPI.getProducts(props.agentId, {
        status: 'active',
        signal,
      });
      return response.data;
    });
    if (!data) return;
    targets.value = data.payload.filter(
      product =>
        product.product_type === 'variable' && product.id !== currentParent.id
    );
  } catch {
    hasError.value = true;
  }
};

const submit = async () => {
  if (!target.value) return;

  isSaving.value = true;
  try {
    const { data } = await AiAgentKnowledgeAPI.moveProductVariant(
      props.agentId,
      variant.value.id,
      target.value.id
    );
    useAlert(t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.SUCCESS'));
    dialogRef.value.close();
    emit('moved', data);
  } catch (error) {
    const message = parseAPIErrorResponse(error);
    useAlert(
      typeof message === 'string'
        ? message
        : t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.ERROR')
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
    :title="
      t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TITLE', {
        name: variant?.variant_name,
      })
    "
    :description="
      t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.DESCRIPTION', { name: parent?.name })
    "
    :confirm-button-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.CONFIRM')"
    :disable-confirm-button="!target"
    :is-loading="isSaving"
    @confirm="submit"
    @close="abort"
  >
    <div v-if="isPending" class="flex justify-center py-6">
      <Spinner />
    </div>
    <p v-else-if="hasError" class="text-body-main text-n-ruby-11">
      {{ t('AI_AGENTS.KNOWLEDGE.LOAD_ERROR') }}
    </p>
    <p
      v-else-if="!targets.length"
      data-testid="no-targets"
      class="text-body-main text-n-slate-11"
    >
      {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.NO_TARGETS') }}
    </p>
    <div v-else class="flex flex-col gap-4">
      <div class="flex flex-col gap-1">
        <span class="mb-0.5 text-heading-3 text-n-slate-12">
          {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TARGET') }}
        </span>
        <ComboBox
          v-model="targetId"
          :options="targetOptions"
          :placeholder="
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.TARGET_PLACEHOLDER')
          "
          :search-placeholder="
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.SEARCH_PLACEHOLDER')
          "
          :empty-state="t('AI_AGENTS.KNOWLEDGE.PRODUCT.NO_RESULTS')"
        />
      </div>
      <section
        v-if="target"
        data-testid="move-impact"
        class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-2"
      >
        <h3 class="text-heading-3 text-n-slate-12">
          {{
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.SHARES', { name: target.name })
          }}
        </h3>
        <ul class="flex flex-col gap-1 list-none">
          <li
            v-for="(change, index) in changes"
            :key="index"
            class="break-words text-body-main text-n-slate-11"
          >
            {{ change }}
          </li>
        </ul>
        <p class="text-body-main text-n-slate-11">
          {{
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.MOVE.KEEPS', {
              name: variant.variant_name,
              sku: variant.sku,
            })
          }}
        </p>
      </section>
    </div>
  </Dialog>
</template>
