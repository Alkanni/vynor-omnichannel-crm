import { computed, ref, unref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';

export const AI_AGENT_INBOX_STATUS = {
  ACTIVE: 'active',
  INACTIVE: 'inactive',
};

/**
 * Whether the AI agent connected to an inbox takes new work there (inbox.ai_agent.status), and the switch that turns
 * it on or off. Off, new and reopened conversations go to people; conversations the agent already handles stay with it.
 * @param {Object|import('vue').Ref<Object>} inbox - An inbox from the inboxes store.
 */
export function useAiAgentInboxStatus(inbox) {
  const store = useStore();
  const { t } = useI18n();
  const isUpdating = ref(false);

  const aiAgent = computed(() => unref(inbox)?.ai_agent);
  const isActive = computed(
    () => aiAgent.value?.status === AI_AGENT_INBOX_STATUS.ACTIVE
  );

  const setActive = async active => {
    if (isUpdating.value) return;

    isUpdating.value = true;
    try {
      await store.dispatch('inboxes/updateAiAgentStatus', {
        inboxId: unref(inbox).id,
        aiAgentId: aiAgent.value.id,
        status: active
          ? AI_AGENT_INBOX_STATUS.ACTIVE
          : AI_AGENT_INBOX_STATUS.INACTIVE,
      });
      useAlert(
        active
          ? t('AI_AGENTS.INBOX_STATUS.TURNED_ON')
          : t('AI_AGENTS.INBOX_STATUS.TURNED_OFF')
      );
    } catch (error) {
      useAlert(t('AI_AGENTS.INBOX_STATUS.ERROR'));
    } finally {
      isUpdating.value = false;
    }
  };

  return { aiAgent, isActive, isUpdating, setActive };
}
