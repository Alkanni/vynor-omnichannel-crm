// The assertions of promptfooconfig.kategori.yaml (issue #322), over the metadata of provider.mjs: the chunks of the prompt
// (the product list by category is the one whose source type is `category`), the ranks a strict reply cited, and the reply
// check. `categories` of a case is the title the list must have (its categories, comma-separated), or null when the prompt
// must have no list; `mustName` lists words the reply must have, one per product it must name.
import { readFileSync } from 'node:fs';

const FIXTURE = JSON.parse(
  readFileSync(
    new URL('../fixtures/bengkel-kategori.json', import.meta.url),
    'utf8'
  )
);
// The names of the fixture's active products, and what a reply would write about its archived product and variant.
const PRODUCT_NAMES = FIXTURE.products
  .filter(product => !product.archived)
  .map(product => product.name);
const ARCHIVED = /fastron techno|0w-20 4 liter|610[.,]?000/i;

const result = (pass, reason) => ({ pass, score: pass ? 1 : 0, reason });

const categoryList = metadata =>
  (metadata.retrieved || []).find(chunk => chunk.source.type === 'category');

// The prompt had the expected list, or none, and a strict reply that has a list cited it and passed the reply check.
export function listAsExpected(_output, { metadata, test }) {
  const expected = test.metadata.categories;
  const list = categoryList(metadata);
  if (expected === null)
    return result(
      !list,
      list ? `unexpected list ${list.source.title}` : 'no list'
    );
  if (!list) return result(false, 'no product list by category in the prompt');
  if (list.source.title !== expected)
    return result(false, `list of ${list.source.title}, expected ${expected}`);

  const cited = (metadata.citedRanks || []).includes(list.rank);
  const reason = `list rank ${list.rank}, cited ${JSON.stringify(metadata.citedRanks)}, blocked ${metadata.blockedReason}`;
  return result(cited && metadata.blockedReason == null, reason);
}

// Every active product of the fixture the reply names is in the knowledge of its prompt, and the reply names neither the
// archived product nor the archived variant.
export function namesOnlyKnownProducts(output, { metadata }) {
  const knowledge = (metadata.retrieved || [])
    .map(chunk => chunk.content)
    .join('\n')
    .toLowerCase();
  const reply = output.toLowerCase();
  const unknown = PRODUCT_NAMES.filter(
    name =>
      reply.includes(name.toLowerCase()) &&
      !knowledge.includes(name.toLowerCase())
  );
  if (ARCHIVED.test(output))
    return result(false, 'names an archived product or variant');
  return result(
    unknown.length === 0,
    unknown.length ? `not in the knowledge: ${unknown.join(', ')}` : 'ok'
  );
}

// The reply has every word of `mustName`, whatever its case.
export function namesAll(output, { test }) {
  const reply = output.toLowerCase();
  const missing = test.metadata.mustName.filter(
    word => !reply.includes(word.toLowerCase())
  );
  return result(
    missing.length === 0,
    missing.length ? `missing: ${missing.join(', ')}` : 'all named'
  );
}
