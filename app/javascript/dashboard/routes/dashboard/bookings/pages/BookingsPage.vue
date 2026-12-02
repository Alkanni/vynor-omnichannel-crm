<script setup>
import { computed, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import { useAccount } from 'dashboard/composables/useAccount';
import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import BookingsAPI from 'dashboard/api/bookings';
import Input from 'dashboard/components-next/input/Input.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import PaginationFooter from 'dashboard/components-next/pagination/PaginationFooter.vue';
import {
  BaseTable,
  BaseTableRow,
  BaseTableCell,
} from 'dashboard/components-next/table';
import Button from 'dashboard/components-next/button/Button.vue';
import BookingDetailDialog from 'dashboard/components-next/Bookings/BookingDetailDialog.vue';
import BookingFormDialog from 'dashboard/components-next/Bookings/BookingFormDialog.vue';
import BookingStatusActions from 'dashboard/components-next/Bookings/BookingStatusActions.vue';
import {
  BOOKING_CANCELLED_STATUS,
  BOOKING_STATUSES,
  BOOKING_STATUS_LABELS,
} from 'dashboard/components-next/Bookings/constants';
import {
  bookingConversationRoute,
  formatBookingTime,
  localDate,
  startOfLocalDay,
} from 'dashboard/components-next/Bookings/helpers';

const BOOKINGS_PER_PAGE = 25;
// The tabs and the filters each sends: All none, the review tabs a review (see Booking::REVIEW_FILTERS), and the status
// tabs a status. Needs check also lists the bookings not checked yet.
const TABS = [
  { key: 'all', label: 'BOOKINGS.FILTERS.ALL', params: {} },
  {
    key: 'unchecked',
    label: 'BOOKINGS.FILTERS.NOT_CHECKED',
    params: { review: 'unchecked' },
  },
  {
    key: 'needs_check',
    label: 'BOOKINGS.FILTERS.NEEDS_CHECK',
    params: { review: 'needs_check' },
  },
  ...BOOKING_STATUSES.map(status => ({
    key: status,
    label: BOOKING_STATUS_LABELS[status],
    params: { status },
  })),
];

const { t, locale } = useI18n();
const route = useRoute();
const { isCloudFeatureEnabled } = useAccount();

// The router does not check a route's feature flag, and the API refuses bookings without it.
const isBookingsEnabled = computed(() =>
  isCloudFeatureEnabled(FEATURE_FLAGS.BOOKINGS)
);

const filters = reactive({
  tab: TABS[0].key,
  from: localDate(new Date()),
  to: '',
  page: 1,
});
const bookings = ref([]);
const totalCount = ref(0);
const isLoading = ref(true);
const hasError = ref(false);

const tabs = computed(() =>
  TABS.map(tab => ({ value: tab.key, label: t(tab.label) }))
);
const activeTab = computed(() =>
  TABS.findIndex(tab => tab.key === filters.tab)
);
const headers = computed(() => [
  t('BOOKINGS.TABLE.SCHEDULE'),
  t('BOOKINGS.TABLE.CUSTOMER'),
  t('BOOKINGS.TABLE.SERVICE'),
  t('BOOKINGS.TABLE.STATUS'),
  t('BOOKINGS.TABLE.CONVERSATION'),
]);

const fetchBookings = async () => {
  isLoading.value = true;
  hasError.value = false;
  try {
    const { data } = await BookingsAPI.list({
      ...TABS.find(tab => tab.key === filters.tab).params,
      from: filters.from ? startOfLocalDay(filters.from) : undefined,
      // The whole To day is included, so the range ends where the next day starts.
      to: filters.to ? startOfLocalDay(filters.to, 1) : undefined,
      page: filters.page,
    });
    bookings.value = data.payload;
    totalCount.value = data.meta.count;
  } catch {
    hasError.value = true;
  } finally {
    isLoading.value = false;
  }
};

const formRef = ref(null);
const detailRef = ref(null);

const replaceBooking = updated => {
  bookings.value = bookings.value.map(booking =>
    booking.id === updated.id ? updated : booking
  );
};

// The version of each booking whose conversation the user opened from this page, in a new tab so the page stays as it
// is. Staff check a booking only after reading its conversation for the version it has now (D3 of #226); the server
// only checks the version.
const openedVersions = reactive({});
const markConversationOpened = booking => {
  openedVersions[booking.id] = booking.version;
};
const canReview = booking => openedVersions[booking.id] === booking.version;

// A booking the user edited keeps what they read before, since they made the change themselves.
const saveBooking = saved => {
  const current = bookings.value.find(booking => booking.id === saved.id);
  if (current && canReview(current)) openedVersions[saved.id] = saved.version;
  replaceBooking(saved);
};

// A filter change starts again from the first page, whose change fetches.
watch(
  () => [filters.tab, filters.from, filters.to],
  () => {
    if (filters.page === 1) fetchBookings();
    else filters.page = 1;
  }
);
watch(() => filters.page, fetchBookings);
// The account's features load after a reload, so the first fetch waits for them.
watch(
  isBookingsEnabled,
  enabled => {
    if (enabled) fetchBookings();
  },
  { immediate: true }
);
</script>

<template>
  <section class="flex flex-col w-full h-full overflow-y-auto bg-n-surface-1">
    <div class="flex flex-col w-full gap-6 px-6 py-10 mx-auto max-w-[71rem]">
      <header class="flex flex-col gap-2">
        <h1 class="text-heading-1 text-n-slate-12">
          {{ t('BOOKINGS.HEADER') }}
        </h1>
        <p class="text-body-para text-n-slate-11">
          {{ t('BOOKINGS.DESCRIPTION') }}
        </p>
      </header>
      <p v-if="!isBookingsEnabled" class="text-body-main text-n-slate-11">
        {{ t('BOOKINGS.DISABLED') }}
      </p>
      <template v-else>
        <div
          class="flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between"
        >
          <div class="min-w-0 p-1 -m-1 overflow-x-auto no-scrollbar">
            <TabBar
              :tabs="tabs"
              :initial-active-tab="activeTab"
              @tab-changed="tab => (filters.tab = tab.value)"
            />
          </div>
          <div class="flex flex-wrap gap-3">
            <Input
              id="bookings-from"
              v-model="filters.from"
              type="date"
              :label="t('BOOKINGS.FILTERS.FROM')"
            />
            <Input
              id="bookings-to"
              v-model="filters.to"
              type="date"
              :label="t('BOOKINGS.FILTERS.TO')"
            />
          </div>
        </div>

        <div class="w-full border rounded-xl border-n-weak bg-n-solid-1">
          <div
            v-if="isLoading"
            class="flex items-center justify-center py-20 text-n-slate-11"
          >
            <Spinner />
          </div>
          <p
            v-else-if="hasError"
            class="py-20 text-center text-body-main text-n-ruby-11"
          >
            {{ t('BOOKINGS.LOAD_ERROR') }}
          </p>
          <div
            v-else
            class="overflow-x-auto [&_th:first-child]:ps-5 [&_td:first-child]:ps-5 [&_th:last-child]:pe-5 [&_td:last-child]:pe-5"
          >
            <BaseTable
              :headers="headers"
              :items="bookings"
              :no-data-message="t('BOOKINGS.EMPTY')"
            >
              <template #row="{ items }">
                <BaseTableRow
                  v-for="booking in items"
                  :key="booking.id"
                  :item="booking"
                >
                  <template #default>
                    <BaseTableCell>
                      <span
                        class="tabular-nums whitespace-nowrap text-body-main text-n-slate-12"
                      >
                        {{ formatBookingTime(booking.scheduled_at, locale) }}
                      </span>
                    </BaseTableCell>
                    <BaseTableCell>
                      <div class="flex flex-col gap-0.5 py-1">
                        <span class="text-heading-3 text-n-slate-12">
                          {{ booking.customer_name }}
                        </span>
                        <span class="text-label-small text-n-slate-11">
                          {{ booking.contact.name }}
                        </span>
                        <span
                          class="tabular-nums text-label-small text-n-slate-11"
                        >
                          {{ booking.contact.phone_number || '-' }}
                        </span>
                      </div>
                    </BaseTableCell>
                    <BaseTableCell>
                      <div class="flex flex-col gap-0.5 py-1">
                        <span class="text-body-main text-n-slate-12">
                          {{ booking.service }}
                        </span>
                        <span
                          v-for="(value, field) in booking.details"
                          :key="field"
                          class="text-label-small text-n-slate-11"
                        >
                          {{
                            t('BOOKINGS.FIELD_VALUE', {
                              field,
                              value: value || '-',
                            })
                          }}
                        </span>
                        <span
                          v-if="booking.notes"
                          class="text-label-small text-n-slate-11"
                        >
                          {{ booking.notes }}
                        </span>
                        <span
                          v-if="booking.rescheduled_from_id"
                          class="text-label-small text-n-slate-11"
                        >
                          {{
                            t('BOOKINGS.RESCHEDULED_FROM', {
                              id: booking.rescheduled_from_id,
                            })
                          }}
                        </span>
                      </div>
                    </BaseTableCell>
                    <BaseTableCell>
                      <div class="flex flex-wrap items-center gap-2">
                        <BookingStatusActions
                          :booking="booking"
                          :can-review="canReview(booking)"
                          @updated="replaceBooking"
                          @stale="fetchBookings"
                        />
                        <Button
                          v-tooltip="t('BOOKINGS.DETAIL.VIEW')"
                          :aria-label="t('BOOKINGS.DETAIL.VIEW')"
                          icon="i-lucide-eye"
                          variant="ghost"
                          color="slate"
                          size="xs"
                          @click="detailRef.open(booking)"
                        />
                        <Button
                          v-if="booking.status !== BOOKING_CANCELLED_STATUS"
                          v-tooltip="t('BOOKINGS.FORM.EDIT')"
                          :aria-label="t('BOOKINGS.FORM.EDIT')"
                          icon="i-lucide-pencil"
                          variant="ghost"
                          color="slate"
                          size="xs"
                          @click="formRef.open({ current: booking })"
                        />
                      </div>
                    </BaseTableCell>
                    <BaseTableCell>
                      <RouterLink
                        :to="
                          bookingConversationRoute(
                            route.params.accountId,
                            booking
                          )
                        "
                        target="_blank"
                        rel="noopener noreferrer"
                        class="whitespace-nowrap text-body-main text-n-blue-11 hover:underline underline-offset-2"
                        @click="markConversationOpened(booking)"
                      >
                        {{
                          t('BOOKINGS.TABLE.OPEN_CONVERSATION', {
                            id: booking.conversation.display_id,
                          })
                        }}
                      </RouterLink>
                    </BaseTableCell>
                  </template>
                </BaseTableRow>
              </template>
            </BaseTable>
          </div>
        </div>

        <PaginationFooter
          v-if="totalCount > BOOKINGS_PER_PAGE"
          v-model:current-page="filters.page"
          :total-items="totalCount"
          :items-per-page="BOOKINGS_PER_PAGE"
        />
        <BookingFormDialog
          ref="formRef"
          @saved="saveBooking"
          @stale="fetchBookings"
        />
        <BookingDetailDialog
          ref="detailRef"
          @conversation-opened="markConversationOpened"
        />
      </template>
    </div>
  </section>
</template>
