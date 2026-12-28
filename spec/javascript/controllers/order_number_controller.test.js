import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import OrderNumberController from '../../../app/javascript/controllers/order_number_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = `
  <form data-controller="order-number" data-order-number-customer-codes-value="[341,344]"
        data-action="change->order-number#update">
    <div data-order-number-target="customer"><input id="customer" type="hidden" value=""></div>
    <div data-order-number-target="field">
      <label for="number"><abbr>*</abbr> Número do pedido</label>
      <input id="number" type="text">
    </div>
  </form>
`;

describe('OrderNumberController', () => {
  let application;

  const marker = () => document.querySelector('abbr');
  const number = () => document.getElementById('number');
  const choose = async code => {
    const customer = document.getElementById('customer');
    customer.value = code;
    customer.dispatchEvent(new Event('change', { bubbles: true }));
    await tick();
  };

  beforeEach(async () => {
    document.body.innerHTML = html;
    application = Application.start();
    application.register('order-number', OrderNumberController);
    await tick();
  });

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('starts optional while no customer is chosen', () => {
    expect(marker().classList.contains('d-none')).toBe(true);
    expect(number().getAttribute('aria-required')).toBe('false');
  });

  it('is required only for the customers that demand the order number', async () => {
    await choose('344');

    expect(marker().classList.contains('d-none')).toBe(false);
    expect(number().getAttribute('aria-required')).toBe('true');

    await choose('7301');

    expect(marker().classList.contains('d-none')).toBe(true);
    expect(number().getAttribute('aria-required')).toBe('false');
  });
});
