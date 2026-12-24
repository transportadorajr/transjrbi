import { Controller } from '@hotwired/stimulus';

const BOTTOM_TOLERANCE = 40;

export default class extends Controller {
  static targets = ['panel', 'filters', 'list', 'item', 'thread', 'current', 'messages'];

  static values = { interval: { type: Number, default: 30000 } };

  connect() {
    this.timer = setInterval(() => this.refresh(), this.intervalValue);
  }

  disconnect() {
    clearInterval(this.timer);
  }

  open() {
    this.panelTarget.classList.add('is-open');
  }

  back() {
    this.panelTarget.classList.remove('is-open');
  }

  close() {
    this.element.remove();
  }

  clear() {
    this.filtersTarget.reset();
    this.filtersTarget.requestSubmit();
  }

  refresh() {
    if (document.hidden) return;

    this.listTarget.reload();
    if (this.hasMessagesTarget && this.atBottom()) this.threadTarget.reload();
  }

  loaded(event) {
    if (event.target === this.threadTarget) {
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight;
      this.highlight();
      return;
    }

    if (this.distanceToEnd !== undefined) {
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight - this.distanceToEnd;
      this.distanceToEnd = undefined;
    }
  }

  remember() {
    this.distanceToEnd = this.messagesTarget.scrollHeight - this.messagesTarget.scrollTop;
  }

  highlight() {
    const current = this.hasCurrentTarget ? this.currentTarget.dataset.conversation : null;

    this.itemTargets.forEach(item => {
      const active = item.dataset.conversation === current;
      item.classList.toggle('active', active);
      item.toggleAttribute('aria-current', active);
    });
  }

  atBottom() {
    const { scrollHeight, scrollTop, clientHeight } = this.messagesTarget;

    return scrollHeight - scrollTop - clientHeight < BOTTOM_TOLERANCE;
  }
}
