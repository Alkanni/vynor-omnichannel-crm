<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import BookingsAPI from 'dashboard/api/bookings';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import {
  BOOKING_CANCELLED_STATUS,
  BOOKING_CANCEL_REASON_MAX_LENGTH,
  BOOKING_REVIEW_CLASSES,
  BOOKING_REVIEW_CONDITIONS,
  BOOKING_REVIEW_LABELS,
  BOOKING_STATUS_CLASSES,
  BOOKING_STATUS_LABELS,
} from './constants';
import { isVersionConflict, slotTakenMessage } from './helpers';

const props = defineProps({
  booking: {
    type: Object,
    required: true,
  },
  // Whether the user opened the booking's conversation for the version it has now (D3 of #226), which the page that
  // shows the booking knows. Until then the check stays off.
  canReview: {
    type: Boolean,
    default: false,
  },
});

// updated: the booking as the API returned it. stale: the booking changed since the page loaded it, so the page loads it
// again.
const emit = defineEmits(['updated', 'stale']);

const REVIEWABLE_CONDITIONS = [
  BOOKING_REVIEW_CONDITIONS.unchecked,
  BOOKING_REVIEW_CONDITIONS.recheckRequired,
];

const { t } = useI18n();
const isSaving = ref(false);
const cancelDialogRef = ref(null);
const cancelReason = ref('');

const reviewCondition = computed(() => props.booking.review_condition);
const isCancelled = computed(
  () => props.booking.status === BOOKING_CANCELLED_STATUS
);
const canCheck = computed(
  () =>
    props.canReview &&
    !isSaving.value &&
    REVIEWABLE_CONDITIONS.includes(reviewCondition.value)
);

const save = async (request, successMessage) => {
  isSaving.value = true;
  try {
    const { data } = await request();
    emit('updated', data);
    useAlert(successMessage);
  } catch (error) {
    if (isVersionConflict(error)) {
      useAlert(t('BOOKINGS.VERSION_CONFLICT'));
      emit('stale');
    } else {
      // A confirmed booking holding the slot is named, so staff know which one to move first.
      useAlert(slotTakenMessage(error) || t('BOOKINGS.UPDATE_ERROR'));
    }
  } finally {
    isSaving.value = false;
  }
};

// Checking books the booking, which may message the customer, at the version the user saw.
const review = () =>
  save(
    () => BookingsAPI.review(props.booking.id, props.booking.version),
    t('BOOKINGS.REVIEW.SUCCESS')
  );

const openCancelDialog = () => {
  cancelReason.value = '';
  cancelDialogRef.value.open();
};

// A cancelled booking cannot change again and may message the customer, so staff confirm it with a reason first.
const confirmCancel = () => {
  const reason = cancelReason.value.trim();
  if (!reason || isSaving.value) return;

  cancelDialogRef.value.close();
  save(
    () =>
      BookingsAPI.update(props.booking.id, {
        status: BOOKING_CANCELLED_STATUS,
        cancel_reason: reason,
        version: props.booking.version,
      }),
    t('BOOKINGS.CANCEL_DIALOG.SUCCESS')
  );
};
</script>

<template>
  <div class="flex flex-wrap items-center gap-2">
    <span
      v-if="booking.status"
      class="inline-flex items-center h-6 px-2 text-xs font-medium rounded-md whitespace-nowrap"
      :class="BOOKING_STATUS_CLASSES[booking.status]"
    >
      {{ t(BOOKING_STATUS_LABELS[booking.status]) }}
    </span>
    <span
      v-if="BOOKING_REVIEW_LABELS[reviewCondition]"
      class="inline-flex items-center h-6 px-2 text-xs font-medium rounded-md whitespace-nowrap"
      :class="BOOKING_REVIEW_CLASSES[reviewCondition]"
    >
      {{ t(BOOKING_REVIEW_LABELS[reviewCondition]) }}
    </span>
    <Button
      :label="t('BOOKINGS.REVIEW.MARK_CHECKED')"
      icon="i-lucide-check"
      variant="faded"
      color="teal"
      size="xs"
      :disabled="!canCheck"
      @click="review"
    />
    <Button
      v-if="!isCancelled"
      :label="t('BOOKINGS.CANCEL_DIALOG.OPEN')"
      variant="ghost"
      color="ruby"
      size="xs"
      :disabled="isSaving"
      @click="openCancelDialog"
    />
    <Dialog
      ref="cancelDialogRef"
      type="alert"
      :title="t('BOOKINGS.CANCEL_DIALOG.TITLE')"
      :description="t('BOOKINGS.CANCEL_DIALOG.DESCRIPTION')"
      :cancel-button-label="t('BOOKINGS.CANCEL_DIALOG.KEEP')"
      :confirm-button-label="t('BOOKINGS.CANCEL_DIALOG.CONFIRM')"
      :disable-confirm-button="!cancelReason.trim()"
      @confirm="confirmCancel"
    >
      <TextArea
        id="booking-cancel-reason"
        v-model="cancelReason"
        :label="t('BOOKINGS.CANCEL_DIALOG.REASON')"
        :max-length="BOOKING_CANCEL_REASON_MAX_LENGTH"
        show-character-count
      />
    </Dialog>
  </div>
</template>
