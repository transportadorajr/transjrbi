import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { Application } from '@hotwired/stimulus';
import ChatController from '../../../app/javascript/controllers/chat_controller';

const tick = (ms = 0) => new Promise(resolve => setTimeout(resolve, ms));

const html = `
  <div id="chat" data-controller="chat" data-action="hidden.bs.modal->chat#close" data-chat-interval-value="15">
    <div id="panel" data-chat-target="panel">
      <form data-chat-target="filters"><input name="search"></form>
      <div id="list" data-chat-target="list" data-action="turbo:frame-load->chat#highlight">
        <a id="maria" data-chat-target="item" data-conversation="maria" data-action="chat#open"></a>
        <a id="antonio" data-chat-target="item" data-conversation="antonio" data-action="chat#open"></a>
      </div>
      <div id="thread" data-chat-target="thread" data-action="turbo:frame-load->chat#loaded">
        <header data-chat-target="current" data-conversation="maria"><button id="back" data-action="chat#back"></button></header>
        <div id="messages" data-chat-target="messages">
          <div id="earlier"><button id="load" data-action="chat#remember"></button></div>
        </div>
      </div>
    </div>
    <button id="clear" data-action="chat#clear"></button>
  </div>
`;

describe('ChatController', () => {
  let application;
  let reloads;

  const get = id => document.getElementById(id);
  const load = id => get(id).dispatchEvent(new Event('turbo:frame-load', { bubbles: true }));
  const resize = scrollHeight => {
    Object.defineProperty(get('messages'), 'scrollHeight', { value: scrollHeight, configurable: true });
    Object.defineProperty(get('messages'), 'clientHeight', { value: 200, configurable: true });
  };

  beforeEach(async () => {
    document.body.innerHTML = html;
    reloads = { list: 0, thread: 0 };
    ['list', 'thread'].forEach(id => {
      get(id).reload = () => {
        reloads[id] += 1;
      };
    });
    resize(1000);
    application = Application.start();
    application.register('chat', ChatController);
    await tick();
  });

  afterEach(async () => {
    document.body.innerHTML = '';
    await tick();
    application.stop();
  });

  it('opens the conversation over the list and goes back', () => {
    get('maria').click();
    expect(get('panel').classList.contains('is-open')).toBe(true);

    get('back').click();
    expect(get('panel').classList.contains('is-open')).toBe(false);
  });

  it('starts at the last message and highlights the open conversation', () => {
    load('thread');

    expect(get('messages').scrollTop).toBe(1000);
    expect(get('maria').classList.contains('active')).toBe(true);
    expect(get('antonio').classList.contains('active')).toBe(false);
  });

  it('keeps the position when the earlier messages are loaded', () => {
    get('messages').scrollTop = 100;
    get('load').click();
    resize(1600);
    load('earlier');

    expect(get('messages').scrollTop).toBe(700);
  });

  it('refreshes the list and the conversation read at its end', async () => {
    get('messages').scrollTop = 800;
    await tick(50);

    expect(reloads.list).toBeGreaterThan(0);
    expect(reloads.thread).toBeGreaterThan(0);
  });

  it('does not refresh the conversation while older messages are read', async () => {
    get('messages').scrollTop = 100;
    await tick(50);

    expect(reloads.list).toBeGreaterThan(0);
    expect(reloads.thread).toBe(0);
  });

  it('removes the messages and stops refreshing when the modal is closed', async () => {
    const list = get('list');
    get('panel').dispatchEvent(new Event('hidden.bs.modal', { bubbles: true }));
    await tick();
    const { list: before } = reloads;
    await tick(50);

    expect(get('chat')).toBeNull();
    expect(list.isConnected).toBe(false);
    expect(reloads.list).toBe(before);
  });

  it('clears the filters and submits the form again', () => {
    const form = document.querySelector('form');
    let submits = 0;
    form.requestSubmit = () => {
      submits += 1;
    };
    form.search.value = 'Maria';

    get('clear').click();

    expect(form.search.value).toBe('');
    expect(submits).toBe(1);
  });
});
