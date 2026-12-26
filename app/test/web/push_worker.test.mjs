import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import '../../web/push_worker.js';

const { createPushWorker, settingsFrom } = globalThis.pushWorker;

const scope = 'https://gatto.example/';
const settings = {
  api: 'https://gatto.example/api/v1',
  agenda: 'https://gatto.example/#/agenda',
  saving: 'Saving…',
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
  not_started_message: 'Not started yet',
  failed_message: 'Saving not confirmed',
};

const otherMessage = { ...message, appointment_id: 'appointment-2' };

let shown;
let requests;
let opened;
let pages;
let respond;
let worker;
let showError;

// A notification as the browser gives it to the worker.
function fakeNotification(data) {
  const notification = { data, closed: false };
  notification.close = () => {
    notification.closed = true;
  };
  return notification;
}

function click(action, data = message) {
  return worker.handleClick(action, fakeNotification(data));
}

function refuse(body) {
  respond = async () => ({ ok: false, status: 409, json: async () => body });
}

const texts = () => shown.map(({ options }) => options.body);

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
  showError = null;
  requests = [];
  opened = [];
  pages = [];
  respond = async () => ({ ok: true, status: 200 });
  worker = createWorker(settings);
});

function createWorker(workerSettings) {
  return createPushWorker({
    settings: workerSettings,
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
      showNotification: async (title, options) => {
        if (showError) {
          throw showError;
        }
        shown.push({ title, options });
      },
    },
  });
}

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
  await click('', { title: 'News' });
  assert.deepEqual(opened, [settings.agenda]);

  pages = [fakePage(`${scope}#/customers`)];
  await click('', { title: 'News' });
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
    await click(action);

    assert.deepEqual(requests, [
      { url: `${settings.api}/appointments/appointment-1/${action}`, method: 'POST' },
    ]);
    assert.deepEqual(texts(), [settings.saving, text]);
    for (const { options } of shown) {
      assert.equal(options.tag, message.appointment_id);
      assert.deepEqual(options.actions, []);
      assert.equal(options.data, message);
    }
    assert.deepEqual(opened, []);
  });
}

for (const [code, text] of [
  ['appointment_not_scheduled', message.changed_message],
  ['appointment_not_started', message.not_started_message],
  ['appointment_invoiced', message.failed_message],
  ['toString', message.failed_message],
  [undefined, message.failed_message],
]) {
  test(`a conflict with the code ${code} says "${text}"`, async () => {
    refuse({ code });

    await click('done');

    assert.equal(texts().at(-1), text);
  });
}

test('an unreadable conflict says that saving is not confirmed', async () => {
  respond = async () => new Response('<html>', { status: 409 });
  await click('done');
  refuse(null);
  await click('done');

  assert.deepEqual(texts(), [
    settings.saving,
    message.failed_message,
    settings.saving,
    message.failed_message,
  ]);
});

test('the saving notification is silent, the result is not', async () => {
  await click('done');

  assert.deepEqual(
    shown.map(({ options }) => [options.silent, options.renotify]),
    [
      [true, false],
      [false, true],
    ],
  );
});

test('a button shows that it is saving before the request ends', async () => {
  let answer;
  respond = () => new Promise((resolve) => {
    answer = resolve;
  });
  const notification = fakeNotification(message);

  const running = worker.handleClick('done', notification);
  await new Promise(setImmediate);

  assert.deepEqual(texts(), [settings.saving]);
  assert.equal(notification.closed, false);

  answer({ ok: true, status: 200 });
  await running;

  assert.deepEqual(texts(), [settings.saving, message.done_message]);
  assert.equal(notification.closed, false);
});

test('without its saving text a button does not show "null"', async () => {
  const query = new URLSearchParams({ api: settings.api, agenda: settings.agenda });
  worker = createWorker(settingsFrom(`${scope}worker.js?${query}`));

  await click('done');

  assert.deepEqual(texts(), [message.failed_message, message.done_message]);
});

test('a second press during the request is ignored', async () => {
  await Promise.all([click('done'), click('no-show'), click('done', otherMessage)]);

  assert.deepEqual(
    requests.map(({ url }) => url),
    [
      `${settings.api}/appointments/appointment-1/done`,
      `${settings.api}/appointments/appointment-2/done`,
    ],
  );
  assert.deepEqual(
    shown.map(({ options }) => options.tag).sort(),
    ['appointment-1', 'appointment-1', 'appointment-2', 'appointment-2'],
  );
});

test('a press after an error tries again', async () => {
  showError = new TypeError('No permission');
  await assert.rejects(click('done'), TypeError);
  showError = null;
  await click('done');

  assert.equal(requests.length, 1);
  assert.deepEqual(texts(), [settings.saving, message.done_message]);
});

test('a tap closes the notification', async () => {
  const notification = fakeNotification(message);

  await worker.handleClick('', notification);

  assert.equal(notification.closed, true);
});

test('another error says that saving is not confirmed', async () => {
  respond = async () => new Response('{}', { status: 500 });

  await click('done');

  assert.equal(texts().at(-1), message.failed_message);
});

test('an unreachable API says that saving is not confirmed', async () => {
  respond = async () => {
    throw new TypeError('Failed to fetch');
  };

  await click('no-show');

  assert.equal(texts().at(-1), message.failed_message);
});

test('an API that does not answer says that saving is not confirmed', async (t) => {
  t.mock.method(AbortSignal, 'timeout', () => AbortSignal.abort());
  respond = async ({ signal }) => {
    signal.throwIfAborted();
    return { ok: true, status: 200 };
  };

  await click('done');

  assert.equal(AbortSignal.timeout.mock.callCount(), 1);
  assert.equal(texts().at(-1), message.failed_message);
});

test('only windows are used, not other workers', async () => {
  pages = [fakePage(`${scope}other.js`, { type: 'worker', controlled: true })];

  await click('');

  assert.deepEqual(pages[0].messages, []);
  assert.equal(opened.length, 1);
});

test('a button tells the open pages of the app', async () => {
  pages = [fakePage(`${scope}#/agenda`), fakePage('https://other.example/')];

  await click('done');

  assert.deepEqual(pages[0].messages, [
    { type: 'appointment_changed', appointment_id: 'appointment-1' },
  ]);
  assert.deepEqual(pages[1].messages, []);
  assert.equal(pages[0].focused, false);
});

test('a tap uses the open page', async () => {
  pages = [fakePage(`${scope}#/customers`)];

  await click('');

  assert.equal(pages[0].focused, true);
  assert.deepEqual(pages[0].messages, [
    { type: 'appointment_opened', appointment_id: 'appointment-1' },
  ]);
  assert.deepEqual(opened, []);
  assert.deepEqual(requests, []);
});

test('a tap opens the appointment when the app is closed', async () => {
  await click('');

  assert.deepEqual(opened, ['https://gatto.example/#/agenda/appointment-1']);
});

test('a tap on the result opens the appointment too', async () => {
  await click('done');
  await click('', shown.at(-1).options.data);

  assert.deepEqual(opened, ['https://gatto.example/#/agenda/appointment-1']);
});
