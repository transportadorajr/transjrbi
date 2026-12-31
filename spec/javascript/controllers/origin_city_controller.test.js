import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import OriginCityController from '../../../app/javascript/controllers/origin_city_controller';

const tick = () => new Promise(resolve => setTimeout(resolve, 0));

const html = (customer = '', city = '') => `
  <form data-controller="origin-city" data-origin-city-suggestions-value='{"341":5,"342":6}'
        data-action="change->origin-city#update">
    <div data-origin-city-target="customer"><input id="customer" type="hidden" value="${customer}"></div>
    <select id="city" data-origin-city-target="field">
      ${['', '5', '6', '7'].map(id => `<option value="${id}" ${id === city ? 'selected' : ''}>${id}</option>`).join('')}
    </select>
    <input id="other">
  </form>
`;

describe('OriginCityController', () => {
  let application;

  const city = () => document.getElementById('city').value;
  const change = (id, value) => {
    const input = document.getElementById(id);
    input.value = value;
    input.dispatchEvent(new Event('change', { bubbles: true }));
  };
  const mount = async (...values) => {
    document.body.innerHTML = html(...values);
    await tick();
  };

  beforeEach(async () => {
    application = Application.start();
    application.register('origin-city', OriginCityController);
    await mount();
  });

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('follows the city suggested for each customer', () => {
    change('customer', '341');
    expect(city()).toBe('5');

    change('customer', '342');
    expect(city()).toBe('6');
  });

  it('clears its own suggestion when the customer has none or is removed', () => {
    change('customer', '341');
    change('customer', '999');
    expect(city()).toBe('');

    change('customer', '341');
    change('customer', '');
    expect(city()).toBe('');
  });

  it('keeps the city chosen by the user, even when it is the suggested one', () => {
    change('customer', '341');
    change('city', '7');
    change('customer', '342');
    expect(city()).toBe('7');

    change('city', '6');
    change('customer', '341');
    expect(city()).toBe('6');
  });

  it('fills again after the user clears the city', () => {
    change('city', '7');
    change('city', '');
    change('customer', '341');

    expect(city()).toBe('5');
  });

  it('ignores the changes of the other fields', async () => {
    await mount('341', '');
    change('other', 'TEXTO');

    expect(city()).toBe('');
  });

  it('keeps following the customer after the form comes back with an error', async () => {
    await mount('341', '5');
    change('customer', '342');

    expect(city()).toBe('6');
  });

  it('tells the other controllers that the city changed', () => {
    const changed = [];
    document.querySelector('form').addEventListener('change', event => changed.push(event.target.id));
    change('customer', '341');

    expect(changed).toContain('city');
  });
});
