import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['frame', 'pending', 'watched', 'expired'];

  static values = {
    interval: { type: Number, default: 5000 },
    limit: { type: Number, default: 24 },
    watchInterval: { type: Number, default: 60000 },
  };

  connect() {
    this.attempts = 0;
  }

  disconnect() {
    clearTimeout(this.timeout);
  }

  schedule() {
    clearTimeout(this.timeout);
    if (this.hasWatchedTarget) return this.watch();
    if (!this.hasPendingTarget) return;

    if (this.attempts >= this.limitValue) {
      this.toggleExpired(true);
      return;
    }

    this.attempts += 1;
    this.timeout = setTimeout(() => this.frameTarget.reload(), this.intervalValue);
  }

  watch() {
    this.attempts = 0;
    this.timeout = setTimeout(() => {
      if (document.hidden) return this.watch();

      this.frameTarget.reload();
    }, this.watchIntervalValue);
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
