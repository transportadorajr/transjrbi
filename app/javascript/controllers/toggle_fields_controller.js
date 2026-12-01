import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['source', 'fields'];
  static values = { match: String };

  connect() {
    this.toggle();
  }

  toggle() {
    const visible = this.sourceTarget.value === this.matchValue;

    this.fieldsTargets.forEach(fields => {
      fields.classList.toggle('d-none', !visible);
      fields.querySelectorAll('input, select, textarea').forEach(input => {
        input.disabled = !visible;
      });
    });
  }
}
