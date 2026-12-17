import { Controller } from '@hotwired/stimulus';
import { Modal } from 'bootstrap';

const SWIPE_DISTANCE = 50;

export default class extends Controller {
  static targets = ['image', 'picture', 'name', 'counter', 'link', 'previous', 'next'];
  static values = { counter: String };

  connect() {
    this.index = 0;
    this.handleKeydown = this.handleKeydown.bind(this);
    document.addEventListener('keydown', this.handleKeydown);
  }

  disconnect() {
    document.removeEventListener('keydown', this.handleKeydown);
  }

  open(event) {
    event.preventDefault();
    this.index = this.imageTargets.indexOf(event.currentTarget);
    this.render();
    Modal.getOrCreateInstance(this.modalElement).show();
  }

  previous() {
    this.move(-1);
  }

  next() {
    this.move(1);
  }

  touchStart(event) {
    this.touchX = event.changedTouches[0].clientX;
  }

  touchEnd(event) {
    if (this.touchX === undefined) return;

    const distance = event.changedTouches[0].clientX - this.touchX;
    this.touchX = undefined;

    if (Math.abs(distance) < SWIPE_DISTANCE) return;

    if (distance < 0) {
      this.next();
    } else {
      this.previous();
    }
  }

  handleKeydown(event) {
    if (!this.opened) return;

    if (event.key === 'ArrowLeft') this.previous();
    if (event.key === 'ArrowRight') this.next();
  }

  move(step) {
    const total = this.imageTargets.length;
    if (total < 2) return;

    this.index = (this.index + step + total) % total;
    this.render();
  }

  render() {
    const image = this.imageTargets[this.index];
    if (!image) return;

    const name = image.dataset.imageViewerName;
    const url = image.getAttribute('href');
    const total = this.imageTargets.length;

    this.pictureTarget.src = url;
    this.pictureTarget.alt = name;
    this.nameTarget.textContent = name;
    this.counterTarget.textContent = this.counterValue.replace('%{current}', this.index + 1).replace('%{total}', total);
    this.linkTarget.href = url;
    this.previousTarget.hidden = total < 2;
    this.nextTarget.hidden = total < 2;
  }

  get modalElement() {
    return this.pictureTarget.closest('.modal');
  }

  get opened() {
    return this.modalElement.classList.contains('show');
  }
}
