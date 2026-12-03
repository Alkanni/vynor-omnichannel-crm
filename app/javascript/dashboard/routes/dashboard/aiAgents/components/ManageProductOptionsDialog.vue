<script setup>
import { computed, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentKnowledgeAPI from 'dashboard/api/aiAgentKnowledge';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';

import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';

// Adds, renames, and deletes the options of one kind (brand, category, or price_unit). The parent reloads the options
// after each change (changed).
const props = defineProps({
  agentId: {
    type: Number,
    required: true,
  },
  // The options of every kind: { id, kind, name }.
  options: {
    type: Array,
    required: true,
  },
});

const emit = defineEmits(['changed']);

const MAX_NAME_LENGTH = 100;

const { t } = useI18n();

const dialogRef = ref(null);
const kind = ref('brand');
const newName = ref('');
// The edited name of each option by id, until it is saved.
const names = reactive({});
const busy = ref(false);

const title = computed(
  () =>
    ({
      brand: t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.MANAGE_TITLE.BRAND'),
      category: t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.MANAGE_TITLE.CATEGORY'),
      price_unit: t(
        'AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.MANAGE_TITLE.PRICE_UNIT'
      ),
    })[kind.value]
);
const kindOptions = computed(() =>
  props.options.filter(option => option.kind === kind.value)
);
const nameOf = option => names[option.id] ?? option.name;
const isRenamed = option =>
  Boolean(nameOf(option).trim()) && nameOf(option).trim() !== option.name;

const open = optionKind => {
  kind.value = optionKind;
  newName.value = '';
  Object.keys(names).forEach(id => delete names[id]);
  dialogRef.value.open();
};

// fallback: the message when the API gives none.
const run = async (request, fallback) => {
  busy.value = true;
  try {
    await request();
    emit('changed');
    return true;
  } catch (error) {
    const message = parseAPIErrorResponse(error);
    useAlert(typeof message === 'string' ? message : fallback);
    return false;
  } finally {
    busy.value = false;
  }
};

const addOption = async () => {
  const name = newName.value.trim();
  if (!name || busy.value) return;

  const added = await run(
    () =>
      AiAgentKnowledgeAPI.createProductOption(props.agentId, {
        kind: kind.value,
        name,
      }),
    t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.SAVE_ERROR')
  );
  if (added) newName.value = '';
};

const renameOption = async option => {
  const renamed = await run(
    () =>
      AiAgentKnowledgeAPI.updateProductOption(
        props.agentId,
        option.id,
        nameOf(option).trim()
      ),
    t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.SAVE_ERROR')
  );
  if (renamed) delete names[option.id];
};

const deleteOption = option =>
  run(
    () => AiAgentKnowledgeAPI.deleteProductOption(props.agentId, option.id),
    t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.DELETE_ERROR')
  );

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="lg"
    overflow-y-auto
    :title="title"
    :description="t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.MANAGE_DESCRIPTION')"
    :cancel-button-label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.CLOSE')"
    :show-confirm-button="false"
    @confirm="addOption"
  >
    <div class="flex flex-col gap-4">
      <div class="flex items-end gap-2">
        <Input
          v-model="newName"
          class="flex-1"
          :maxlength="MAX_NAME_LENGTH"
          :placeholder="
            t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.NEW_PLACEHOLDER')
          "
        />
        <Button
          type="button"
          :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.ADD')"
          icon="i-lucide-plus"
          :disabled="!newName.trim() || busy"
          @click="addOption"
        />
      </div>
      <p
        v-if="!kindOptions.length"
        class="py-4 text-center text-body-main text-n-slate-11"
      >
        {{ t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.MANAGE_EMPTY') }}
      </p>
      <ul v-else class="flex flex-col gap-2">
        <li
          v-for="option in kindOptions"
          :key="option.id"
          class="flex items-center gap-2"
        >
          <Input
            :model-value="nameOf(option)"
            class="flex-1"
            :maxlength="MAX_NAME_LENGTH"
            :aria-label="
              t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.NAME_LABEL', {
                name: option.name,
              })
            "
            @update:model-value="names[option.id] = $event"
          />
          <Button
            v-if="isRenamed(option)"
            type="button"
            :label="t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.RENAME')"
            size="sm"
            :disabled="busy"
            @click="renameOption(option)"
          />
          <Button
            type="button"
            :aria-label="
              t('AI_AGENTS.KNOWLEDGE.PRODUCT.OPTIONS.DELETE', {
                name: option.name,
              })
            "
            icon="i-lucide-trash-2"
            color="slate"
            variant="ghost"
            size="sm"
            :disabled="busy"
            @click="deleteOption(option)"
          />
        </li>
      </ul>
    </div>
  </Dialog>
</template>
