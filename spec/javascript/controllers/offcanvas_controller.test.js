import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import { Offcanvas } from 'bootstrap';
import OffcanvasController from '../../../app/javascript/controllers/offcanvas_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = `
  <button type="button" id="toggle" data-bs-toggle="offcanvas" data-bs-target="#sidebarOffcanvas"></button>
  <div class="offcanvas offcanvas-start" id="sidebarOffcanvas" tabindex="-1"
       data-controller="offcanvas"
       data-action="turbo:before-cache@document->offcanvas#reset">
    <button type="button" id="close" class="btn-close" data-bs-dismiss="offcanvas" data-bs-target="#sidebarOffcanvas"></button>
  </div>
`;

describe('OffcanvasController', () => {
  let application;

  const offcanvas = () => document.getElementById('sidebarOffcanvas');
  const backdrops = () => document.querySelectorAll('.offcanvas-backdrop');

  const open = async () => {
    Offcanvas.getOrCreateInstance(offcanvas()).show();
    await tick(400);
  };

  beforeEach(async () => {
    document.body.innerHTML = html;
    application = Application.start();
    application.register('offcanvas', OffcanvasController);
    await tick();
  });

  afterEach(() => {
    Offcanvas.getInstance(offcanvas())?.dispose();
    application.stop();
    document.body.innerHTML = '';
    document.body.removeAttribute('style');
  });

  it('closes the open menu before Turbo caches the page', async () => {
    await open();

    expect(offcanvas().classList.contains('show')).toBe(true);
    expect(backdrops()).toHaveLength(1);
    expect(document.body.style.overflow).toBe('hidden');

    document.dispatchEvent(new Event('turbo:before-cache'));

    expect(offcanvas().classList.contains('show')).toBe(false);
    expect(offcanvas().hasAttribute('aria-modal')).toBe(false);
    expect(offcanvas().hasAttribute('role')).toBe(false);
    expect(backdrops()).toHaveLength(0);
    expect(document.body.style.overflow).toBe('');
    expect(Offcanvas.getInstance(offcanvas())).toBeNull();
  });

  it('opens and closes the menu again after the page is cached', async () => {
    await open();
    document.dispatchEvent(new Event('turbo:before-cache'));

    await open();
    expect(offcanvas().classList.contains('show')).toBe(true);

    Offcanvas.getInstance(offcanvas()).hide();
    await tick(400);

    expect(offcanvas().classList.contains('show')).toBe(false);
    expect(backdrops()).toHaveLength(0);
  });

  it('leaves a closed menu untouched', () => {
    document.dispatchEvent(new Event('turbo:before-cache'));

    expect(offcanvas().classList.contains('show')).toBe(false);
    expect(backdrops()).toHaveLength(0);
  });
});
