import { nextTick } from 'vue';

// Auto-height textareas queued in the same tick are measured together: every
// height is reset first, then every scrollHeight is read, then every height is
// set. Resetting and reading one field at a time forces a layout per field,
// which stalls pages that mount many of them at once.
const pending = new Set();

const flush = () => {
  const textareas = [...pending];
  pending.clear();

  textareas.forEach(textarea => {
    textarea.style.height = 'auto';
  });
  const heights = textareas.map(textarea => textarea.scrollHeight);
  textareas.forEach((textarea, index) => {
    textarea.style.height = `${heights[index]}px`;
  });
};

export const queueHeightUpdate = textarea => {
  if (!pending.size) nextTick(flush);
  pending.add(textarea);
};
