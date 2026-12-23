// Receives the messages of Firebase Cloud Messaging. It does not load the
// Firebase SDK: that would hand the message to the open pages instead of
// showing it whenever one of them is visible.
importScripts('push_worker.js');

const worker = pushWorker.createPushWorker({
  settings: pushWorker.settingsFrom(self.location.href),
  fetch: (...request) => self.fetch(...request),
  clients: self.clients,
  registration: self.registration,
});

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', (event) => {
  event.waitUntil(worker.handlePush(event.data?.json()));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(worker.handleClick(event.action, event.notification.data));
});
