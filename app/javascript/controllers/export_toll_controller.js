import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['recipient', 'fields'];
  static values = { recipients: Array };

  connect() {
    this.toggle();
  }

  toggle() {
    const visible = this.recipientsValue.includes(this.recipientTarget.value);

    this.fieldsTarget.classList.toggle('d-none', !visible);
    this.fieldsTarget.querySelectorAll('input').forEach(input => {
      input.disabled = !visible;
    });
  }
}
