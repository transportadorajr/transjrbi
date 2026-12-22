import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import FramePollingController from '../../../app/javascript/controllers/frame_polling_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = `
  <div data-controller="frame-polling" data-frame-polling-interval-value="10" data-frame-polling-limit-value="2"
       data-frame-polling-watch-interval-value="10">
    <div id="frame" data-frame-polling-target="frame" data-action="turbo:frame-load->frame-polling#schedule">
      <p data-frame-polling-target="pending"></p>
    </div>
    <div id="expired" class="d-none" data-frame-polling-target="expired">
      <button data-action="frame-polling#restart"></button>
    </div>
  </div>
`;

describe('FramePollingController', () => {
  let application;
  let reloads;

  const frame = () => document.getElementById('frame');
  const expired = () => document.getElementById('expired');
  const load = () => frame().dispatchEvent(new Event('turbo:frame-load'));

  beforeEach(async () => {
    document.body.innerHTML = html;
    reloads = 0;
    frame().reload = () => {
      reloads += 1;
      load();
    };
    application = Application.start();
    application.register('frame-polling', FramePollingController);
    await tick();
  });

  afterEach(async () => {
    document.body.innerHTML = '';
    await tick();
    application.stop();
  });

  it('reloads the pending frame until the limit and then offers a new start', async () => {
    load();
    await tick(80);

    expect(reloads).toBe(2);
    expect(frame().classList.contains('d-none')).toBe(true);
    expect(expired().classList.contains('d-none')).toBe(false);

    document.querySelector('button').click();

    expect(reloads).toBe(3);
    expect(frame().classList.contains('d-none')).toBe(false);
    expect(expired().classList.contains('d-none')).toBe(true);
  });

  it('stops reloading once nothing is pending', async () => {
    frame().innerHTML = '';
    load();
    await tick(40);

    expect(reloads).toBe(0);
  });

  it('keeps watching past the limit and stops when the state is no longer watched', async () => {
    frame().innerHTML = '<p data-frame-polling-target="watched"></p>';
    load();
    await tick(80);

    expect(reloads).toBeGreaterThan(2);
    expect(expired().classList.contains('d-none')).toBe(true);

    frame().innerHTML = '';
    await tick(20);
    const total = reloads;
    await tick(40);

    expect(reloads).toBe(total);
  });

  it('does not reload a watched frame while the page is hidden', async () => {
    let hidden = true;
    Object.defineProperty(document, 'hidden', { configurable: true, get: () => hidden });
    frame().innerHTML = '<p data-frame-polling-target="watched"></p>';
    load();
    await tick(40);

    expect(reloads).toBe(0);

    hidden = false;
    await tick(40);
    delete document.hidden;

    expect(reloads).toBeGreaterThan(0);
  });

  it('stops reloading once the page is left', async () => {
    load();
    document.body.innerHTML = '';
    await tick(40);

    expect(reloads).toBe(0);
  });
});
