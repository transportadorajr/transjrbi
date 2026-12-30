import { Controller } from '@hotwired/stimulus';

const PHONE_FIELD = 'unloading_contact_phone';

export default class extends Controller {
  static targets = ['fields'];
  static values = { stored: Object, required: Boolean };

  connect() {
    this.update();
  }

  update() {
    if (!this.hasFieldsTarget) return;

    const visible = this.requiredValue || this.overwritten();

    this.fieldsTarget.classList.toggle('d-none', !visible);
    this.fieldsTarget.querySelectorAll('select, textarea').forEach(input => {
      input.disabled = !visible;
    });
  }

  overwritten() {
    return Object.entries(this.storedValue).some(([name, stored]) => {
      return this.normalize(name, [stored].flat()) !== this.normalize(name, this.currentValues(name));
    });
  }

  currentValues(name) {
    const inputs = [...this.element.querySelectorAll(`[name$="[${name}]"], [name$="[${name}][]"]`)];
    const checkbox = inputs.find(input => input.type === 'checkbox');

    return checkbox ? [checkbox.checked] : inputs.map(input => input.value);
  }

  normalize(name, values) {
    const texts = values.map(value => String(value).trim().replace(/\s+/g, ' ')).filter(Boolean);
    const comparable = name === PHONE_FIELD ? texts.map(text => text.replace(/\D/g, '')) : texts;

    return JSON.stringify(comparable.sort());
  }
}
