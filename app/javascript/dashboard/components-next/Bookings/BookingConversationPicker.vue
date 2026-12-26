<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useDebounceFn } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import ContactAPI from 'dashboard/api/contacts';
import {
  MIN_SEARCH_LENGTH,
  createContactSearcher,
} from 'dashboard/components-next/NewConversation/helpers/composeConversationHelper';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import RadioCard from 'dashboard/components-next/radioCard/RadioCard.vue';

// selected: the conversation a booking added from the Bookings page belongs to (its display id), with the contact's
// name for the booking form (#209). A booking is always recorded in a conversation, so a contact without one the user
// can open cannot get one here.
const emit = defineEmits(['selected']);

const SEARCH_DEBOUNCE_MS = 400;

const { t } = useI18n();
const inboxById = useMapGetter('inboxes/getInbox');
const searchContacts = createContactSearcher();
const conversationsRequest = useAbortableRequest();

const dialogRef = ref(null);
const query = ref('');
// The contacts found for searchedQuery. A contact has no email or phone number on every channel (Telegram, for one),
// so the search keeps those too.
const contacts = ref([]);
const searchedQuery = ref('');
const isSearching = ref(false);
const contact = ref(null);
// The contact's latest conversations the user can open (see Contacts::ConversationsController), newest first.
const conversations = ref([]);
const conversationsError = ref(false);
const conversationId = ref(null);

const isQueryLongEnough = computed(
  () => query.value.trim().length >= MIN_SEARCH_LENGTH
);
const hasNoContacts = computed(
  () =>
    isQueryLongEnough.value &&
    !isSearching.value &&
    searchedQuery.value === query.value.trim() &&
    !contacts.value.length
);
const hasNoConversations = computed(
  () =>
    contact.value &&
    !conversationsRequest.isPending.value &&
    !conversationsError.value &&
    !conversations.value.length
);

const contactDetail = ({ phoneNumber, email }) => phoneNumber || email || '';

const conversationLabel = conversation =>
  t('BOOKINGS.PICKER.CONVERSATION', {
    id: conversation.id,
    inbox: inboxById.value(conversation.inbox_id).name || '',
  });

const conversationStatus = conversation =>
  t(`CHAT_LIST.CHAT_STATUS_FILTER_ITEMS.${conversation.status}.TEXT`);

const search = useDebounceFn(async () => {
  const typed = query.value.trim();
  try {
    const results = await searchContacts(typed, { reachableOnly: false });
    // A newer search replaced this one, and its results come with it.
    if (results === null) return;
    contacts.value = results;
    searchedQuery.value = typed;
  } catch {
    contacts.value = [];
    searchedQuery.value = '';
    useAlert(t('BOOKINGS.PICKER.SEARCH_ERROR'));
  }
  isSearching.value = false;
}, SEARCH_DEBOUNCE_MS);

watch(query, () => {
  isSearching.value = isQueryLongEnough.value;
  search();
});

const chooseContact = async selected => {
  contact.value = selected;
  conversations.value = [];
  conversationId.value = null;
  conversationsError.value = false;
  try {
    // The list is set in the request, so a contact chosen after it never shows this one's conversations.
    await conversationsRequest.run(async signal => {
      const { data } = await ContactAPI.getConversations(selected.id);
      if (signal.aborted) return;
      conversations.value = data.payload;
      conversationId.value = data.payload[0]?.id ?? null;
    });
  } catch {
    conversationsError.value = true;
  }
};

const changeContact = () => {
  conversationsRequest.abort();
  contact.value = null;
  conversations.value = [];
  conversationId.value = null;
  conversationsError.value = false;
};

const open = () => {
  changeContact();
  query.value = '';
  contacts.value = [];
  searchedQuery.value = '';
  dialogRef.value.open();
};

const confirm = () => {
  if (!conversationId.value) return;

  emit('selected', {
    conversationId: conversationId.value,
    customerName: contact.value.name || '',
  });
  dialogRef.value.close();
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="t('BOOKINGS.FORM.NEW_TITLE')"
    :description="t('BOOKINGS.PICKER.DESCRIPTION')"
    :confirm-button-label="t('BOOKINGS.PICKER.CONTINUE')"
    :disable-confirm-button="!conversationId"
    @confirm="confirm"
  >
    <div class="flex flex-col gap-3">
      <template v-if="!contact">
        <Input
          id="booking-contact-search"
          v-model="query"
          type="search"
          :label="t('BOOKINGS.PICKER.CONTACT')"
          :placeholder="t('BOOKINGS.PICKER.SEARCH')"
        />
        <div v-if="isSearching" class="flex justify-center p-2">
          <Spinner />
        </div>
        <p v-else-if="hasNoContacts" class="text-body-main text-n-slate-11">
          {{ t('BOOKINGS.PICKER.NO_CONTACTS') }}
        </p>
        <ul
          v-else-if="isQueryLongEnough && contacts.length"
          class="flex flex-col max-h-64 overflow-y-auto"
        >
          <li v-for="found in contacts" :key="found.id">
            <button
              type="button"
              class="flex flex-col w-full gap-0.5 px-3 py-2 rounded-lg text-start hover:bg-n-alpha-2 focus-visible:bg-n-alpha-2"
              @click="chooseContact(found)"
            >
              <span class="text-body-main text-n-slate-12">
                {{ found.name }}
              </span>
              <span
                v-if="contactDetail(found)"
                class="text-label-small text-n-slate-11"
              >
                {{ contactDetail(found) }}
              </span>
            </button>
          </li>
        </ul>
      </template>
      <template v-else>
        <div class="flex items-center justify-between gap-3">
          <div class="flex flex-col min-w-0 gap-0.5">
            <span class="text-label-small text-n-slate-11">
              {{ t('BOOKINGS.PICKER.CONTACT') }}
            </span>
            <span class="truncate text-heading-3 text-n-slate-12">
              {{ contact.name }}
            </span>
          </div>
          <Button
            type="button"
            :label="t('BOOKINGS.PICKER.CHANGE_CONTACT')"
            variant="ghost"
            color="slate"
            size="sm"
            @click="changeContact"
          />
        </div>
        <div
          v-if="conversationsRequest.isPending.value"
          class="flex justify-center p-2"
        >
          <Spinner />
        </div>
        <p v-else-if="conversationsError" class="text-body-main text-n-ruby-11">
          {{ t('BOOKINGS.PICKER.CONVERSATIONS_ERROR') }}
        </p>
        <p
          v-else-if="hasNoConversations"
          class="text-body-main text-n-slate-11"
        >
          {{ t('BOOKINGS.PICKER.NO_CONVERSATIONS') }}
        </p>
        <div
          v-else
          role="radiogroup"
          :aria-label="t('BOOKINGS.PICKER.CONVERSATIONS')"
          class="flex flex-col gap-2 max-h-64 overflow-y-auto p-0.5"
        >
          <RadioCard
            v-for="conversation in conversations"
            :id="`booking-conversation-${conversation.id}`"
            :key="conversation.id"
            name="booking-conversation"
            :label="conversationLabel(conversation)"
            :description="conversationStatus(conversation)"
            :is-active="conversation.id === conversationId"
            @select="conversationId = conversation.id"
          />
        </div>
      </template>
    </div>
  </Dialog>
</template>
