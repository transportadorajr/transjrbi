import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import 'bootstrap';
import ImageViewerController from '../../../app/javascript/controllers/image_viewer_controller';

const tick = () => new Promise(resolve => setTimeout(resolve, 0));

const imageLink = (id, name) => `
  <a href="/maintenance_orders/1/attachments/${id}" id="image_${id}" data-image-viewer-target="image"
     data-image-viewer-name="${name}" data-bs-toggle="modal" data-bs-target="#attachment_viewer"
     data-action="image-viewer#open">${name}</a>
`;

const html = links => `
  <div data-controller="image-viewer" data-image-viewer-counter-value="%{current} de %{total}">
    ${links}
    <a href="/maintenance_orders/1/attachments/9" id="document">nota.pdf</a>
    <div class="modal" id="attachment_viewer" tabindex="-1">
      <div class="modal-dialog">
        <div class="modal-content">
          <button type="button" id="previous" data-image-viewer-target="previous" data-action="image-viewer#previous"></button>
          <div data-action="touchstart->image-viewer#touchStart touchend->image-viewer#touchEnd">
            <img id="picture" alt="" data-image-viewer-target="picture">
          </div>
          <button type="button" id="next" data-image-viewer-target="next" data-action="image-viewer#next"></button>
          <span id="name" data-image-viewer-target="name"></span>
          <span id="counter" data-image-viewer-target="counter"></span>
          <a href="#" id="link" data-image-viewer-target="link"></a>
        </div>
      </div>
    </div>
  </div>
`;

const element = id => document.getElementById(id);

const shown = () => ({
  src: element('picture').getAttribute('src'),
  alt: element('picture').getAttribute('alt'),
  name: element('name').textContent,
  counter: element('counter').textContent,
  link: element('link').getAttribute('href'),
});

const press = key => document.dispatchEvent(new KeyboardEvent('keydown', { key }));

const touch = (type, clientX) => {
  const event = new Event(type, { bubbles: true });
  event.changedTouches = [{ clientX }];
  element('picture').dispatchEvent(event);
};

describe('ImageViewerController', () => {
  let application;

  const mount = async links => {
    document.body.innerHTML = html(links);
    application = Application.start();
    application.register('image-viewer', ImageViewerController);
    await tick();
  };

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
    document.body.className = '';
    document.body.removeAttribute('style');
  });

  describe('with several images', () => {
    beforeEach(async () => {
      await mount(imageLink(1, 'freio.jpg') + imageLink(2, 'pneu.jpg') + imageLink(3, 'motor.jpg'));
    });

    it('loads no image before one is clicked', () => {
      expect(element('picture').getAttribute('src')).toBeNull();
    });

    it('opens the clicked image in the viewer instead of following the link', async () => {
      const event = new MouseEvent('click', { bubbles: true, cancelable: true });
      element('image_2').dispatchEvent(event);
      await tick();

      expect(event.defaultPrevented).toBe(true);
      expect(element('attachment_viewer').classList.contains('show')).toBe(true);
      expect(shown()).toEqual({
        src: '/maintenance_orders/1/attachments/2',
        alt: 'pneu.jpg',
        name: 'pneu.jpg',
        counter: '2 de 3',
        link: '/maintenance_orders/1/attachments/2',
      });
      expect(element('previous').hidden).toBe(false);
      expect(element('next').hidden).toBe(false);
    });

    it('moves to the next and the previous image, going around the ends', async () => {
      element('image_3').click();
      await tick();

      element('next').click();
      expect(shown().counter).toBe('1 de 3');
      expect(shown().name).toBe('freio.jpg');

      element('previous').click();
      expect(shown().name).toBe('motor.jpg');
    });

    it('moves with the arrow keys only while the viewer is open', async () => {
      press('ArrowRight');
      expect(element('picture').getAttribute('src')).toBeNull();

      element('image_1').click();
      await tick();

      press('ArrowRight');
      expect(shown().name).toBe('pneu.jpg');

      press('ArrowLeft');
      expect(shown().name).toBe('freio.jpg');
    });

    it('moves with a swipe and ignores a short touch', async () => {
      element('image_1').click();
      await tick();

      touch('touchstart', 300);
      touch('touchend', 280);
      expect(shown().name).toBe('freio.jpg');

      touch('touchstart', 300);
      touch('touchend', 200);
      expect(shown().name).toBe('pneu.jpg');

      touch('touchstart', 100);
      touch('touchend', 250);
      expect(shown().name).toBe('freio.jpg');
    });

    it('leaves the documents out of the viewer', () => {
      const event = new MouseEvent('click', { bubbles: true, cancelable: true });
      element('document').dispatchEvent(event);

      expect(event.defaultPrevented).toBe(false);
      expect(element('attachment_viewer').classList.contains('show')).toBe(false);
    });
  });

  describe('with a single image', () => {
    beforeEach(async () => {
      await mount(imageLink(1, 'freio.jpg'));
    });

    it('hides the navigation', async () => {
      element('image_1').click();
      await tick();

      expect(shown().counter).toBe('1 de 1');
      expect(element('previous').hidden).toBe(true);
      expect(element('next').hidden).toBe(true);

      press('ArrowRight');
      expect(shown().name).toBe('freio.jpg');
    });
  });
});
