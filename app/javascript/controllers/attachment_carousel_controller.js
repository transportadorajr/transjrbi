import { Controller } from '@hotwired/stimulus';
import { Carousel, Modal } from 'bootstrap';

export default class extends Controller {
  static targets = ['carousel', 'document'];

  connect() {
    if (!this.hasCarouselTarget) return;

    this.carousel = Carousel.getOrCreateInstance(this.carouselTarget, {
      interval: false,
      wrap: true,
      touch: true,
      keyboard: true,
    });
    this.handleSlide = this.handleSlide.bind(this);
    this.handleShown = this.handleShown.bind(this);
    this.carouselTarget.addEventListener('slide.bs.carousel', this.handleSlide);
    this.modalElement.addEventListener('shown.bs.modal', this.handleShown);
  }

  disconnect() {
    if (!this.carousel) return;

    this.carouselTarget.removeEventListener('slide.bs.carousel', this.handleSlide);
    this.modalElement.removeEventListener('shown.bs.modal', this.handleShown);
    this.carousel.dispose();
    this.carousel = null;
  }

  show({ params: { index } }) {
    if (!this.carousel) return;

    this.activate(this.items[index]);
    Modal.getOrCreateInstance(this.modalElement).show();
  }

  activate(item) {
    if (!item) return;

    this.items.forEach(slide => slide.classList.toggle('active', slide === item));
    this.loadDocuments(item);
  }

  handleShown() {
    this.carouselTarget.focus({ preventScroll: true });
  }

  handleSlide(event) {
    this.loadDocuments(event.relatedTarget);
  }

  loadDocuments(item) {
    if (!item) return;

    this.documentTargets
      .filter(document => item.contains(document) && !document.hasAttribute('data'))
      .forEach(document => document.setAttribute('data', document.dataset.src));
  }

  get items() {
    return Array.from(this.carouselTarget.querySelectorAll('.carousel-item'));
  }

  get modalElement() {
    return this.carouselTarget.closest('.modal');
  }
}
