import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['template', 'list', 'row'];

  add() {
    const index = `${Date.now()}${this.listTarget.children.length}`;
    this.listTarget.insertAdjacentHTML('beforeend', this.templateTarget.innerHTML.replace(/NEW_RECORD/g, index));
    this.listTarget.lastElementChild?.querySelector('input:not([type="hidden"])')?.focus();
  }

  remove(event) {
    event.target.closest('[data-nested-rows-target="row"]')?.remove();
  }
}
