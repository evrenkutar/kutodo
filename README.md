<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="priv/static/kutodo-horizontal-dark.svg">
    <img src="priv/static/kutodo-horizontal-light.svg" alt="KuToDo" width="360">
  </picture>
</h1>

KuToDo is a self-hosted task manager for the web, iPhone and iPad. Share lists, assign tasks and edit notes offline. Sync when you reconnect. Members see the same stars and relative order for lists and tasks they share.

A checklist icon beside a task title means it has subtasks. Open the task, then use a subtask’s checkbox to mark it done or its calendar icon to set a deadline.

[User guide](docs/user-guide.md) · [Self-host with Docker](#docker) · [Build for iOS](#native-iphone-and-ipad-app) · [Develop locally](#local-development) · [Mobile API](MOBILE_API.md)

## Use KuToDo

Open [kutodo.app](https://kutodo.app/) or your own server. Sign in with an account from the operator, then open each list you want to use offline. Public registration is disabled.

- On the web, drag a task by its ⠿ handle or focus it and press ↑ or ↓. Reorder within the same page, completion status and star group. Offline changes apply to everyone after sync.
- [Share lists and manage access](docs/user-guide.md#lists-and-sharing). Everyone on a shared list is an admin.
- [Set due dates, optional times and private iOS reminders](docs/user-guide.md#due-dates-and-reminders).
- [Work offline and resolve sync conflicts](docs/user-guide.md#offline-use).
- [Enable on-device shopping forecasts](docs/user-guide.md#shopping-forecasts-on-ios).
- [Import Microsoft To Do lists](docs/user-guide.md#import-microsoft-to-do-lists) in batches of up to 50 files (20 MB total, 5 MB of selected fields).

### Upgrading from personal stars and ordering

Back up SQLite before upgrading. Any existing star becomes visible to all members. For each item, the migration prefers the list creator’s saved position, then the saved position from the lowest account ID. Rolling back copies the shared settings to current members. Restore the backup to recover individual preferences.

## Docker

With Docker Engine and Compose installed, run from the project directory:

```sh
docker volume create kutodo_tasks
docker compose up --build
```

Open [localhost:4000](http://localhost:4000). By default the server listens on the host’s loopback interface. SQLite data and the signing key live in the `kutodo_tasks` volume. Keep it across rebuilds.

For a fresh database, provision accounts on the server with `KuToDo.Accounts.register(username, password)`. Use 3 to 32 letters, numbers or underscores for the username and 12 to 128 characters for the password.

### Before inviting users

Use HTTPS, including on your LAN. Follow the [deployment guide](docs/deployment.md) to configure networking, backups and the public operator, contact and service details. Verify `/privacy` and `/terms` before sharing access.

## Native iPhone and iPad app

Open [ios/KuToDo.xcodeproj](ios/KuToDo.xcodeproj) in Xcode 27.1 on a Mac. Select **KuToDo**, choose an iOS 27 or later simulator and press **Run**. For a physical device, select your team in **Signing & Capabilities** and use a bundle identifier registered to your team.

Sign in with an existing account at `https://kutodo.app` or enter your server’s HTTPS origin. To use the web app instead, [add KuToDo to your Home Screen](docs/user-guide.md#sign-in).

Run `swift test --package-path ios` with Swift 6.4 or later for core tests. With server dependencies and assets installed, run `MIX_ENV=prod mix run --no-start ios/integration.exs` for a Swift client round trip against a temporary SQLite database and a loopback server.

## Local development

The web app uses Elixir, Phoenix, Hologram, Tailwind CSS and SQLite. Install Elixir 1.19.7, Erlang/OTP 28.5.0.9, Make and a C compiler. On Linux, install `inotify-tools` for live reload.

```sh
mix local.hex --force
mix local.rebar --force
mix deps.get
mix tailwind kutodo
mix holo
```

Open http://localhost:4000. To change the local database path from `data/kutodo.db`, set `DATABASE_PATH`. Edit `assets/css/app.css` and the Hologram templates in `lib/ku_to_do_web` to customize the UI. Tailwind runs in watch mode during development.

## Checks

```sh
mix format --check-formatted
mix test --warnings-as-errors
MIX_ENV=prod mix assets.deploy
MIX_ENV=prod mix compile --warnings-as-errors
MIX_ENV=prod mix release --overwrite
```

## Project information

[Security](SECURITY.md) · [License](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md) · [Contributing](CONTRIBUTING.md)
