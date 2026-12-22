import { watch } from 'vue';
import { useRoute, useRouter } from 'vue-router';

// A query value is a string, or null or an array when the URL repeats or misspells a key; only a string is read.
export const textFromQuery = value =>
  typeof value === 'string' ? value.trim() : '';

// A whole number above 0, such as a page or an id, or null for anything else.
export const positiveIntegerFromQuery = value => {
  const number = Number(textFromQuery(value));
  return Number.isInteger(number) && number > 0 ? number : null;
};

const isSameQuery = (query, other) => {
  const keys = Object.keys(query);
  return (
    keys.length === Object.keys(other).length &&
    keys.every(key => query[key] === other[key])
  );
};

/**
 * Keeps the URL query of a list page on the filters it shows, so leaving and coming back, back/forward, a refresh, or a
 * shared link open the same list. The page reads its first filters from the query itself and ignores the values it
 * does not accept.
 *
 * `toQuery` gives the query of the current filters with their defaults left out. The URL is replaced with it at once,
 * which drops what the page ignored, and on each change of the filters. A change of the page's URL from elsewhere,
 * such as opening the page again from the menu, is replaced the same way, so the URL always describes the list shown.
 *
 * @param {() => Record<string, string>} toQuery
 */
export function useFiltersQuery(toQuery) {
  const route = useRoute();
  const router = useRouter();
  // The page's route; once the user leaves it, the URL belongs to the next page.
  const routeName = route.name;

  const replaceQuery = () => {
    const query = toQuery();
    if (route.name !== routeName || isSameQuery(query, route.query)) return;
    router.replace({ query });
  };

  watch(toQuery, replaceQuery);
  watch(() => route.query, replaceQuery, { immediate: true });
}
