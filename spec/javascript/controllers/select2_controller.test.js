import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import Select2Controller from '../../../app/javascript/controllers/select2_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = `
  <div data-controller="select2" data-select2-name="customer_code">
    <input type="hidden" name="customer_code" data-select2-target="hiddenInput">
    <div data-select2-target="selected"></div>
    <div data-select2-target="dropdown">
      <input type="search" data-select2-target="search">
      <ul>
        <li data-select2-target="option" data-value="1" data-label="USIMINAS - 12.345.678/0001-90">a</li>
        <li data-select2-target="option" data-value="2" data-label="JOÃO 100 - 98.765.432/0001-10">b</li>
        <li data-select2-no-results hidden>none</li>
      </ul>
    </div>
  </div>
`;

describe('Select2Controller', () => {
  let application;

  const search = query => {
    document.querySelector('input[type="search"]').value = query;
    application.getControllerForElementAndIdentifier(document.querySelector('[data-controller]'), 'select2').search();
  };
  const visible = () =>
    [...document.querySelectorAll('[data-select2-target="option"]')]
      .filter(option => !option.hidden)
      .map(option => option.dataset.value);
  const noResults = () => document.querySelector('[data-select2-no-results]');

  beforeEach(async () => {
    document.body.innerHTML = html;
    application = Application.start();
    application.register('select2', Select2Controller);
    await tick();
  });

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('matches the name ignoring case and accents', () => {
    search('joao');

    expect(visible()).toEqual(['2']);
  });

  it('matches the document typed with only digits', () => {
    search('12345678');

    expect(visible()).toEqual(['1']);
  });

  it('matches the document typed with its punctuation', () => {
    search('98.765');

    expect(visible()).toEqual(['2']);
  });

  it('does not compare the digits of a query that has letters', () => {
    search('usiminas 12');

    expect(visible()).toEqual([]);
  });

  it('shows the no results message when nothing matches', () => {
    search('xyz');

    expect(noResults().hidden).toBe(false);
  });

  describe('when the dropdown opens', () => {
    const wrapper = () => document.querySelector('[data-controller="select2"]');
    const dropdown = () => document.querySelector('[data-select2-target="dropdown"]');
    const controller = (element = wrapper()) => application.getControllerForElementAndIdentifier(element, 'select2');
    const open = element => controller(element).toggleDropdown(new Event('click'));
    const placeTrigger = rect => {
      wrapper().getBoundingClientRect = () => ({ top: rect.bottom - 38, ...rect });
      dropdown().getBoundingClientRect = () => ({ bottom: parseFloat(dropdown().style.top) + 300 });
    };

    beforeEach(() => {
      Object.defineProperty(document.documentElement, 'clientWidth', { value: 1000, configurable: true });
    });

    afterEach(() => {
      delete document.documentElement.clientWidth;
    });

    it('opens below the field even at the bottom of the screen', () => {
      placeTrigger({ left: 100, bottom: window.innerHeight - 10, width: 400 });
      open();

      expect(dropdown().style.top).toBe(`${window.innerHeight - 6}px`);
      expect(dropdown().style.bottom).toBe('');
    });

    it('makes room at the end of the modal only while it is open', () => {
      const modal = document.createElement('div');
      modal.className = 'modal';
      wrapper().before(modal);
      modal.append(wrapper());
      placeTrigger({ left: 100, bottom: window.innerHeight - 10, width: 400 });
      open();

      expect(modal.lastElementChild.className).toBe('select2-spacer');

      document.body.click();

      expect(modal.querySelector('.select2-spacer')).toBeNull();
    });

    it('is wider than a narrow field', () => {
      placeTrigger({ left: 100, bottom: 200, width: 120 });
      open();

      expect(dropdown().style.width).toBe('320px');
      expect(dropdown().style.left).toBe('100px');
    });

    it('stays inside the screen when the field is close to its right edge', () => {
      placeTrigger({ left: 900, bottom: 200, width: 90 });
      open();

      expect(dropdown().style.left).toBe('672px');
    });

    it('follows the field while the container scrolls', () => {
      placeTrigger({ left: 100, bottom: 200, width: 400 });
      open();
      placeTrigger({ left: 100, bottom: 150, width: 400 });
      window.dispatchEvent(new Event('scroll'));

      expect(dropdown().style.top).toBe('154px');
    });

    it('closes the one that was open when another one opens', async () => {
      document.body.insertAdjacentHTML('beforeend', html);
      await tick();
      const [first, second] = document.querySelectorAll('[data-controller="select2"]');
      open(first);
      open(second);

      expect(first.querySelector('.select2-dropdown--open')).toBeNull();
      expect(second.querySelector('.select2-dropdown--open')).not.toBeNull();
    });
  });

  describe('with multiple values', () => {
    const multipleHtml = `
      <div data-controller="select2" data-select2-name="product_names[]" data-select2-multiple-value="true"
           data-select2-remove-label-value="Remover" data-select2-placeholder-value="Selecione">
        <input type="hidden" name="product_names[]" value="BOBINA" data-select2-target="hiddenInput">
        <div data-select2-target="selected"></div>
        <div data-select2-target="dropdown">
          <input type="search" data-select2-target="search">
          <ul>
            <li data-select2-target="option" data-value="BOBINA" data-label="BOBINA (2 CT-es)"
                data-action="click->select2#selectOption">a</li>
            <li data-select2-target="option" data-value="<b>CHAPAS</b>" data-label="<b>CHAPAS</b>"
                data-action="click->select2#selectOption">b</li>
          </ul>
        </div>
      </div>
    `;
    const tags = () => [...document.querySelectorAll('.select2-tag__label')].map(tag => tag.textContent);
    const values = () => [...document.querySelectorAll('input[type="hidden"]')].map(input => input.value);

    beforeEach(async () => {
      application.stop();
      document.body.innerHTML = multipleHtml;
      application = Application.start();
      application.register('select2', Select2Controller);
      await tick();
    });

    it('starts with the values already selected as tags', () => {
      expect(tags()).toEqual(['BOBINA (2 CT-es)']);
      expect(values()).toEqual(['BOBINA']);
    });

    it('adds a value as text without rendering its markup', () => {
      document.querySelectorAll('[data-select2-target="option"]')[1].click();

      expect(tags()).toEqual(['BOBINA (2 CT-es)', '<b>CHAPAS</b>']);
      expect(document.querySelector('.select2-tags b')).toBeNull();
      expect(values()).toEqual(['BOBINA', '<b>CHAPAS</b>']);
    });

    it('removes a value from its tag and keeps an empty value when none is left', async () => {
      document.querySelector('.select2-tag__remove').click();
      await tick();

      expect(tags()).toEqual([]);
      expect(document.querySelector('.select2-placeholder').textContent).toBe('Selecione');
      expect(values()).toEqual(['']);
    });

    it('labels the remove button with the value', () => {
      expect(document.querySelector('.select2-tag__remove').getAttribute('aria-label')).toBe(
        'Remover BOBINA (2 CT-es)'
      );
    });
  });
});
