<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAiAgentInboxStatus } from 'dashboard/composables/useAiAgentInboxStatus';

import AiAgentTakeoverDialog from 'dashboard/components-next/Conversation/AiAgentTakeoverDialog.vue';
import ToggleField from './ToggleField.vue';

// A connected inbox of the agent with its on/off switch, which applies at once rather than with Save. Turning it on
// asks first which open conversations the agent takes over (see AiAgentTakeoverDialog).
const props = defineProps({
  inbox: { type: Object, required: true },
});

const { t } = useI18n();
const { isActive, setActive } = useAiAgentInboxStatus(
  computed(() => props.inbox)
);

const takeoverDialog = ref(null);
const enabled = computed({
  get: () => isActive.value,
  set: active => (active ? takeoverDialog.value.open() : setActive(false)),
});
</script>

<template>
  <ToggleField
    v-model="enabled"
    :title="inbox.name"
    :description="
      isActive
        ? t('AI_AGENTS.INBOX_STATUS.ON')
        : t('AI_AGENTS.INBOX_STATUS.OFF')
    "
  />
  <AiAgentTakeoverDialog
    ref="takeoverDialog"
    :inbox="inbox"
    @confirm="takeover => setActive(true, takeover)"
  />
</template>
