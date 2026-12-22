import { defineComponent, ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import TextArea from '../TextArea.vue';

const LINE_HEIGHT = 20;
const wrappers = [];
let heightsAtEachRead;

const heightFor = value => `${value.split('\n').length * LINE_HEIGHT}px`;

const mountHost = (template, setup = () => ({})) => {
  const wrapper = mount(
    defineComponent({ components: { TextArea }, setup, template }),
    { attachTo: document.body }
  );
  wrappers.push(wrapper);
  return wrapper;
};

describe('TextArea auto-height', () => {
  beforeEach(() => {
    heightsAtEachRead = [];
    vi.spyOn(
      HTMLTextAreaElement.prototype,
      'scrollHeight',
      'get'
    ).mockImplementation(function scrollHeight() {
      heightsAtEachRead.push(
        [...document.querySelectorAll('textarea')].map(
          textarea => textarea.style.height
        )
      );
      return this.value.split('\n').length * LINE_HEIGHT;
    });
  });

  afterEach(() => {
    wrappers.forEach(wrapper => wrapper.unmount());
    wrappers.length = 0;
    vi.restoreAllMocks();
  });

  it('resets every field before reading any height when many mount together', async () => {
    const values = ['One', 'One\nTwo', 'One\nTwo\nThree'];
    const wrapper = mountHost(
      `<TextArea
        v-for="(value, index) in values"
        :key="index"
        :model-value="value"
        auto-height
      />`,
      () => ({ values })
    );
    await flushPromises();

    expect(heightsAtEachRead).toEqual(
      values.map(() => values.map(() => 'auto'))
    );
    expect(
      wrapper.findAll('textarea').map(textarea => textarea.element.style.height)
    ).toEqual(values.map(heightFor));
  });

  it('follows the content while typing', async () => {
    const wrapper = mountHost(
      '<TextArea v-model="text" auto-height />',
      () => ({
        text: ref(''),
      })
    );
    const textarea = wrapper.get('textarea');

    await textarea.setValue('One\nTwo\nThree');
    await flushPromises();

    expect(textarea.element.style.height).toBe('60px');
  });

  it('follows a model value changed by the parent', async () => {
    const text = ref('One');
    const wrapper = mountHost(
      '<TextArea v-model="text" auto-height />',
      () => ({
        text,
      })
    );
    await flushPromises();
    expect(wrapper.get('textarea').element.style.height).toBe('20px');

    text.value = 'One\nTwo';
    await flushPromises();

    expect(wrapper.get('textarea').element.style.height).toBe('40px');
  });

  it('follows the signature when it is toggled', async () => {
    const text = ref('Hello');
    const withSignature = ref(false);
    const wrapper = mountHost(
      `<TextArea
        v-model="text"
        auto-height
        allow-signature
        signature="Best regards"
        :send-with-signature="withSignature"
      />`,
      () => ({ text, withSignature })
    );
    const textarea = wrapper.get('textarea').element;
    await flushPromises();

    withSignature.value = true;
    await flushPromises();
    expect(textarea.value).toContain('Best regards');
    expect(textarea.style.height).toBe(heightFor(textarea.value));

    withSignature.value = false;
    await flushPromises();
    expect(textarea.value).not.toContain('Best regards');
    expect(textarea.style.height).toBe(heightFor(textarea.value));
  });

  it('keeps the min and max height', () => {
    const wrapper = mountHost(
      '<TextArea model-value="One" auto-height min-height="3rem" max-height="10rem" />'
    );
    const { style } = wrapper.get('textarea').element;

    expect(style.minHeight).toBe('3rem');
    expect(style.maxHeight).toBe('10rem');
  });

  it('leaves the height alone without auto-height', async () => {
    const wrapper = mountHost('<TextArea v-model="text" />', () => ({
      text: ref('One'),
    }));
    await wrapper.get('textarea').setValue('One\nTwo');
    await flushPromises();

    expect(heightsAtEachRead).toEqual([]);
    expect(wrapper.get('textarea').element.style.height).toBe('');
  });
});
