import { computed, ref, unref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';

export const AI_AGENT_INBOX_STATUS = {
  ACTIVE: 'active',
  INACTIVE: 'inactive',
};

// Which open conversations turning the AI agent on takes over from people (see AiAgentTakeoverDialog).
export const AI_AGENT_TAKEOVER_SCOPE = {
  NONE: 'none',
  UNASSIGNED: 'unassigned',
  ALL: 'all',
};

/**
 * Whether the AI agent connected to an inbox takes new work there (inbox.ai_agent.status), and the switch that turns
 * it on or off. Off, new and reopened conversations go to people; conversations the agent already handles stay with it,
 * except those it took over when turned on, which go back to their agents gradually.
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

  const turnedMessage = (active, takeover) => {
    if (!active) return t('AI_AGENTS.INBOX_STATUS.TURNED_OFF');
    return takeover === AI_AGENT_TAKEOVER_SCOPE.NONE
      ? t('AI_AGENTS.INBOX_STATUS.TURNED_ON')
      : t('AI_AGENTS.INBOX_STATUS.TURNED_ON_TAKEOVER');
  };

  // takeover: an AI_AGENT_TAKEOVER_SCOPE, when turning the agent on.
  const setActive = async (active, takeover = AI_AGENT_TAKEOVER_SCOPE.NONE) => {
    if (isUpdating.value) return;

    isUpdating.value = true;
    try {
      await store.dispatch('inboxes/updateAiAgentStatus', {
        inboxId: unref(inbox).id,
        aiAgentId: aiAgent.value.id,
        status: active
          ? AI_AGENT_INBOX_STATUS.ACTIVE
          : AI_AGENT_INBOX_STATUS.INACTIVE,
        takeover: active ? takeover : undefined,
      });
      useAlert(turnedMessage(active, takeover));
    } catch (error) {
      useAlert(t('AI_AGENTS.INBOX_STATUS.ERROR'));
    } finally {
      isUpdating.value = false;
    }
  };

  return { aiAgent, isActive, isUpdating, setActive };
}
