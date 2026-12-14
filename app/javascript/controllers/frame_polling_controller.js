import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['frame', 'pending', 'expired'];

  static values = {
    interval: { type: Number, default: 5000 },
    limit: { type: Number, default: 24 },
  };

  connect() {
    this.attempts = 0;
  }

  disconnect() {
    clearTimeout(this.timeout);
  }

  schedule() {
    clearTimeout(this.timeout);
    if (!this.hasPendingTarget) return;

    if (this.attempts >= this.limitValue) {
      this.toggleExpired(true);
      return;
    }

    this.attempts += 1;
    this.timeout = setTimeout(() => this.frameTarget.reload(), this.intervalValue);
  }

  restart() {
    this.attempts = 0;
    this.toggleExpired(false);
    this.frameTarget.reload();
  }

  toggleExpired(expired) {
    this.frameTarget.classList.toggle('d-none', expired);
    this.expiredTarget.classList.toggle('d-none', !expired);
  }
}
