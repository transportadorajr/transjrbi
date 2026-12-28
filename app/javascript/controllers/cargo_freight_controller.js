import { Controller } from '@hotwired/stimulus';

const PER_TON = 'per_ton';
const FULL = 'full';

export default class extends Controller {
  static targets = ['type', 'weight', 'rate', 'total', 'rateFields', 'totalFields'];

  connect() {
    this.update();
  }

  update() {
    if (!this.hasTypeTarget) return;

    const type = this.typeTarget.value;

    this.rateFieldsTarget.classList.toggle('d-none', type !== PER_TON);
    this.totalFieldsTarget.classList.toggle('d-none', type !== PER_TON && type !== FULL);
    this.totalTarget.readOnly = type === PER_TON;

    if (type === PER_TON) this.calculate();
  }

  calculate() {
    const weight = this.parse(this.weightTarget.value);
    const rate = this.parse(this.rateTarget.value);
    const cents = Math.round((Math.round(weight * 1000) * Math.round(rate * 100)) / 1000);

    this.totalTarget.value = cents > 0 ? this.format(cents) : '';
  }

  parse(value) {
    return Number(value.trim().replaceAll('.', '').replace(',', '.')) || 0;
  }

  format(cents) {
    return (cents / 100).toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  }
}
