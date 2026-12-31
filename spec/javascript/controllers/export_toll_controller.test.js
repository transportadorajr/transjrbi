import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import ExportTollController from '../../../app/javascript/controllers/export_toll_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = `
  <form data-controller="export-toll" data-export-toll-recipients-value='["acindar_tablada", "ferrosider"]'>
    <select id="recipient" data-export-toll-target="recipient" data-action="export-toll#toggle">
      <option value="" selected></option>
      <option value="acindar_tablada">Acindar Tablada</option>
      <option value="ferrosider">Ferrosider</option>
      <option value="aceros_py">Aceros PY</option>
    </select>
    <div id="toll_fields" data-export-toll-target="fields">
      <input id="toll">
    </div>
  </form>
`;

describe('ExportTollController', () => {
  let application;

  const element = id => document.getElementById(id);
  const hidden = () => element('toll_fields').classList.contains('d-none') && element('toll').disabled;
  const choose = async value => {
    element('recipient').value = value;
    element('recipient').dispatchEvent(new Event('change'));
    await tick();
  };

  beforeEach(async () => {
    document.body.innerHTML = html;
    application = Application.start();
    application.register('export-toll', ExportTollController);
    await tick();
  });

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('hides and disables the toll until a recipient is chosen', () => {
    expect(hidden()).toBe(true);
  });

  it('shows the toll for every recipient in Argentina and hides it for Paraguay', async () => {
    await choose('acindar_tablada');
    expect(hidden()).toBe(false);

    await choose('aceros_py');
    expect(hidden()).toBe(true);

    await choose('ferrosider');
    expect(hidden()).toBe(false);
  });
});
