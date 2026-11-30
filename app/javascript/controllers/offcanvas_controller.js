import { Controller } from '@hotwired/stimulus';
import { Offcanvas } from 'bootstrap';

export default class extends Controller {
  reset() {
    Offcanvas.getInstance(this.element)?.dispose();

    this.element.classList.remove('show', 'showing', 'hiding');
    this.element.removeAttribute('aria-modal');
    this.element.removeAttribute('role');

    document.querySelectorAll('.offcanvas-backdrop').forEach(backdrop => backdrop.remove());
    document.body.style.removeProperty('overflow');
    document.body.style.removeProperty('padding-right');
  }
}
