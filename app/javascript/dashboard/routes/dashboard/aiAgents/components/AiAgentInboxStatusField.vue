<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAiAgentInboxStatus } from 'dashboard/composables/useAiAgentInboxStatus';

import ToggleField from './ToggleField.vue';

// A connected inbox of the agent with its on/off switch, which applies at once rather than with Save.
const props = defineProps({
  inbox: { type: Object, required: true },
});

const { t } = useI18n();
const { isActive, setActive } = useAiAgentInboxStatus(
  computed(() => props.inbox)
);

const enabled = computed({
  get: () => isActive.value,
  set: setActive,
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
</template>
