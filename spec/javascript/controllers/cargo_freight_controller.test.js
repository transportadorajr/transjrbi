import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import CargoFreightController from '../../../app/javascript/controllers/cargo_freight_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = (freight = true) => `
  <form data-controller="cargo-freight" data-action="input->cargo-freight#update change->cargo-freight#update">
    <input id="weight" value="30" data-cargo-freight-target="weight">
    ${
      freight
        ? `<select id="type" data-cargo-freight-target="type">
             <option value="" selected></option>
             <option value="per_ton">Por tonelada</option>
             <option value="full">Frete cheio</option>
           </select>
           <div id="rate_fields" data-cargo-freight-target="rateFields"><input id="rate" data-cargo-freight-target="rate"></div>
           <div id="total_fields" data-cargo-freight-target="totalFields"><input id="total" data-cargo-freight-target="total"></div>`
        : ''
    }
  </form>
`;

describe('CargoFreightController', () => {
  let application;

  const element = id => document.getElementById(id);
  const hidden = id => element(id).classList.contains('d-none');
  const fill = (id, value, event = 'input') => {
    element(id).value = value;
    element(id).dispatchEvent(new Event(event, { bubbles: true }));
  };
  const mount = async markup => {
    document.body.innerHTML = markup;
    application = Application.start();
    application.register('cargo-freight', CargoFreightController);
    await tick();
  };

  beforeEach(() => mount(html()));

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('hides the values until a type is chosen', () => {
    expect(hidden('rate_fields')).toBe(true);
    expect(hidden('total_fields')).toBe(true);
  });

  it('calculates the total from the weight and the rate per ton', () => {
    fill('type', 'per_ton', 'change');
    fill('rate', '100,00');

    expect(hidden('rate_fields')).toBe(false);
    expect(element('total').value).toBe('3.000,00');
    expect(element('total').readOnly).toBe(true);

    fill('weight', '37,5');
    expect(element('total').value).toBe('3.750,00');

    fill('weight', '');
    expect(element('total').value).toBe('');
  });

  it('keeps the typed total of a full freight when the weight changes', () => {
    fill('type', 'full', 'change');
    fill('total', '5.000,00');
    fill('weight', '40');

    expect(hidden('rate_fields')).toBe(true);
    expect(element('total').readOnly).toBe(false);
    expect(element('total').value).toBe('5.000,00');
  });

  it('does nothing without the freight fields', async () => {
    application.stop();
    await mount(html(false));
    fill('weight', '40');

    expect(element('weight').value).toBe('40');
  });
});
