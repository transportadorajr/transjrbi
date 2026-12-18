import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import 'bootstrap';
import AttachmentCarouselController from '../../../app/javascript/controllers/attachment_carousel_controller';

const wait = (ms = 30) => new Promise(resolve => setTimeout(resolve, ms));

const imageSlide = (id, active = false) => `
  <div class="carousel-item${active ? ' active' : ''}" id="slide_${id}">
    <img src="/maintenance_orders/1/attachments/${id}" alt="foto-${id}.jpg">
  </div>
`;

const documentSlide = (id, active = false) => `
  <div class="carousel-item${active ? ' active' : ''}" id="slide_${id}">
    <object type="application/pdf" id="document_${id}" data-attachment-carousel-target="document"
            data-src="/maintenance_orders/1/attachments/${id}"></object>
  </div>
`;

const thumbnail = (id, index) => `
  <a href="/maintenance_orders/1/attachments/${id}" id="thumbnail_${id}" target="_blank"
     data-action="attachment-carousel#show:prevent" data-attachment-carousel-index-param="${index}">${id}</a>
`;

const html = (slides, thumbnails) => `
  <div data-controller="attachment-carousel">
    ${thumbnails}
    <div class="modal" id="attachment_lightbox" tabindex="-1">
      <div class="modal-dialog">
        <div class="modal-content">
          <div id="attachment_carousel" class="carousel slide" tabindex="0" data-attachment-carousel-target="carousel">
            <div class="carousel-inner">${slides}</div>
            <button type="button" id="previous" data-bs-target="#attachment_carousel" data-bs-slide="prev"></button>
            <button type="button" id="next" data-bs-target="#attachment_carousel" data-bs-slide="next"></button>
          </div>
        </div>
      </div>
    </div>
  </div>
`;

const element = id => document.getElementById(id);
const activeSlide = () => document.querySelector('.carousel-item.active').id;

describe('AttachmentCarouselController', () => {
  let application;

  const mount = async markup => {
    document.body.innerHTML = markup;
    application = Application.start();
    application.register('attachment-carousel', AttachmentCarouselController);
    await wait(0);
  };

  afterEach(() => {
    application.stop();
    document.body.innerHTML = '';
  });

  describe('with images and PDFs', () => {
    beforeEach(async () => {
      await mount(
        html(
          documentSlide(1, true) + imageSlide(2) + documentSlide(3),
          thumbnail(1, 0) + thumbnail(2, 1) + thumbnail(3, 2)
        )
      );
    });

    it('loads no PDF before the lightbox is opened', () => {
      expect(element('attachment_lightbox').classList.contains('show')).toBe(false);
      expect(element('document_1').hasAttribute('data')).toBe(false);
      expect(element('document_3').hasAttribute('data')).toBe(false);
    });

    it('opens the clicked thumbnail in the lightbox instead of following the link', async () => {
      const event = new MouseEvent('click', { bubbles: true, cancelable: true });
      element('thumbnail_3').dispatchEvent(event);
      await wait(400);

      expect(event.defaultPrevented).toBe(true);
      expect(element('attachment_lightbox').classList.contains('show')).toBe(true);
      expect(activeSlide()).toBe('slide_3');
      expect(document.querySelectorAll('.carousel-item.active')).toHaveLength(1);
      expect(element('document_3').getAttribute('data')).toBe('/maintenance_orders/1/attachments/3');
      expect(element('document_1').hasAttribute('data')).toBe(false);
      expect(document.activeElement).toBe(element('attachment_carousel'));
    });

    it('goes around the ends in both directions', async () => {
      element('previous').click();
      await wait();
      expect(activeSlide()).toBe('slide_3');

      element('next').click();
      await wait();
      expect(activeSlide()).toBe('slide_1');

      element('next').click();
      await wait();
      expect(activeSlide()).toBe('slide_2');
    });

    it('loads the PDF of the slide reached with the arrows', async () => {
      element('thumbnail_2').click();
      await wait();

      element('next').click();
      await wait();

      expect(activeSlide()).toBe('slide_3');
      expect(element('document_3').getAttribute('data')).toBe('/maintenance_orders/1/attachments/3');
    });

    it('loads a PDF a single time', async () => {
      element('thumbnail_3').click();
      await wait();
      element('document_3').setAttribute('data', '/loaded');

      element('next').click();
      await wait();
      element('previous').click();
      await wait();

      expect(element('document_3').getAttribute('data')).toBe('/loaded');
    });
  });

  describe('without files to view', () => {
    it('connects without a carousel', async () => {
      await mount('<div data-controller="attachment-carousel"></div>');

      expect(application.controllers).toHaveLength(1);
    });
  });
});
