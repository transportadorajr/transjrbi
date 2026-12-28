import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import ChangeReasonController from '../../../app/javascript/controllers/change_reason_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const fields = `
  <div id="fields" data-change-reason-target="fields">
    <select id="reason"><option value="no_vehicle">Falta de veículo da JR</option></select>
    <textarea id="note"></textarea>
  </div>
`;

const html = content => `
  <form data-controller="change-reason" data-action="input->change-reason#update">
    <input id="loading_on" value="2026-12-14" data-original="2026-12-14" data-change-reason-target="date">
    <input id="delivery_on" value="" data-change-reason-target="date">
    ${content}
  </form>
`;

describe('ChangeReasonController', () => {
  let application;

  const element = id => document.getElementById(id);
  const hidden = () => element('fields').classList.contains('d-none');
  const fill = async (id, value) => {
    element(id).value = value;
    element(id).dispatchEvent(new Event('input', { bubbles: true }));
    await tick();
  };
  const start = async content => {
    document.body.innerHTML = html(content);
    application = Application.start();
    application.register('change-reason', ChangeReasonController);
    await tick();
  };

  beforeEach(() => start(fields));

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('hides and disables the reason while the dates are the stored ones', () => {
    expect(hidden()).toBe(true);
    expect(element('reason').disabled).toBe(true);
    expect(element('note').disabled).toBe(true);
  });

  it('shows the reason when a date changes and hides it when the date is restored', async () => {
    await fill('loading_on', '2026-12-15');

    expect(hidden()).toBe(false);
    expect(element('reason').disabled).toBe(false);
    expect(element('note').disabled).toBe(false);

    await fill('loading_on', '2026-12-14');

    expect(hidden()).toBe(true);
    expect(element('reason').disabled).toBe(true);
  });

  it('shows the reason when a stored date is erased', async () => {
    await fill('loading_on', '');

    expect(hidden()).toBe(false);
  });

  it('does not ask the reason for a date that was blank', async () => {
    await fill('delivery_on', '2026-12-16');

    expect(hidden()).toBe(true);
  });

  it('does nothing on a form without the reason', async () => {
    application.stop();
    await start('');
    await fill('loading_on', '2026-12-15');

    expect(element('fields')).toBeNull();
  });
});
