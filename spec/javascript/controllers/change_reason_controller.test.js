import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import ChangeReasonController from '../../../app/javascript/controllers/change_reason_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const stored = {
  loading_on: '2026-12-14',
  employee_id: 7,
  unloading_contact_phone: '44999990000',
  axles: [6, 9],
  prioritized: true,
};

const fields = `
  <div id="fields" data-change-reason-target="fields">
    <select id="reason"><option value="no_vehicle">Falta de veículo da JR</option></select>
    <textarea id="note"></textarea>
  </div>
`;

const html = (content, required) => `
  <form data-controller="change-reason" data-action="input->change-reason#update change->change-reason#update"
        data-change-reason-stored-value='${JSON.stringify(stored)}' data-change-reason-required-value="${required}">
    <input id="loading_on" name="cargo_shipment[loading_on]" value="2026-12-14">
    <input id="delivery_on" name="cargo_shipment[delivery_on]" value="">
    <input id="employee" type="hidden" name="cargo_shipment[employee_id]" value="7">
    <input id="phone" name="cargo_shipment[unloading_contact_phone]" value="(44) 99999-0000">
    <input id="nine" type="hidden" name="cargo_shipment[axles][]" value="9">
    <input id="six" type="hidden" name="cargo_shipment[axles][]" value="6">
    <input type="hidden" name="cargo_shipment[prioritized]" value="0">
    <input id="prioritized" type="checkbox" name="cargo_shipment[prioritized]" value="1" checked>
    ${content}
  </form>
`;

describe('ChangeReasonController', () => {
  let application;

  const element = id => document.getElementById(id);
  const hidden = () => element('fields').classList.contains('d-none');
  const notify = async target => {
    target.dispatchEvent(new Event('change', { bubbles: true }));
    await tick();
  };
  const fill = async (id, value) => {
    element(id).value = value;
    await notify(element(id));
  };
  const start = async (content, required = false) => {
    document.body.innerHTML = html(content, required);
    application = Application.start();
    application.register('change-reason', ChangeReasonController);
    await tick();
  };

  beforeEach(() => start(fields));

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('hides and disables the reason while the values are the stored ones', () => {
    expect(hidden()).toBe(true);
    expect(element('reason').disabled).toBe(true);
    expect(element('note').disabled).toBe(true);
  });

  it('shows the reason when a value changes and hides it when the value is restored', async () => {
    await fill('loading_on', '2026-12-15');

    expect(hidden()).toBe(false);
    expect(element('reason').disabled).toBe(false);
    expect(element('note').disabled).toBe(false);

    await fill('loading_on', '2026-12-14');

    expect(hidden()).toBe(true);
    expect(element('reason').disabled).toBe(true);
  });

  it('shows the reason when a stored value is erased', async () => {
    await fill('loading_on', '');

    expect(hidden()).toBe(false);
  });

  it('shows the reason when the choice of a select is replaced or removed', async () => {
    await fill('employee', '8');
    expect(hidden()).toBe(false);

    await fill('employee', '7');
    expect(hidden()).toBe(true);

    element('nine').remove();
    await notify(element('six'));
    expect(hidden()).toBe(false);
  });

  it('shows the reason when a checkbox is unchecked', async () => {
    element('prioritized').checked = false;
    await notify(element('prioritized'));

    expect(hidden()).toBe(false);
  });

  it('does not ask the reason for a field that was blank', async () => {
    await fill('delivery_on', '2026-12-16');

    expect(hidden()).toBe(true);
  });

  it('keeps the reason visible when the server requires it', async () => {
    application.stop();
    await start(fields, true);

    expect(hidden()).toBe(false);
    expect(element('reason').disabled).toBe(false);
  });

  it('does nothing on a form without the reason', async () => {
    application.stop();
    await start('');
    await fill('loading_on', '2026-12-15');

    expect(element('fields')).toBeNull();
  });
});
