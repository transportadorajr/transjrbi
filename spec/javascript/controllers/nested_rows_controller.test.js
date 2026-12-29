import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import NestedRowsController from '../../../app/javascript/controllers/nested_rows_controller';

const tick = () => new Promise(resolve => setTimeout(resolve, 0));

const row = `
  <div data-nested-rows-target="row">
    <input type="hidden" name="group[plates][NEW_RECORD][id]">
    <input name="group[plates][NEW_RECORD][plate]">
    <button type="button" class="remove" data-action="nested-rows#remove">x</button>
  </div>
`;

const html = `
  <div data-controller="nested-rows">
    <template data-nested-rows-target="template">${row}</template>
    <div id="list" data-nested-rows-target="list"></div>
    <button id="add" type="button" data-action="nested-rows#add">add</button>
  </div>
`;

describe('NestedRowsController', () => {
  let application;

  const add = () => document.getElementById('add').click();
  const names = () => [...document.querySelectorAll('#list input:not([type="hidden"])')].map(input => input.name);

  beforeEach(async () => {
    document.body.innerHTML = html;
    application = Application.start();
    application.register('nested-rows', NestedRowsController);
    await tick();
  });

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  it('adds rows with a unique numeric index and focuses the first visible field', () => {
    add();
    add();

    expect(names()).toHaveLength(2);
    expect(new Set(names()).size).toBe(2);
    names().forEach(name => expect(name).toMatch(/^group\[plates\]\[\d+\]\[plate\]$/));
    expect(document.activeElement.name).toBe(names()[1]);
  });

  it('removes only the row of the clicked button', async () => {
    add();
    add();
    await tick();
    const [, second] = names();

    document.querySelector('#list .remove').click();

    expect(names()).toEqual([second]);
  });
});
