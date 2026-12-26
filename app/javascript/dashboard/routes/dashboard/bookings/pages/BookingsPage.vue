<script setup>
import { computed, nextTick, reactive, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import { useDebounceFn } from '@vueuse/core';
import { useAccount } from 'dashboard/composables/useAccount';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import {
  positiveIntegerFromQuery,
  textFromQuery,
  useFiltersQuery,
} from 'dashboard/composables/useFiltersQuery';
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
import BookingConversationPicker from 'dashboard/components-next/Bookings/BookingConversationPicker.vue';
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
const SEARCH_DEBOUNCE_MS = 400;
// The order each status tab lists its bookings in until a column is sorted (see Booking::SORTS): Booked the bookings
// still to check first, Cancel the latest cancelled first, and the others the next booking first.
const STATUS_TAB_SORTS = {
  confirmed: 'needs_check',
  rescheduled: 'upcoming',
  cancelled: '-updated_at',
};
// The tabs, the filters each sends, and its order: All none, the review tabs a review (see Booking::REVIEW_FILTERS), and
// the status tabs a status. Needs check also lists the bookings not checked yet.
const TABS = [
  { key: 'all', label: 'BOOKINGS.FILTERS.ALL', params: {}, sort: 'upcoming' },
  {
    key: 'unchecked',
    label: 'BOOKINGS.FILTERS.NOT_CHECKED',
    params: { review: 'unchecked' },
    sort: 'upcoming',
  },
  {
    key: 'needs_check',
    label: 'BOOKINGS.FILTERS.NEEDS_CHECK',
    params: { review: 'needs_check' },
    sort: 'upcoming',
  },
  ...BOOKING_STATUSES.map(status => ({
    key: status,
    label: BOOKING_STATUS_LABELS[status],
    params: { status },
    sort: STATUS_TAB_SORTS[status],
  })),
];
// The table's columns and, for a sortable one, the orders its header goes through on each click before the tab's own.
const COLUMNS = [
  {
    label: 'BOOKINGS.TABLE.SCHEDULE',
    sorts: ['scheduled_at', '-scheduled_at'],
  },
  { label: 'BOOKINGS.TABLE.CREATED', sorts: ['-created_at', 'created_at'] },
  {
    label: 'BOOKINGS.TABLE.CUSTOMER',
    sorts: ['customer_name', '-customer_name'],
  },
  { label: 'BOOKINGS.TABLE.SERVICE' },
  { label: 'BOOKINGS.TABLE.STATUS', sorts: ['status', '-status'] },
  { label: 'BOOKINGS.TABLE.CONVERSATION' },
];
// The orders a URL may name: those of the sortable columns.
const COLUMN_SORTS = COLUMNS.flatMap(column => column.sorts || []);
const DAY_PATTERN = /^\d{4}-\d{2}-\d{2}$/;
const isDay = value =>
  DAY_PATTERN.test(value) && !Number.isNaN(Date.parse(value));

const addDays = (date, days) =>
  new Date(date.getFullYear(), date.getMonth(), date.getDate() + days);
// The quick ranges, each the first and last day it sets From and To to: today, tomorrow, and this week from Monday.
const QUICK_RANGES = [
  {
    key: 'today',
    label: 'BOOKINGS.FILTERS.TODAY',
    days: today => [today, today],
  },
  {
    key: 'tomorrow',
    label: 'BOOKINGS.FILTERS.TOMORROW',
    days: today => [addDays(today, 1), addDays(today, 1)],
  },
  {
    key: 'this_week',
    label: 'BOOKINGS.FILTERS.THIS_WEEK',
    days: today => {
      const monday = addDays(today, -((today.getDay() + 6) % 7));
      return [monday, addDays(monday, 6)];
    },
  },
];

const { t, locale } = useI18n();
const route = useRoute();
const { isCloudFeatureEnabled } = useAccount();

// The router does not check a route's feature flag, and the API refuses bookings without it.
const isBookingsEnabled = computed(() =>
  isCloudFeatureEnabled(FEATURE_FLAGS.BOOKINGS)
);

// sort is the order of a sorted column, none for the tab's own; query the text searched, set a moment after typing stops.
// They start from the URL, each the default where it names none the page has.
const filters = reactive({
  tab: TABS.some(({ key }) => key === route.query.tab)
    ? route.query.tab
    : TABS[0].key,
  // An empty From lists the bookings of every day, as clearing the field does.
  from:
    route.query.from === '' || isDay(route.query.from)
      ? route.query.from
      : localDate(new Date()),
  to: isDay(route.query.to) ? route.query.to : '',
  query: textFromQuery(route.query.q),
  sort: COLUMN_SORTS.includes(route.query.sort) ? route.query.sort : null,
  page: positiveIntegerFromQuery(route.query.page) ?? 1,
});
useFiltersQuery(() => {
  const query = {};
  if (filters.tab !== TABS[0].key) query.tab = filters.tab;
  if (filters.from !== localDate(new Date())) query.from = filters.from;
  if (filters.to) query.to = filters.to;
  if (filters.query) query.q = filters.query;
  if (filters.sort) query.sort = filters.sort;
  if (filters.page > 1) query.page = String(filters.page);
  return query;
});
const searchText = ref(filters.query);
const commitSearch = useDebounceFn(() => {
  filters.query = searchText.value.trim();
}, SEARCH_DEBOUNCE_MS);
watch(searchText, () => commitSearch());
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
const headers = computed(() => COLUMNS.map(column => t(column.label)));

// A tab lists in its own order, so choosing one leaves the sorted column.
const selectTab = key => {
  filters.tab = key;
  filters.sort = null;
};

// The next order of a column's header: its first, then each after, then back to the tab's own.
const toggleSort = sorts => {
  const index = sorts.indexOf(filters.sort);
  filters.sort = index === -1 ? sorts[0] : (sorts[index + 1] ?? null);
};

const sortIcon = sorts => {
  if (!sorts.includes(filters.sort))
    return 'i-lucide-arrow-up-down text-n-slate-10';
  return filters.sort.startsWith('-')
    ? 'i-lucide-arrow-down'
    : 'i-lucide-arrow-up';
};

const quickRangeDates = range => range.days(new Date()).map(localDate);
const isQuickRangeActive = range => {
  const [from, to] = quickRangeDates(range);
  return filters.from === from && filters.to === to;
};
const applyQuickRange = range => {
  [filters.from, filters.to] = quickRangeDates(range);
};

// A new fetch cancels the one still running, whose list is no longer the one the filters ask for.
const listRequest = useAbortableRequest();
const fetchBookings = async () => {
  isLoading.value = true;
  hasError.value = false;
  const tab = TABS.find(({ key }) => key === filters.tab);
  try {
    const response = await listRequest.run(signal =>
      BookingsAPI.list(
        {
          ...tab.params,
          from: filters.from ? startOfLocalDay(filters.from) : undefined,
          // The whole To day is included, so the range ends where the next day starts.
          to: filters.to ? startOfLocalDay(filters.to, 1) : undefined,
          q: filters.query || undefined,
          sort: filters.sort || tab.sort,
          page: filters.page,
        },
        { signal }
      )
    );
    if (!response) return;
    bookings.value = response.data.payload;
    totalCount.value = response.data.meta.count;
  } catch {
    hasError.value = true;
  } finally {
    if (!listRequest.isPending.value) isLoading.value = false;
  }
};

const formRef = ref(null);
const detailRef = ref(null);
const pickerRef = ref(null);
// The conversation a booking added from this page is recorded in, chosen in the picker (#209).
const newBookingConversationId = ref(null);

// The form loads the fields of its conversation's agent when it opens, so it opens once it has the chosen one.
const addBooking = async ({ conversationId, customerName }) => {
  newBookingConversationId.value = conversationId;
  await nextTick();
  formRef.value.open({ customerName });
};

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

// A booking the user edited keeps what they read before, since they made the change themselves. A new one may not
// match the tab and filters, so the list loads again.
const saveBooking = saved => {
  const current = bookings.value.find(booking => booking.id === saved.id);
  if (!current) {
    fetchBookings();
    return;
  }
  if (canReview(current)) openedVersions[saved.id] = saved.version;
  replaceBooking(saved);
};

// A filter change starts again from the first page, whose change fetches.
watch(
  () => [filters.tab, filters.from, filters.to, filters.query, filters.sort],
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
        <div class="flex flex-wrap items-center justify-between gap-3">
          <h1 class="text-heading-1 text-n-slate-12">
            {{ t('BOOKINGS.HEADER') }}
          </h1>
          <Button
            v-if="isBookingsEnabled"
            :label="t('BOOKINGS.FORM.ADD')"
            icon="i-lucide-plus"
            size="sm"
            @click="pickerRef.open()"
          />
        </div>
        <p class="text-body-para text-n-slate-11">
          {{ t('BOOKINGS.DESCRIPTION') }}
        </p>
      </header>
      <p v-if="!isBookingsEnabled" class="text-body-main text-n-slate-11">
        {{ t('BOOKINGS.DISABLED') }}
      </p>
      <template v-else>
        <div class="min-w-0 p-1 -m-1 overflow-x-auto no-scrollbar">
          <TabBar
            :tabs="tabs"
            :initial-active-tab="activeTab"
            @tab-changed="tab => selectTab(tab.value)"
          />
        </div>
        <div class="flex flex-wrap items-end gap-3">
          <div class="w-full min-w-56 sm:w-auto sm:flex-1 lg:max-w-md">
            <Input
              id="bookings-search"
              v-model="searchText"
              type="search"
              :placeholder="t('BOOKINGS.FILTERS.SEARCH')"
              class="w-full"
            />
          </div>
          <div class="flex flex-wrap items-end gap-3">
            <div class="flex items-center gap-2">
              <Button
                v-for="range in QUICK_RANGES"
                :key="range.key"
                :label="t(range.label)"
                :variant="isQuickRangeActive(range) ? 'faded' : 'outline'"
                :color="isQuickRangeActive(range) ? 'blue' : 'slate'"
                size="sm"
                @click="applyQuickRange(range)"
              />
            </div>
            <div class="flex items-end gap-3">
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
              <template
                v-for="(column, index) in COLUMNS"
                :key="column.label"
                #[`header-${index}`]="{ header }"
              >
                <button
                  v-if="column.sorts"
                  type="button"
                  class="inline-flex items-center gap-1 capitalize hover:text-n-slate-11"
                  @click="toggleSort(column.sorts)"
                >
                  {{ header }}
                  <span
                    class="size-3.5 shrink-0"
                    :class="sortIcon(column.sorts)"
                  />
                </button>
                <template v-else>{{ header }}</template>
              </template>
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
                      <span
                        class="tabular-nums whitespace-nowrap text-body-main text-n-slate-11"
                      >
                        {{ formatBookingTime(booking.created_at, locale) }}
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
        <BookingConversationPicker ref="pickerRef" @selected="addBooking" />
        <BookingFormDialog
          ref="formRef"
          :conversation-id="newBookingConversationId"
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
