import { Controller } from '@hotwired/stimulus';
import { Carousel } from 'bootstrap';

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
    this.carouselTarget.addEventListener('slide.bs.carousel', this.handleSlide);
    this.loadDocuments(this.carouselTarget.querySelector('.carousel-item.active'));
  }

  disconnect() {
    if (!this.carousel) return;

    this.carouselTarget.removeEventListener('slide.bs.carousel', this.handleSlide);
    this.carousel.dispose();
    this.carousel = null;
  }

  show({ params: { index } }) {
    if (!this.carousel) return;

    this.carousel.to(index);
    this.carouselTarget.focus({ preventScroll: true });
    this.carouselTarget.scrollIntoView?.({ behavior: 'smooth', block: 'nearest' });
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
}
