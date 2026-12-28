import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['date', 'fields'];

  connect() {
    this.update();
  }

  update() {
    if (!this.hasFieldsTarget) return;

    const changed = this.dateTargets.some(input => input.dataset.original && input.value !== input.dataset.original);

    this.fieldsTarget.classList.toggle('d-none', !changed);
    this.fieldsTarget.querySelectorAll('select, textarea').forEach(input => {
      input.disabled = !changed;
    });
  }
}
