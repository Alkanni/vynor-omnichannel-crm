<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { useAiAgentInboxStatus } from 'dashboard/composables/useAiAgentInboxStatus';

import AiAgentTakeoverDialog from './AiAgentTakeoverDialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// Turns the AI agent on or off for the inbox the conversation list shows; for administrators only. Turning it on asks
// first which open conversations it takes over (see AiAgentTakeoverDialog). The panel is placed against the nearest
// positioned ancestor (the header's actions), so it stays inside the narrow list column.
const props = defineProps({
  inbox: { type: Object, required: true },
});

const { t } = useI18n();
const { isAdmin } = useAdmin();
const { aiAgent, isActive, isUpdating, setActive } = useAiAgentInboxStatus(
  computed(() => props.inbox)
);

const showPanel = ref(false);
const takeoverDialog = ref(null);
const enabled = computed({
  get: () => isActive.value,
  set: active => (active ? takeoverDialog.value.open() : setActive(false)),
});
const statusLabel = computed(() =>
  isActive.value
    ? t('AI_AGENTS.INBOX_STATUS.ON')
    : t('AI_AGENTS.INBOX_STATUS.OFF')
);
</script>

<!-- eslint-disable-next-line vue/no-root-v-if -->
<template>
  <div v-if="isAdmin && aiAgent" v-on-clickaway="() => (showPanel = false)">
    <Button
      v-tooltip.top-end="statusLabel"
      :aria-label="statusLabel"
      :icon="isActive ? 'i-lucide-bot' : 'i-lucide-bot-off'"
      :color="isActive ? 'teal' : 'slate'"
      variant="faded"
      size="xs"
      :is-loading="isUpdating"
      @click="showPanel = !showPanel"
    />
    <div
      v-if="showPanel"
      class="absolute z-50 flex flex-col gap-2 p-3 mt-1 shadow-lg w-72 top-full ltr:right-0 rtl:left-0 rounded-xl bg-n-alpha-3 backdrop-blur-[100px] outline outline-1 outline-n-container"
    >
      <div class="flex items-center justify-between gap-2">
        <div class="flex flex-col min-w-0">
          <span class="truncate text-heading-3 text-n-slate-12">
            {{ aiAgent.name }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ statusLabel }}
          </span>
        </div>
        <Switch v-model="enabled" />
      </div>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ t('AI_AGENTS.INBOX_STATUS.ON_DESCRIPTION') }}
      </p>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ t('AI_AGENTS.INBOX_STATUS.OFF_DESCRIPTION') }}
      </p>
    </div>
    <AiAgentTakeoverDialog
      ref="takeoverDialog"
      :inbox="inbox"
      @confirm="takeover => setActive(true, takeover)"
    />
  </div>
</template>
