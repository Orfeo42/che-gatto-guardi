import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, test } from 'node:test';
import vm from 'node:vm';

const scope = 'https://gatto.example/';
const api = `${scope}api/v1`;
const message = {
  kind: 'appointment_overdue',
  appointment_id: 'appointment-1',
  title: 'Walk ended',
  body: 'Rex, 10:00-11:00',
  done_label: 'Done',
  no_show_label: 'No-show',
  done_message: 'Marked as done',
  failed_message: 'Saving not confirmed',
};

let listeners;
let shown;
let requests;
let opened;

const source = (file) =>
  readFileSync(new URL(`../../web/${file}`, import.meta.url), 'utf8');

// Runs the service worker as the browser does, with fake browser globals.
function loadWorker() {
  const query = new URLSearchParams({
    api,
    agenda: `${scope}#/agenda`,
    saving: 'Saving…',
  });
  const self = {
    location: { href: `${scope}firebase-messaging-sw.js?${query}` },
    addEventListener: (type, listener) => {
      listeners[type] = listener;
    },
    fetch: async (url) => {
      requests.push(url);
      return { ok: true, status: 200 };
    },
    clients: {
      matchAll: async () => [],
      openWindow: async (url) => opened.push(url),
    },
    registration: {
      scope,
      showNotification: async (title, options) => shown.push(options.body),
    },
  };
  const context = vm.createContext({
    self,
    URL,
    AbortSignal,
    importScripts: (file) => vm.runInContext(source(file), context),
  });
  vm.runInContext(source('firebase-messaging-sw.js'), context);
}

async function fire(type, event) {
  const waiting = [];
  listeners[type]({ ...event, waitUntil: (work) => waiting.push(work) });
  assert.equal(waiting.length, 1);
  await Promise.all(waiting);
}

function fakeNotification() {
  const notification = { data: message, closed: false };
  notification.close = () => {
    notification.closed = true;
  };
  return notification;
}

beforeEach(() => {
  listeners = {};
  shown = [];
  requests = [];
  opened = [];
  loadWorker();
});

test('a push shows its notification', async () => {
  await fire('push', { data: { json: () => ({ data: message }) } });

  assert.deepEqual(shown, [message.body]);
});

test('a button press keeps the notification and calls the API', async () => {
  const notification = fakeNotification();

  await fire('notificationclick', { action: 'done', notification });

  assert.equal(notification.closed, false);
  assert.deepEqual(requests, [`${api}/appointments/appointment-1/done`]);
  assert.deepEqual(shown, ['Saving…', message.done_message]);
});

test('a tap closes the notification and opens the appointment', async () => {
  const notification = fakeNotification();

  await fire('notificationclick', { action: '', notification });

  assert.equal(notification.closed, true);
  assert.deepEqual(opened, [`${scope}#/agenda/appointment-1`]);
});
