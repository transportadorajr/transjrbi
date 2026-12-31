import Select2Controller from 'hotwire-select2';

const DOCUMENT_QUERY = /^[\d.\-/\s]+$/;

const DROPDOWN_GAP = 4;
const VIEWPORT_MARGIN = 8;
const MIN_DROPDOWN_WIDTH = 320;
const MAX_OPTIONS_HEIGHT = 240;
const MIN_OPTIONS_HEIGHT = 96;

let openedSelect = null;

const normalize = text => text.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');

const digits = text => text.replace(/\D/g, '');

export default class extends Select2Controller {
  static values = { ...Select2Controller.values, removeLabel: { type: String, default: 'Remover' } };

  disconnect() {
    this._closeDropdown();
    super.disconnect();
  }

  _openDropdown() {
    openedSelect?._closeDropdown();
    openedSelect = this;
    super._openDropdown();
    window.addEventListener('scroll', this._placeDropdown, { capture: true, passive: true });
    window.addEventListener('resize', this._positionDropdown);
    window.visualViewport?.addEventListener('resize', this._positionDropdown);
  }

  _closeDropdown() {
    if (!this._open) return;

    if (openedSelect === this) openedSelect = null;
    window.removeEventListener('scroll', this._placeDropdown, { capture: true });
    window.removeEventListener('resize', this._positionDropdown);
    window.visualViewport?.removeEventListener('resize', this._positionDropdown);
    super._closeDropdown();
    this._releaseSpace();
  }

  _positionDropdown = () => {
    if (!this._open) return;

    this._releaseSpace();
    this._limitOptionsHeight();
    this._placeDropdown();
    this._reserveSpace();
    this._placeDropdown();
  };

  _placeDropdown = () => {
    if (!this._open) return;

    const trigger = this.element.getBoundingClientRect();
    const availableWidth = document.documentElement.clientWidth - VIEWPORT_MARGIN * 2;
    const width = Math.min(Math.max(trigger.width, MIN_DROPDOWN_WIDTH), availableWidth);
    const left = Math.max(VIEWPORT_MARGIN, Math.min(trigger.left, availableWidth + VIEWPORT_MARGIN - width));

    Object.assign(this.dropdownTarget.style, {
      top: `${trigger.bottom + DROPDOWN_GAP}px`,
      left: `${left}px`,
      width: `${width}px`,
    });
  };

  _limitOptionsHeight() {
    const options = this.dropdownTarget.querySelector('.select2-options');
    if (!options) return;

    options.style.maxHeight = `${MAX_OPTIONS_HEIGHT}px`;
    const chrome = this.dropdownTarget.offsetHeight - options.offsetHeight;
    const available = this._viewportHeight() - this.element.offsetHeight - chrome - DROPDOWN_GAP - VIEWPORT_MARGIN * 2;

    options.style.maxHeight = `${Math.max(MIN_OPTIONS_HEIGHT, Math.min(MAX_OPTIONS_HEIGHT, available))}px`;
  }

  _reserveSpace() {
    const missing = this.dropdownTarget.getBoundingClientRect().bottom + VIEWPORT_MARGIN - this._viewportHeight();
    if (missing <= 0) return;

    const container = this._scrollContainer();
    const scrollable = () => container.scrollHeight - container.clientHeight - container.scrollTop;

    if (scrollable() < missing) {
      const height = container.clientHeight + missing;

      this._spacer = document.createElement('div');
      this._spacer.className = 'select2-spacer';
      this._spacer.style.height = `${height}px`;
      (container === document.scrollingElement ? this.element.closest('main') || document.body : container).append(
        this._spacer
      );
      this._spacer.style.height = `${height - (scrollable() - missing)}px`;
    }

    container.scrollTop += missing;
  }

  _releaseSpace() {
    this._spacer?.remove();
    this._spacer = null;
  }

  _scrollContainer() {
    const body = this.element.closest('.modal-body');
    if (body && ['auto', 'scroll'].includes(getComputedStyle(body).overflowY)) return body;

    return this.element.closest('.modal') || document.scrollingElement;
  }

  _viewportHeight() {
    return window.visualViewport?.height || window.innerHeight;
  }

  _renderSelected() {
    this._renderSelection();
    this._placeDropdown();
  }

  _renderSelection() {
    if (!this.multipleValue || this._selectedValues.size === 0) {
      super._renderSelected();
      return;
    }

    const tags = document.createElement('div');
    tags.className = 'select2-tags';

    this._selectedValues.forEach((label, value) => {
      const tag = document.createElement('span');
      tag.className = 'select2-tag';

      const text = document.createElement('span');
      text.className = 'select2-tag__label';
      text.textContent = label;

      const remove = document.createElement('button');
      remove.type = 'button';
      remove.className = 'select2-tag__remove';
      remove.dataset.action = 'click->select2#removeTag';
      remove.dataset.value = value;
      remove.setAttribute('aria-label', `${this.removeLabelValue} ${label}`);
      remove.textContent = '×';

      tag.append(text, remove);
      tags.appendChild(tag);
    });

    this.selectedTarget.replaceChildren(tags);
  }

  search() {
    const query = normalize(this.searchTarget.value);
    const documentQuery = DOCUMENT_QUERY.test(query) ? digits(query) : '';
    let hasVisible = false;

    this.optionTargets.forEach(option => {
      const label = option.dataset.label;
      const matches =
        normalize(label).includes(query) || (documentQuery !== '' && digits(label).includes(documentQuery));

      option.hidden = !matches;
      hasVisible ||= matches;
    });

    const noResults = this.dropdownTarget.querySelector('[data-select2-no-results]');
    if (noResults) noResults.hidden = hasVisible;
  }
}
