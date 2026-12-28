# Che gatto guardi

Scheduling and billing for a dog-sitting business. It replaces the WhatsApp chats and the paper agenda: appointments are recorded per dog, marked done when the work is done, and turned into statements per customer. Pushing appointments to each sitter's Google Calendar is planned.

## Status

The first version is implemented: customers, dogs, services and prices, appointments, invoices (statements) and a web app.

Not there yet:

- Login ([issue #26](https://github.com/Orfeo42/che-gatto-guardi/issues/26)): every request acts as the configured local user.
- Google Calendar sync: the `CalendarSync` implementation does nothing.

## Features (first implementation)

- Customers with one or more addresses; each customer has one or more dogs, each with a photo.
- Services (walk, daycare, boarding, …) with a default price per appointment, per hour or per day, following their pricing model. A dog can have its own price for a service, only needed when it differs from the default; dog prices keep their history through a `valid_from` date.
- Appointments with one or more dogs, an assigned user and one address per dog (the customer's default address, which can be changed and saved as an alternative address). An appointment with several addresses gives a Google Maps route link.
- A sitter marks an appointment as done explicitly; when it ends and is still scheduled, the assigned user gets a notification that asks to mark it.
- Statements per customer, made from the done appointments the user selects: one row per selected appointment and dog of the customer, billed at the price saved on the appointment for that dog, with the pricing and billing step saved with it (set by hand, or else the dog's own price on the service date, or else the service's default price), with a discount per row and a global discount on the statement. Statements are not fiscal invoices; tax handling is out of scope for now.
- Only customers with something to bill are offered, with all their done appointments that are not on a statement yet, whatever their date. An appointment left out stays billable. When a selected appointment is not billable anymore, for example because it was reopened or billed in the meantime, or when the total is not the one the user was shown anymore, nothing is created. The period of a statement goes from the first to the last service date of its rows and follows them when a row is removed from a draft, which makes that work billable again.
- Push notifications in the browser and in the Android app, turned on per device from the bell in the app bar and written in the language of the device (Italian or English): one when an appointment ends and is still scheduled, and one reminder after `OVERDUE_REMINDER_DELAY` (2 hours by default) if it still is. They start over when the end or the assigned user of the appointment changes, or when it is reopened. The notification has the "Done" and "No-show" buttons; tapping it opens the appointment, also where buttons are not supported (Firefox, iPhone). They need a Firebase project, see [Push notifications](#push-notifications); without one the bell is hidden and the notifications are only written to the API log.
- All data is shared between users; until login exists there is only the configured local user. Roles and a customer portal come later.

## Domain model

| Entity | Purpose |
|---|---|
| `User` | A sitter using the app; has a `calendar_id` field for the Google Calendar sync, not used yet. |
| `Customer` | The person who pays. |
| `CustomerAddress` | Addresses of a customer, one of them the default. |
| `Dog` | Belongs to one customer; has a photo. |
| `Service` | A kind of work, its pricing model (unit, hourly or daily) and its default price. |
| `DogPrice` | A dog's own price for a service, valid from a date; an exception to the service's default price. |
| `Appointment` | Time, service, assigned user, status (`scheduled`, `done`, `cancelled`, `no_show`) and calendar sync state. |
| `AppointmentDog` | A dog in an appointment, with its pickup address, stop order, discount and the price saved when the appointment was written, with its source (`override`, `list` or `default`), its pricing and its billing step. Later changes to prices or services do not alter them; editing the appointment keeps the price unless it is set by hand, a hand-set price is removed or the service changes, and keeps the pricing and billing step unless the price is looked up again or the service changes. A dog added to the appointment takes the current values. |
| `Device` | A phone or browser of a user that receives push notifications, with its Firebase installation ID and language. |
| `Invoice` / `InvoiceRow` | A statement for a customer, from the first to the last service date of its rows, with a copy of each price saved on the appointments, so later price changes never alter it. |

Every table with amounts has one `currency` column for all the amounts in a row; the default currency (`EUR`) comes from the backend configuration. Timestamps are stored as `timestamptz` and shown by the app in the device's time zone; the backend uses the `APP_TIMEZONE` time zone for statement periods and dates, for the day count of daily services and for the times in notifications.

## Integrations

Integrations sit behind interfaces, so the first implementation can run without them:

- `CalendarSync`: planned as a one-way push of appointments to the assigned user's Google Calendar, through per-user OAuth, where users who pick the same calendar share it. The current implementation does nothing.
- `Notifier`: sends notifications to users. One implementation sends push notifications through Firebase Cloud Messaging; the other, used when Firebase is not configured, writes a log line.
- `Storage`: S3-compatible object storage for dog photos.

## Tech stack

| Layer | Choice |
|---|---|
| API contract | OpenAPI first (`api/openapi.yaml`): Go server generated with `oapi-codegen`, Dart client with `swagger_parser` |
| Backend | Go |
| Database | PostgreSQL, queries with `sqlc`, migrations with `goose` |
| Frontend | Flutter: web and Android first, Windows and Linux later |
| Authentication | Planned ([issue #26](https://github.com/Orfeo42/che-gatto-guardi/issues/26)): Keycloak (or a similar identity provider), with Google as a login option |
| File storage | S3-compatible object storage |

## Repository layout

```text
api/openapi.yaml   API contract shared by backend and frontend
backend/           Go service: cmd/, internal/, migrations/
app/               Flutter application
build/             Dockerfiles and nginx config of the API and web images
deploy/            Helm chart (deploy/chart)
infra/             Garage configuration of the local stack
compose.yaml       local PostgreSQL and S3-compatible storage
```

## Development

Prerequisites: Go, fvm with the Flutter version from `app/.fvmrc` installed via `fvm install`, Docker with compose, just, golangci-lint, Node.js 22 or later (for `just lint-api` and `just test-worker`), and for the Android app JDK 21 and the Android SDK with platforms 34, 35, 36 and 37 (the app compiles against 37, some of its plugins against the older ones).

Setup: `cp .env.example .env`, then `just up` to start the local stack, then `just migrate` to apply the database migrations.

- `just up`: starts PostgreSQL and Garage with Docker Compose and prepares the Garage layout, access key and bucket.
- `just down`: stops the local stack.
- `just test`: runs the unit tests: the backend tests (`go test -short`), the Flutter tests and the service worker tests.
- `just test-worker`: runs the tests of the service worker that shows the web notifications (`app/web/push_worker.js`) with `node --test`.
- `just test-integration`: runs the backend tests without `-short` (Postgres and S3 required, so run `just up` first) against a separate test database `<POSTGRES_DB>_test` and test bucket `<S3_BUCKET>-test`; it never touches the app database or bucket. Pass a package pattern to narrow the run, e.g. `just test-integration ./internal/...`.
- `just test-db`: drops and recreates the test database and applies the migrations to it; `just test-integration` already runs it.
- `just lint`: runs golangci-lint on the backend and `flutter analyze` on the app.
- `just garage-bootstrap`: creates the Garage layout, access key, the bucket and the test bucket if they are missing from the `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY` and `S3_BUCKET` settings; `just up` already runs it.
- The API reads the object storage from `S3_HOST`, `S3_PORT`, `S3_REGION`, `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY` and `S3_BUCKET`; dog photos (JPEG, PNG or WebP, up to 5 MiB) are stored there and streamed to clients by the API at `GET /api/v1/dogs/{dog_id}/photo`, so the object storage does not need to be reachable by them.
- `just run-app-web`: runs the Flutter app as a web server on port 8090 (the backend's default `WEB_ORIGIN`) against the API at `http://localhost:8080/api/v1`; open `http://localhost:8090` while `just run-api` is running.
- `just run-app-android`: runs the Flutter app on an Android emulator against the API at `http://10.0.2.2:8080/api/v1` (the emulator's alias for the host).
- Notifications in the app: the Firebase settings come from `GET /settings` at runtime, so the app needs no `google-services.json`. On the web they need HTTPS or `localhost`. To try the Android notification without Firebase, on an emulator with a `google_apis` image and a debug build, run `adb root` and send the message by hand; it also works after closing the app (not after a force stop):

  ```sh
  adb shell "am broadcast -a com.google.android.c2dm.intent.RECEIVE \
    -n io.github.orfeo42.che_gatto_guardi/io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingReceiver \
    --es google.message_id 1 --es kind appointment_overdue --es appointment_id <id> \
    --es title 'Walk ended' --es body 'Rex' --es done_label Done --es no_show_label No-show \
    --es done_message 'Marked as done' --es no_show_message 'Marked as no-show' \
    --es changed_message 'Already changed' --es not_started_message 'Moved, not started yet' \
    --es failed_message 'Not saved'"
  ```
- The app interface is in Italian (default) and English, following the device language.
- `just lint-api`: lints `api/openapi.yaml` with Redocly CLI.
- `just generate-api`: regenerates the Go server code (`oapi-codegen`) and the Dart client package `app/packages/cgg_api` (`swagger_parser`) from `api/openapi.yaml`; generated code is committed and CI fails when it is out of date.
- `just run-api`: runs the API at `http://localhost:8080/api/v1` with the health endpoint at `http://localhost:8081/healthz`; the API has no authentication yet ([issue #26](https://github.com/Orfeo42/che-gatto-guardi/issues/26)) and every request acts as the configured local user; see [Deploy](#deploy) for how to restrict access in a cluster.
- `just generate-sql`: regenerates the Go database code with sqlc from the migrations and `backend/internal/db/queries`.
- `just migrate`: applies the database migrations with `go tool goose`.
- `just migrate-down`: rolls every migration back.
- `just migrate-status`: shows which migrations are applied.
- `just seed`: inserts the demo data into the database in `.env`; apply the migrations first.

### Push notifications

Push notifications go through Firebase Cloud Messaging (FCM). They are off while every `FIREBASE_*` variable is empty; when only some are set, or when the service account key belongs to a project other than `FIREBASE_PROJECT_ID`, the API refuses to start and logs the variable to fix.

| Variable | Default | Value |
|---|---|---|
| `OVERDUE_CHECK_INTERVAL` | `1m` | How often the API looks for appointments that have ended and for failed notifications to retry. |
| `OVERDUE_REMINDER_DELAY` | `2h` | Time between the first notification and the reminder, see [Retries and reminder](#retries-and-reminder). |
| `FIREBASE_SERVICE_ACCOUNT` | empty | The service account key: the whole JSON, on one line. **Secret.** |
| `FIREBASE_PROJECT_ID` | empty | Project ID (`projectId`). |
| `FIREBASE_API_KEY` | empty | API key of the web app (`apiKey`). |
| `FIREBASE_SENDER_ID` | empty | Sender ID (`messagingSenderId`), digits only. |
| `FIREBASE_WEB_APP_ID` | empty | App ID of the web app (`appId`). |
| `FIREBASE_WEB_VAPID_KEY` | empty | Public key of the web push certificate. |
| `FIREBASE_ANDROID_APP_ID` | empty | App ID of the Android app. |

All of them except the service account key are public: the API gives them to the app at `GET /api/v1/settings`. **Never commit the service account key**: whoever has it can send notifications to every device, and the key generated in the Firebase console can normally administer the whole Firebase project, not only the messages. Keep it in `.env` (ignored by git) or in the cluster Secret, and delete it in the Google Cloud console if it leaks.

Setup, once, in the [Firebase console](https://console.firebase.google.com):

1. Create a project (Google Analytics is not needed). **Project settings > General** shows the **Project ID**: `FIREBASE_PROJECT_ID`.
2. In **Project settings > General > Your apps**, add a **Web** app (Firebase Hosting is not needed). From the `firebaseConfig` it shows, copy `apiKey` to `FIREBASE_API_KEY`, `messagingSenderId` to `FIREBASE_SENDER_ID` and `appId` to `FIREBASE_WEB_APP_ID`.
3. In the same place add an **Android** app with the package name `io.github.orfeo42.che_gatto_guardi`. Copy its **App ID** to `FIREBASE_ANDROID_APP_ID`. The `google-services.json` file is not needed: the app gets its settings from the API.
4. In **Project settings > Cloud Messaging**, check that the **Firebase Cloud Messaging API (V1)** is enabled. Under **Web configuration > Web Push certificates** generate a key pair and copy the public key to `FIREBASE_WEB_VAPID_KEY`.
5. In **Project settings > Service accounts**, choose **Generate new private key** and save the file outside the repository. Put it on one line with `jq -c . key.json` and set `FIREBASE_SERVICE_ACCOUNT` to the result, between single quotes in `.env`: `FIREBASE_SERVICE_ACCOUNT='{"type":"service_account",...}'`. Then delete the file. This is the quickest way, but the account of that key normally has administrator rights on the project. To limit the damage of a leak, create a dedicated service account in the Google Cloud console of the same project instead, with only the role **Firebase Cloud Messaging API Admin** (`roles/firebasecloudmessaging.admin`), and generate the JSON key there. This alternative has not been tried with this app yet.
6. Restart the API. In a cluster, set the values as described in [Deploy](#deploy).

If the API key has restrictions in the Google Cloud console, they must allow both the web origin and the Android app, which use the same key.

To see the reminder without waiting, set `OVERDUE_REMINDER_DELAY` to a few minutes, for example `3m`.

#### Retries and reminder

The API remembers, for each appointment and for each of the two notifications, which devices have accepted it:

- A notification goes to the devices the user has registered at its first attempt. A device registered later gets only the notifications that start after that. Without any device the first notification counts as handled, and only the reminder can still arrive.
- When a device fails, only that device is tried again, at the first check after 1, 2, 4, 8, 16, 32 and then 60 minutes. After 10 attempts the API gives up and logs one error. A device that no longer exists for FCM is deleted and not retried.
- The reminder is due `OVERDUE_REMINDER_DELAY` after the first device accepted the first notification, or after it was handled without devices. From then on the first notification is no longer retried: a device that missed it gets the reminder. If the first notification was given up without reaching any device, there is no reminder.
- If the API stops during a send, the notification is tried again about 2 minutes later. A device that accepted just before the stop, before the API could save it, can get it twice.
- Both notifications start over when the end or the assigned user of the appointment changes, or when it is reopened. Changing the start, the service, the dogs or a discount does not notify again.

A failed send is logged as a warning, or as an error when the cause is the configuration: FCM answers 401 or 403, or Google refuses the service account key. A device registered with another Firebase project (`SENDER_ID_MISMATCH`) is a warning.

### API binary subcommands

Without arguments the API binary serves. It also has two subcommands:

- `migrate`: applies every pending migration from the migrations embedded in the binary, then exits. It needs only the `POSTGRES_*` settings. It first waits for the database, retrying connection failures and a server that is starting or shutting down every 2 seconds for up to 2 minutes, and fails at once on any other error the server reports, such as a wrong password. A Postgres advisory lock lets several runs start at once: one applies, the others wait for it.
- `seed`: inserts Italian demo data (fictional customers, dogs, services, prices and appointments dated relative to today in `APP_TIMEZONE`, no invoices and no photos) in one transaction, then exits. It refuses with a non-zero exit when the database already holds a customer or a service. It needs the `POSTGRES_*` settings, `LOCAL_USER_NAME` and `LOCAL_USER_EMAIL`; `DEFAULT_CURRENCY` (default `EUR`) and `APP_TIMEZONE` (default `Europe/Rome`) are optional.

## Deploy

Publishing a GitHub release tagged `vX.Y.Z` builds the `ghcr.io/orfeo42/che-gatto-guardi-api` and `ghcr.io/orfeo42/che-gatto-guardi-web` images tagged `X.Y.Z` and pushes the Helm chart `che-gatto-guardi` version `X.Y.Z` to `oci://ghcr.io/orfeo42/charts`. The workflow publishes only when the tagged commit is on `main` and CI passes on it. The chart lives in `deploy/chart` and runs the API, the web app and PostgreSQL.

The cluster must provide:

- A namespace for the release.
- A Secret named `che-gatto-guardi-secrets` (value `secretName`) with the keys `db-password`, `s3-access-key-id` and `s3-secret-access-key`; the chart does not create it. For push notifications add the optional key `firebase-service-account` with the service account key JSON.
- An S3 bucket and an access key for it on the S3 endpoint set by the `s3` values.
- An Ingress controller. The Ingress is disabled by default: set `ingress.main.enabled` to `true` and `host` to the public host name; the Ingress rule and the API's allowed web origin (`https://<host>`) both follow it. Never override `ingress.main.hosts`: Helm replaces lists whole, which would drop the `/api` path.

To turn on [push notifications](#push-notifications), add `firebase-service-account` to the Secret and set every value under `firebase` (`projectId`, `apiKey`, `senderId`, `webAppId`, `webVapidKey`, `androidAppId`) in the same upgrade: the API does not start with only a part of them. Write `senderId` between quotes, or Helm turns it into scientific notation. The API reads the Secret only at startup, so restart it after changing the key. The API needs outgoing HTTPS access to `fcm.googleapis.com` and `oauth2.googleapis.com`. `overdueReminderDelay` sets the delay of the reminder.

The app has no authentication until [issue #26](https://github.com/Orfeo42/che-gatto-guardi/issues/26): every request acts as the local user, so anyone who reaches the host can read and change all data. Restrict access at the network, or add an authentication middleware through `ingress.main.annotations` (`traefik.ingress.kubernetes.io/router.middlewares`). When that middleware is an oauth2-proxy, the proxy must answer 401, not the login redirect, on the API path (`api-route: ^/api/`) and serve `/oauth2/auth` on the same host. Once the session has ended, the web app then asks `/oauth2/auth` and, if that answers 401 too, reloads the page to go through the login and returns to the address it had, keeping the agenda view and the invoice filters; an appointment editor with unsaved values, also one left open on another tab of the navigation, is the screen it returns to, with those values; a new invoice with unticked appointments is also returned to, with its selection. Values typed in a dialog, and dogs ticked but not yet added in the dog picker, are lost. The Android app shows the error.

After the first release, check that the GHCR packages `che-gatto-guardi-api`, `che-gatto-guardi-web` and `charts/che-gatto-guardi` are public and change the visibility of any that is not, because the cluster pulls without credentials.

Override image tags only through the `api.image.tag` and `web.image.tag` values (empty means the chart's `appVersion`), so that the `migrate` initContainer and the API container always run the same image.

Routing contract: the API is served at `/api/v1` on the host root, `/api` (API) and `/` (web app) are on the same host, and no prefix is stripped, because `photo_url` and the web build use the root-absolute path `/api/v1`. The API health port 8081 is not exposed by any Service or Ingress.

Migrations run in the `migrate` initContainer of the API pod every time it starts; a Postgres advisory lock makes concurrent starts safe.

Migration 8 gives the services that already exist placeholder default prices (5.00 per hour, 10.00 per appointment, 30.00 per day) and saves a price on every existing appointment. After upgrading from 0.1.0, set the real default prices, and before generating invoices check the appointments whose price comes from the service: the saved price does not follow a later change of the default.

Migration 8 assumes `EUR` and `Europe/Rome` (the default `DEFAULT_CURRENCY` and `APP_TIMEZONE`), so an installation with other values has to save each service's default price again after upgrading from 0.1.0, and check the price saved on every appointment that is not on an invoice yet.

Migration 9 closes both notifications of every appointment already notified, so the upgrade sends nothing for them.

To rotate `db-password`, change the Secret, run `ALTER ROLE gatto PASSWORD '<new password>'` with `psql -U gatto -d gatto` through `kubectl exec` into the postgres pod, and restart the API Deployment: the postgres image reads the password file only when it initializes an empty data directory.

To insert the demo data once, run `just seed-cluster <context>` (the namespace and release name default to `che-gatto-guardi` and can be passed as further arguments). It refuses when the database already holds customers or services.
