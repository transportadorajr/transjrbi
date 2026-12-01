import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import ToggleFieldsController from '../../../app/javascript/controllers/toggle_fields_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = `
  <form data-controller="toggle-fields" data-toggle-fields-match-value="suspension">
    <select id="kind" data-toggle-fields-target="source" data-action="toggle-fields#toggle">
      <option value="verbal_warning" selected>Advertência verbal</option>
      <option value="suspension">Suspensão</option>
    </select>
    <div id="suspension_fields" data-toggle-fields-target="fields">
      <input id="days" type="number">
    </div>
  </form>
`;

describe('ToggleFieldsController', () => {
  let application;

  const element = id => document.getElementById(id);
  const choose = async value => {
    element('kind').value = value;
    element('kind').dispatchEvent(new Event('change'));
    await tick();
  };

  beforeEach(async () => {
    document.body.innerHTML = html;
    application = Application.start();
    application.register('toggle-fields', ToggleFieldsController);
    await tick();
  });

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('hides and disables the fields when the source does not match', () => {
    expect(element('suspension_fields').classList.contains('d-none')).toBe(true);
    expect(element('days').disabled).toBe(true);
  });

  it('shows and enables the fields when the source matches', async () => {
    await choose('suspension');

    expect(element('suspension_fields').classList.contains('d-none')).toBe(false);
    expect(element('days').disabled).toBe(false);

    await choose('verbal_warning');

    expect(element('suspension_fields').classList.contains('d-none')).toBe(true);
    expect(element('days').disabled).toBe(true);
  });
});
