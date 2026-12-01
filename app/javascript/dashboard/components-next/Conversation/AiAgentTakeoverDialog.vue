<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { AI_AGENT_TAKEOVER_SCOPE } from 'dashboard/composables/useAiAgentInboxStatus';
import AiAgentsAPI from 'dashboard/api/aiAgents';

import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Confirms turning the AI agent on for an inbox and asks which of its open conversations the agent takes over: none
// unless chosen, those without an assignee, and only with those also the ones agents handle (#220).
const props = defineProps({
  inbox: { type: Object, required: true },
});

const emit = defineEmits(['confirm']);

const { t } = useI18n();

const dialogRef = ref(null);
const counts = ref(null);
const takeUnassigned = ref(false);
const takeAssigned = ref(false);

const scope = computed(() => {
  if (!takeUnassigned.value) return AI_AGENT_TAKEOVER_SCOPE.NONE;
  return takeAssigned.value
    ? AI_AGENT_TAKEOVER_SCOPE.ALL
    : AI_AGENT_TAKEOVER_SCOPE.UNASSIGNED;
});

const setTakeUnassigned = value => {
  takeUnassigned.value = value;
  if (!value) takeAssigned.value = false;
};

const open = async () => {
  counts.value = null;
  takeUnassigned.value = false;
  takeAssigned.value = false;
  dialogRef.value.open();
  try {
    const { data } = await AiAgentsAPI.getOpenConversations(
      props.inbox.ai_agent.id,
      props.inbox.id
    );
    counts.value = data;
  } catch (error) {
    dialogRef.value.close();
    useAlert(t('AI_AGENTS.TAKEOVER.COUNT_ERROR'));
  }
};

const confirm = () => {
  emit('confirm', scope.value);
  dialogRef.value.close();
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="t('AI_AGENTS.TAKEOVER.TITLE', { inbox: inbox.name })"
    :description="
      t('AI_AGENTS.TAKEOVER.DESCRIPTION', { agent: inbox.ai_agent.name })
    "
    :confirm-button-label="t('AI_AGENTS.TAKEOVER.CONFIRM')"
    :disable-confirm-button="!counts"
    @confirm="confirm"
  >
    <div class="flex flex-col gap-4">
      <p class="mb-0 text-body-main text-n-slate-12">
        {{
          counts
            ? t('AI_AGENTS.TAKEOVER.COUNTS', {
                total: counts.unassigned + counts.assigned,
                unassigned: counts.unassigned,
                assigned: counts.assigned,
              })
            : t('AI_AGENTS.TAKEOVER.LOADING')
        }}
      </p>
      <label class="flex items-center gap-2 text-body-main text-n-slate-12">
        <Checkbox
          :model-value="takeUnassigned"
          @update:model-value="setTakeUnassigned"
        />
        {{ t('AI_AGENTS.TAKEOVER.UNASSIGNED') }}
      </label>
      <label
        class="flex items-center gap-2 text-body-main"
        :class="takeUnassigned ? 'text-n-slate-12' : 'text-n-slate-10'"
      >
        <Checkbox v-model="takeAssigned" :disabled="!takeUnassigned" />
        {{ t('AI_AGENTS.TAKEOVER.ASSIGNED') }}
      </label>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ t('AI_AGENTS.TAKEOVER.NOTE') }}
      </p>
    </div>
  </Dialog>
</template>
