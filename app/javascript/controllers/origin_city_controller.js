import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['customer', 'field'];
  static values = { suggestions: Object };

  connect() {
    const suggestion = this.suggestion();

    this.filled = suggestion !== '' && suggestion === this.fieldTarget.value ? suggestion : null;
  }

  update(event) {
    if (event.target === this.fieldTarget) {
      this.filled = null;
    } else if (this.customerTarget.contains(event.target)) {
      this.fill();
    }
  }

  fill() {
    const current = this.fieldTarget.value;
    const suggestion = this.suggestion();
    if ((current !== '' && current !== this.filled) || current === suggestion) return;

    this.fieldTarget.value = suggestion;
    this.fieldTarget.dispatchEvent(new Event('change', { bubbles: true }));
    this.filled = suggestion;
  }

  suggestion() {
    const code = this.customerTarget.querySelector('input[type="hidden"]')?.value;

    return String(this.suggestionsValue[code] ?? '');
  }
}
