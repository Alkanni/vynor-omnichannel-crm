<script>
import { mapActions } from 'vuex';
import { useRouter } from 'vue-router';
import PreChatForm from '../components/PreChat/Form.vue';
import configMixin from '../mixins/configMixin';
import { ON_CONVERSATION_CREATED } from '../constants/widgetBusEvents';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';

export default {
  components: {
    PreChatForm,
  },
  mixins: [configMixin],
  setup() {
    const router = useRouter();
    return { router };
  },
  mounted() {
    // Register event listener for conversation creation
    emitter.on(ON_CONVERSATION_CREATED, this.handleConversationCreated);
  },
  beforeUnmount() {
    emitter.off(ON_CONVERSATION_CREATED, this.handleConversationCreated);
  },
  methods: {
    ...mapActions('conversation', ['clearConversations']),
    ...mapActions('conversationAttributes', ['clearConversationAttributes']),
    handleConversationCreated() {
      // Redirect to messages page after conversation is created
      this.router.replace({ name: 'messages' });
      // Only after successful navigation, reset the isUpdatingRoute UIflag in app/javascript/widget/router.js
      // See issue: https://github.com/chatwoot/chatwoot/issues/10736
    },

    showSubmitError() {
      emitter.emit(BUS_EVENTS.SHOW_ALERT, {
        message: this.$t('PRE_CHAT_FORM.SUBMIT_ERROR'),
      });
    },
    onSubmit({
      fullName,
      emailAddress,
      message,
      activeCampaignId,
      phoneNumber,
      contactCustomAttributes,
      conversationCustomAttributes,
    }) {
      // Contact custom attributes are sent within the same request that
      // identifies the contact. A separate update call would race the contact
      // merge on the server (matching email/phone) and write the values to
      // the destroyed contact, silently losing them.
      if (activeCampaignId) {
        emitter.emit('execute-campaign', {
          campaignId: activeCampaignId,
          customAttributes: conversationCustomAttributes,
        });
        this.$store
          .dispatch('contacts/update', {
            user: {
              email: emailAddress,
              name: fullName,
              phone_number: phoneNumber,
              custom_attributes: contactCustomAttributes,
            },
          })
          .catch(this.showSubmitError);
      } else {
        this.clearConversations();
        this.clearConversationAttributes();
        // On failure the form stays filled in, so the visitor can submit it again.
        this.$store
          .dispatch('conversation/createConversation', {
            fullName: fullName,
            emailAddress: emailAddress,
            message: message,
            phoneNumber: phoneNumber,
            customAttributes: conversationCustomAttributes,
            contactCustomAttributes: contactCustomAttributes,
          })
          .catch(this.showSubmitError);
      }
    },
  },
};
</script>

<template>
  <div class="flex flex-1 overflow-auto">
    <PreChatForm :options="preChatFormOptions" @submit-pre-chat="onSubmit" />
  </div>
</template>
