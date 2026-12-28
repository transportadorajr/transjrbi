import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['customer', 'field'];
  static values = { customerCodes: Array };

  connect() {
    this.update();
  }

  update() {
    const code = this.customerTarget.querySelector('input[type="hidden"]')?.value;
    const required = this.customerCodesValue.map(String).includes(code);

    this.fieldTarget.querySelector('abbr')?.classList.toggle('d-none', !required);
    this.fieldTarget.querySelector('input').setAttribute('aria-required', String(required));
  }
}
