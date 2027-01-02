<img src="docs/ui/logo.svg" alt="" width="80">

# Vektor

Vektor is a self-hosted money planner for people whose income comes on a schedule but is never the same amount.

[What it does](#what-it-does) · [Install the app](#install-the-app) · [Run your own server](#run-your-own-server) · [How it works](#how-it-works) · [Where things are](#what-are-you-looking-for) · [Development](#development) · [Security](#security) · [Licence](#licence)

You need two things: a server of your own, and the app on your devices. There is no public server, and nobody can sign up: the person who runs the server creates the users.

## What it does

- **Shows what you can spend** until the next payout, in total and per day, and what this number is made of.
- **Looks 12 payouts ahead**, with a usual and a cautious forecast: where money will be short, and when a savings goal will be reached.
- **Does not ask you to write down every coffee.** The balance of the bank is the truth. Small differences count as everyday spending, large ones wait for your answer in a review queue.
- **Keeps a plan that changes only when you change it.** Every change has a date and a reason, and you can see what was before.
- **Saves for goals**, with savings pots, an emergency cushion and a reserve. Money counts as saved only when the transfer is really there.
- **Reads bank notifications on Android** and records the transactions by itself.
- **Imports statements** in CSV and PDF, also PDFs with a password and signed `.p7s` files.
- **Works without a connection:** you see the latest numbers and can record transactions, they are sent later.
- **Has modules you can turn on:** debts, a second currency, and shared expenses with another user of the same server.

The app speaks English, Russian and Ukrainian. You can export all your data to a file and delete your account in the app.

<p align="center">
  <img src="docs/ui/readme/feed.png" alt="The feed on a phone: 40.00 a day to spend until the next payout, a chart of the free money after 12 payouts, and the balances" width="32%">
  <img src="docs/ui/readme/plan.png" alt="The plan on a phone: the payout day, the expected income, the payments of this period and the mandatory payments" width="32%">
  <img src="docs/ui/readme/savings.png" alt="The savings on a phone: the emergency cushion and two savings pots with their progress" width="32%">
</p>

<p align="center">
  <img src="docs/ui/readme/feed-wide.png" alt="The feed in a wide window, in three columns: what you can spend and a payment to confirm, the chart and the balances, and the next three payouts" width="98%">
</p>

### What it does not do

- It does not connect to banks: no bank API, no Open Banking, no SMS.
- It reads notifications **only on Android**. On every other device you import statements or enter transactions by hand.
- It has no ready templates for banks. You make one in the app from a notification or a statement of yours, and can share it as a file.
- It does not sort your spending into categories and does not track investments.
- It does not convert currencies: the second one stays apart from the plan.

## Install the app

Take the files from the [latest release](https://github.com/Vektor-App/Vektor/releases/latest). Update the server before the apps.

| Device | How |
|---|---|
| **Android** 7.0 or newer | Download `vektor-<version>.apk` and open it on the phone. It is not in Google Play. To read bank notifications on Android 13 or newer, you first have to choose "Allow restricted settings" for Vektor in the system settings; the app shows the steps |
| **macOS** 12 or newer | Unpack `vektor-<version>-macos.zip` and move the app to Applications. It is not notarized by Apple, so macOS refuses the first start: allow it in System Settings → Privacy & Security → Open Anyway |
| **Linux**, x64 | Unpack `vektor-<version>-linux-x64.tar.gz` and start `vektor/vektor`. Needs glibc 2.38 or newer (Ubuntu 24.04, Debian 13), GTK 3 and libsecret. Without a running keyring you have to sign in again after each start |
| **Web** | Nothing to install: open the address of your server in a browser |
| **iPhone, iPad** | There is no iOS app in the releases, it has to be built by hand from the sources with Xcode. Otherwise use the web version |
| **Windows** | There is no app for Windows. Use the web version |

At the first start enter the address of your server (on the web it is already known), your login and the temporary password. The apps connect only by `https://`.

### Check the download

Each release has a file `SHA256SUMS`. Put it next to the download and run:

```sh
shasum -a 256 -c --ignore-missing SHA256SUMS
```

The APK is always signed with the same certificate. Its SHA-256 fingerprint:

    1e33dc9626cba8186e74e3c3af56b5684af4c7ff3622f64384d100bca9a19fea

Compare it before the first installation. `apksigner` is a part of the Android SDK build tools and needs Java:

```sh
apksigner verify --print-certs vektor-<version>.apk
```

Android itself refuses an update that is signed with another certificate.

`SHA256SUMS` and the server image are signed by the release workflow of this repository. With [cosign](https://github.com/sigstore/cosign) 3 you can check both:

```sh
cosign verify-blob --bundle SHA256SUMS.sigstore.json \
  --certificate-identity https://github.com/Vektor-App/Vektor/.github/workflows/release.yml@refs/tags/v1.0.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com SHA256SUMS
```

```sh
cosign verify \
  --certificate-identity https://github.com/Vektor-App/Vektor/.github/workflows/release.yml@refs/tags/v1.0.0 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  ghcr.io/vektor-app/vektor-server@sha256:9af8c7755b49a8181288bc6572ff92cd46f0dfa4c46c072513ab424551c51878
```

## Run your own server

You need:

- a Linux machine with an **x86-64** processor and Docker (there is no image for ARM);
- a domain name that leads to this machine;
- a **reverse proxy of your own with TLS**. Vektor speaks only plain HTTP, and the apps connect only by `https://` with a certificate that the system trusts, for example one of Let's Encrypt. A self-signed certificate does not work.

The steps below set up a server with its own PostgreSQL 17. Run the commands one after another in the same terminal. Do steps 1 to 3 only once: the database keeps the password of its first start. If you repeat them, keep the old `db.env` and `server.env`, or first remove the container and the volume `vektor-db`, which deletes all data.

**1. Make a folder for the settings, a network and a password.**

```sh
mkdir -m 700 vektor && cd vektor
```

```sh
docker network create vektor
```

```sh
password="$(openssl rand -hex 24)"
```

**2. Write the settings.** They hold the password of the database, so keep the folder private.

```sh
cat > db.env <<EOF
POSTGRES_USER=vektor
POSTGRES_PASSWORD=$password
EOF
```

```sh
cat > server.env <<EOF
DATABASE_URL=postgres://vektor:$password@vektor-db:5432/vektor?sslmode=disable
VEKTOR_HTTP_PORT=8080
VEKTOR_TRUSTED_PROXY=$(docker network inspect vektor --format '{{(index .IPAM.Config 0).Gateway}}')
EOF
```

The user `vektor` is a superuser of this PostgreSQL. That is fine for a container that only Vektor uses; on a shared PostgreSQL take a role without these rights, as in [`docs/deploy.md` §7](docs/deploy.md#7-secrets-and-identities).

**3. Start the database.**

```sh
docker run -d --name vektor-db --network vektor --restart unless-stopped \
  --env-file db.env -v vektor-db:/var/lib/postgresql/data postgres:17
```

**4. Start the server.** This is the image of v1.0.0. The digest of every version is in the text of its [release](https://github.com/Vektor-App/Vektor/releases).

```sh
docker run -d --name vektor --network vektor --restart unless-stopped --init \
  --env-file server.env -p 127.0.0.1:8080:8080 --entrypoint /app/bin/server \
  ghcr.io/vektor-app/vektor-server@sha256:9af8c7755b49a8181288bc6572ff92cd46f0dfa4c46c072513ab424551c51878
```

`--entrypoint` is necessary: without it the image asks an [Infisical](https://infisical.com) server for its secrets and does not start.

**5. Check it.** The server creates its tables at the first start, this can take some seconds.

```sh
curl http://127.0.0.1:8080/health
```

The answer is `{"status":"up"}`. An empty reply means that the server is not ready yet: wait and ask again. If that does not help, look at `docker logs vektor`.

**6. Create the first user.** A login has no spaces, and upper and lower case differ. Choose one that is hard to guess: whoever knows it can lock its sign-in for 15 minutes with wrong passwords.

```sh
docker exec vektor /app/bin/admin create-user <login>
```

The command prints a temporary password once. It is valid for 72 hours, and the app asks for a new one at the first sign-in.

**7. Put your proxy in front.** Use your own domain instead of `vektor.example.org`. With [Caddy](https://caddyserver.com) on the same machine, this is the whole `Caddyfile`; Caddy gets the certificate by itself:

```
vektor.example.org {
  reverse_proxy 127.0.0.1:8080
}
```

The standard Caddy does not limit the number of requests to `/v1/auth/*`.

A proxy that runs in Docker itself cannot reach `127.0.0.1:8080`. Connect it to the network `vektor`, let it pass the requests to `http://vektor:8080`, and set `VEKTOR_TRUSTED_PROXY` in `server.env` to its address in this network. Then replace the container of the server, as in [Backup and update](#backup-and-update).

With another proxy:

- pass all paths to `http://127.0.0.1:8080`: the server also serves the web version;
- wait at least 60 seconds for an answer (the apps keep a request open for up to 25 seconds) and allow bodies of 16 MB (imports);
- set `X-Forwarded-For` to the address of the client instead of adding to what the client has sent;
- limit the number of requests to `/v1/auth/login`, `/v1/auth/password` and `/v1/me` per address, if the proxy can do it.

An nginx setup with all limits is described in [`docs/deploy.md` §4](docs/deploy.md#4-reverse-proxy).

**8. Sign in.** Open `https://vektor.example.org` in a browser, or enter this address in the app.

### Settings

All settings are environment variables. [`server/.env.example`](server/.env.example) lists them.

| Variable | What it is |
|---|---|
| `DATABASE_URL` | The address of PostgreSQL with the user and the password. Always end it with an explicit `sslmode`: `disable` for a database on the same machine, `verify-full` for one that is reached over a network. The user must own the database, because the server creates and updates its tables itself |
| `VEKTOR_HTTP_PORT` | The port of the server, 8080 by default |
| `VEKTOR_TRUSTED_PROXY` | One IP address: that of your proxy, as the server sees it. Only from there the server believes `X-Forwarded-For`, which it writes to the sign-in log. In the steps above it is the gateway of the Docker network |

`TEST_DATABASE_URL` in the same file is only for the tests.

### Users

```sh
docker exec vektor /app/bin/admin list-users
```

```sh
docker exec vektor /app/bin/admin reset-password <login>
```

These commands never show financial data. `docs/` calls them `vektor-admin`: this is the wrapper that gets the database address from Infisical, so it does not work in the setup above.

### Backup and update

Save the database every day, and keep the files on another machine:

```sh
docker exec vektor-db pg_dump -U vektor -Fc vektor > "vektor-$(date +%F).dump"
```

To restore a dump, stop the server, put the old database aside and fill a new one:

```sh
docker stop vektor
docker exec vektor-db psql -U vektor -d postgres -c 'alter database vektor rename to vektor_old'
docker exec vektor-db createdb -U vektor vektor
docker exec -i vektor-db pg_restore -U vektor -d vektor --exit-on-error < vektor-2027-01-31.dump
```

If `createdb` or `pg_restore` fails, do not start the server yet. Go back to the old database, then start it:

```sh
docker exec vektor-db dropdb -U vektor --if-exists vektor
docker exec vektor-db psql -U vektor -d postgres -c 'alter database vektor_old rename to vektor'
docker start vektor
```

If all went well, end all sessions, otherwise the devices miss changes, and start the server:

```sh
docker exec vektor-db psql -U vektor -c "update sessions set ended_at = now(), end_reason = 'terminated' where ended_at is null"
docker start vektor
```

Everybody signs in again, with the password from the time of the dump. Records that were not sent before are lost. When all is well, remove the old database: `docker exec vektor-db dropdb -U vektor vektor_old`. What else to think of, for example deleted accounts that come back: [`docs/deploy.md` §8](docs/deploy.md#8-backup-and-restore).

To update, read the text of the new release, make a backup, and start the new image in place of the old one. Do this in the folder `vektor`, where `server.env` is:

```sh
docker stop vektor && docker rm vektor
```

Then run the command of step 4 with the new digest. The server updates the tables at its start. Run only one server on a database. Going back is possible by one release only, and not always: the text of the release says when it is not.

## How it works

![Logical diagram: the app on the device of the user, the server with PostgreSQL](docs/diagrams/Logical.png)

The server calculates every number and keeps the data of each user in PostgreSQL. The app has a copy, so it can show the data without a connection, and a queue of records that are not sent yet; until the server answers, it adds them to the last known numbers by itself. Everything that changes data goes to the server as a command with its own id, so a record that is sent twice counts once. Bank notifications and statement files are read on the device: only the amounts, dates and shops found in them go to the server, never the original text or the file. The arrow "icon of the app" is not part of v1.0.0. The boxes and arrows are explained in [`docs/design.md` §3](docs/design.md#logical-diagram).

The app is written in Flutter and the server in Dart; both use the same packages for commands, money and dates.

## Folders

```
app/                        the app for all platforms (Flutter)
  lib/src/ui/               screens
  lib/src/local/            the copy of the data on the device, session, settings
  lib/src/capture/          bank notifications (Android)
  lib/src/parse/            reading notifications and statements with templates
  lib/src/import/           opening statement files: PDF, attachments, .p7s
  lib/l10n/                 texts in English, Russian and Ukrainian
  android/, ios/, linux/, macos/, web/
  test/, integration_test/
server/
  bin/                      server.dart (HTTP), admin.dart (console commands)
  lib/src/http/             routes, headers, the web version
  lib/src/auth/             sign-in, sessions, passwords
  lib/src/commands/         everything that changes data
  lib/src/ledger/           recording transactions: transfers, duplicates, differences
  lib/src/engine/           the calculations: balances, "can spend", forecast, savings
  lib/src/store/            SQL, migrations, change log
  lib/src/export/           export of all data of a user
  lib/src/admin/            the console commands
  migrations/               the tables, one SQL file per change
  image/                    scripts of the Docker image
packages/vektor_core/       shared by the app and the server: money, commands, plan, templates
packages/vektor_sync/       the exchange between the app and the server
tool/                       checks and scripts for development and CI
docs/                       what it must do, how it is built, how it is deployed
.github/workflows/          CI and releases
```

## What are you looking for

| What | Where |
|---|---|
| How a function has to work | [`docs/spec.md`](docs/spec.md): use cases in §3, exact conditions in §8 |
| Why it was made at all, and what was left out | [`docs/idea.md`](docs/idea.md) |
| Why it is built this way | [`docs/design.md` §11](docs/design.md#11-decisions) |
| How the parts fit together | [`docs/design.md`](docs/design.md): components in §3, class diagrams in §4.7, modules in §10 |
| The API and the commands | [`docs/design.md` §4](docs/design.md#4-contracts); code in [`server/lib/src/http/`](server/lib/src/http/) and [`packages/vektor_core/lib/src/commands/`](packages/vektor_core/lib/src/commands/) |
| The tables | [`docs/design.md` §5](docs/design.md#5-data-postgresql), [`server/migrations/`](server/migrations/) |
| A calculation | [`server/lib/src/engine/`](server/lib/src/engine/): "can spend" in `can_spend_calculator.dart`, the forecast in `forecaster.dart`; its tests in [`server/test/engine/`](server/test/engine/) |
| A screen | [`app/lib/src/ui/`](app/lib/src/ui/), a folder for each topic; the list of screens in [`docs/ui.md`](docs/ui.md#screens), pictures in [`docs/ui/screens/`](docs/ui/screens/) |
| A text in the app | [`app/lib/l10n/`](app/lib/l10n/), the `.arb` files |
| Colours, sizes, components | [`docs/ui/tokens.json`](docs/ui/tokens.json), [`docs/ui.md`](docs/ui.md), [`app/lib/src/ui/theme.dart`](app/lib/src/ui/theme.dart) |
| A bank template | Made in the app, not in the code. How it works: [`docs/spec.md` UC-17](docs/spec.md#uc-17-parsing-templates); the format: [`packages/vektor_core/lib/src/template/`](packages/vektor_core/lib/src/template/); how a template is made from an example: [`app/lib/src/parse/`](app/lib/src/parse/) |
| Reading notifications on Android | [`app/android/app/src/main/kotlin/app/vektor/`](app/android/app/src/main/kotlin/app/vektor/), then [`app/lib/src/capture/`](app/lib/src/capture/) |
| Deploy, rollback, backup, releases | [`docs/deploy.md`](docs/deploy.md): how the server of the author runs |
| Which test proves what | [`docs/design.md` §13](docs/design.md#13-scenarios-tests); the steps of each scenario in [`docs/scenarios.json`](docs/scenarios.json) |
| What is done and what is next | [`docs/plan/STATE.md`](docs/plan/STATE.md); the steps in [`docs/plan/implementation.md`](docs/plan/implementation.md) |
| How a diagram is changed | [`docs/diagrams/README.md`](docs/diagrams/README.md) |

The documents also describe things that are not in a release yet. `docs/plan/STATE.md` says which phases are done.

## Development

You need Flutter 3.50.0 with the Dart that comes with it, Docker for the database, and the tools of the platform you build for (Xcode or Android Studio). Commands start in the root of the repository. To build for Linux, install these packages (Debian, Ubuntu):

```sh
sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev libsecret-1-dev
```

**Run it.** A database for development and one for the tests:

```sh
dart pub get
docker run -d --name vektor-dev-db -p 127.0.0.1:5433:5432 \
  -e POSTGRES_HOST_AUTH_METHOD=trust -e POSTGRES_DB=vektor_test postgres:17
until docker exec vektor-dev-db pg_isready -h 127.0.0.1 -U postgres; do sleep 1; done
docker exec vektor-dev-db createdb -U postgres vektor_dev
```

The server, without the web version:

```sh
export DATABASE_URL='postgres://postgres@127.0.0.1:5433/vektor_dev?sslmode=disable'
dart run server/bin/server.dart
```

In another terminal a user and the app (`-d linux` on Linux). A debug build accepts the address `http://localhost:8080`:

```sh
export DATABASE_URL='postgres://postgres@127.0.0.1:5433/vektor_dev?sslmode=disable'
dart run server/bin/admin.dart create-user <login>
cd app && flutter run -d macos
```

**Check it**

```sh
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run tool/code_rules.dart
tool/check_l10n.sh
```

With [lefthook](https://github.com/evilmartians/lefthook), `lefthook install` runs these and the unit tests of what you changed before every commit.

**Test it.** The name of the database must end with `_test`: the tests empty it.

```sh
export TEST_DATABASE_URL='postgres://postgres@127.0.0.1:5433/vektor_test?sslmode=disable'
(cd packages/vektor_core && dart test)
(cd packages/vektor_sync && dart test)
(cd server && dart test)
(cd app && flutter test --exclude-tags harness,golden test)
(cd app && ../tool/with_server.sh flutter test --tags harness test/integration)
(cd app && ../tool/with_server.sh flutter test integration_test/desktop -d linux)
```

The names of the tests begin with the scenario they prove (`S-n`, see [`docs/scenarios.json`](docs/scenarios.json)). The web and Android tests need more tools; [`ci.yml`](.github/workflows/ci.yml) has their commands. It runs everything on each pull request.

**Release it.** The maintainer pushes a tag like `v1.2.3` on a commit of `master` whose CI is green. [`release.yml`](.github/workflows/release.yml) then builds the server image, the APK, the Linux and the macOS app, signs the image, the APK and the checksums, and publishes them. The iOS app is not a part of it. Details: [`docs/deploy.md` §5](docs/deploy.md#5-ci-and-releases-github).

## Security

- The server trusts no app: every request is checked there, and each user reaches only their own data. The one exception is a ledger of shared expenses, which its two users see.
- Passwords are stored as argon2id hashes and have at least 10 characters. After 5 wrong ones in a row the sign-in of this login is locked for 15 minutes.
- You see your signed-in devices in the app and can end any session. Signing out deletes the data from the device.
- The original text of a notification, statement files and their passwords never leave the device.
- The data on the server is not encrypted by Vektor: whoever has access to the database or to a backup can read it. The copy on a device is protected only by the system of the device.

Threats, measures, their tests and the accepted risks: [`docs/design.md` §12](docs/design.md#12-security).

## Licence

Copyright (C) 2026–2027 Gosyav. Vektor is free software under the [GNU Affero General Public License, version 3 only](LICENSE) (AGPL-3.0-only). It comes without any warranty. If you change it and let others use it over a network, you have to offer them your source code.

Parts made by others keep their own licences: the fonts ([`app/assets/fonts/OFL.txt`](app/assets/fonts/OFL.txt), [`app/web/fonts/OFL.txt`](app/web/fonts/OFL.txt)), PDFium ([`app/assets/licenses/pdfium.txt`](app/assets/licenses/pdfium.txt)), `app/web/drift_worker.js` from drift ([MIT](https://github.com/simolus3/drift/blob/drift-2.36.0/LICENSE)) and `app/web/sqlite3.wasm` from sqlite3.dart ([MIT](https://github.com/simolus3/sqlite3.dart/blob/sqlite3-3.9.3/sqlite3/LICENSE); SQLite itself is in the [public domain](https://www.sqlite.org/copyright.html)).
