import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import '../../web/push_worker.js';

const { createPushWorker, settingsFrom } = globalThis.pushWorker;

const scope = 'https://gatto.example/';
const settings = {
  api: 'https://gatto.example/api/v1',
  agenda: 'https://gatto.example/#/agenda',
};
const message = {
  kind: 'appointment_overdue',
  appointment_id: 'appointment-1',
  title: 'Walk ended',
  body: 'Rex, 10:00-11:00',
  done_label: 'Done',
  no_show_label: 'No-show',
  done_message: 'Marked as done',
  no_show_message: 'Marked as no-show',
  changed_message: 'Already changed',
  failed_message: 'Not saved',
};

let shown;
let requests;
let opened;
let pages;
let respond;
let worker;

function fakePage(url, { type = 'window', controlled = false } = {}) {
  const page = { url, type, controlled, focused: false, messages: [] };
  page.focus = async () => {
    page.focused = true;
  };
  page.postMessage = (data) => page.messages.push(data);
  return page;
}

beforeEach(() => {
  shown = [];
  requests = [];
  opened = [];
  pages = [];
  respond = async () => ({ ok: true, status: 200 });
  worker = createPushWorker({
    settings,
    fetch: (url, options) => {
      requests.push({ url, method: options.method });
      return respond(options);
    },
    clients: {
      matchAll: async ({ type = 'window', includeUncontrolled = false } = {}) =>
        pages.filter(
          (page) =>
            (type === 'all' || page.type === type) &&
            (includeUncontrolled || page.controlled),
        ),
      openWindow: async (url) => opened.push(url),
    },
    registration: {
      scope,
      showNotification: async (title, options) => shown.push({ title, options }),
    },
  });
});

test('reads its settings from its own address', () => {
  const query = new URLSearchParams(settings);
  assert.deepEqual(settingsFrom(`${scope}worker.js?${query}`), settings);
});

for (const kind of ['appointment_overdue', 'appointment_reminder']) {
  test(`shows ${kind} with the two buttons`, async () => {
    await worker.handlePush({ data: { ...message, kind } });

    const [{ title, options }] = shown;
    assert.equal(title, message.title);
    assert.equal(options.body, message.body);
    assert.equal(options.tag, message.appointment_id);
    assert.equal(options.renotify, true);
    assert.deepEqual(options.actions, [
      { action: 'done', title: 'Done' },
      { action: 'no-show', title: 'No-show' },
    ]);
  });
}

test('shows a message of another kind without buttons', async () => {
  await worker.handlePush({ data: { kind: 'other', title: 'News', body: 'Text' } });
  await worker.handlePush({ data: { ...message, appointment_id: '' } });

  assert.deepEqual(
    shown.map(({ title, options }) => [title, options.body, options.actions]),
    [
      ['News', 'Text', []],
      [message.title, message.body, []],
    ],
  );
  assert.deepEqual(shown.map(({ options }) => options.renotify), [false, false]);
});

test('a tap on a message without appointment opens the agenda', async () => {
  await worker.handleClick('', { title: 'News' });
  assert.deepEqual(opened, [settings.agenda]);

  pages = [fakePage(`${scope}#/customers`)];
  await worker.handleClick('', { title: 'News' });
  assert.equal(pages[0].focused, true);
  assert.deepEqual(pages[0].messages, []);
});

test('ignores a push without text', async () => {
  await worker.handlePush(undefined);
  await worker.handlePush({});
  await worker.handlePush({ data: {} });

  assert.equal(shown.length, 0);
});

for (const [action, text] of [
  ['done', message.done_message],
  ['no-show', message.no_show_message],
]) {
  test(`${action} calls the API and tells the result`, async () => {
    await worker.handleClick(action, message);

    assert.deepEqual(requests, [
      { url: `${settings.api}/appointments/appointment-1/${action}`, method: 'POST' },
    ]);
    assert.equal(shown[0].options.body, text);
    assert.equal(shown[0].options.tag, message.appointment_id);
    assert.deepEqual(shown[0].options.actions, []);
    assert.deepEqual(opened, []);
  });
}

test('a conflict says that the status was already changed', async () => {
  respond = async () => ({ ok: false, status: 409 });

  await worker.handleClick('done', message);

  assert.equal(shown[0].options.body, message.changed_message);
});

test('another error says that nothing was saved', async () => {
  respond = async () => ({ ok: false, status: 500 });

  await worker.handleClick('done', message);

  assert.equal(shown[0].options.body, message.failed_message);
});

test('an unreachable API says that nothing was saved', async () => {
  respond = async () => {
    throw new TypeError('Failed to fetch');
  };

  await worker.handleClick('no-show', message);

  assert.equal(shown[0].options.body, message.failed_message);
});

test('an API that does not answer says that nothing was saved', async (t) => {
  t.mock.method(AbortSignal, 'timeout', () => AbortSignal.abort());
  respond = async ({ signal }) => {
    signal.throwIfAborted();
    return { ok: true, status: 200 };
  };

  await worker.handleClick('done', message);

  assert.equal(AbortSignal.timeout.mock.callCount(), 1);
  assert.equal(shown[0].options.body, message.failed_message);
});

test('only windows are used, not other workers', async () => {
  pages = [fakePage(`${scope}other.js`, { type: 'worker', controlled: true })];

  await worker.handleClick('', message);

  assert.deepEqual(pages[0].messages, []);
  assert.equal(opened.length, 1);
});

test('a button tells the open pages of the app', async () => {
  pages = [fakePage(`${scope}#/agenda`), fakePage('https://other.example/')];

  await worker.handleClick('done', message);

  assert.deepEqual(pages[0].messages, [
    { type: 'appointment_changed', appointment_id: 'appointment-1' },
  ]);
  assert.deepEqual(pages[1].messages, []);
  assert.equal(pages[0].focused, false);
});

test('a tap uses the open page', async () => {
  pages = [fakePage(`${scope}#/customers`)];

  await worker.handleClick('', message);

  assert.equal(pages[0].focused, true);
  assert.deepEqual(pages[0].messages, [
    { type: 'appointment_opened', appointment_id: 'appointment-1' },
  ]);
  assert.deepEqual(opened, []);
  assert.deepEqual(requests, []);
});

test('a tap opens the appointment when the app is closed', async () => {
  await worker.handleClick('', message);

  assert.deepEqual(opened, ['https://gatto.example/#/agenda/appointment-1']);
});

test('a tap on the result opens the appointment too', async () => {
  await worker.handleClick('done', message);
  await worker.handleClick('', shown[0].options.data);

  assert.deepEqual(opened, ['https://gatto.example/#/agenda/appointment-1']);
});
