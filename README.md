# KuToDo

A multiuser to-do app built with Elixir, Phoenix, Hologram, Tailwind CSS and SQLite.

## Due dates

On the web or in the iOS app, open a task and choose **Due date** to set, change or clear its date. You can also set dates for individual subtasks. Dates are shared with list members and can be edited offline. An unfinished item shows **Overdue** starting the day after its due date in your local time zone.

On iOS, turn on **Remind me** in **Due date**, choose a local time and tap **Save**. Allow notifications when prompted. Expand the notification and choose **Snooze 10 minutes** to get another alert without changing the due date. Reminders work offline and are private to your account on this device. When a shared date changes, the reminder follows it after sync. Completing the item, clearing its date or signing out cancels the reminder.

## Native iPhone and iPad app

Open [ios/KuToDo.xcodeproj](ios/KuToDo.xcodeproj) in Xcode 27.1 on a Mac. Select **KuToDo**, choose an iOS 27 or later simulator and press **Run**. For a physical device, select your team in **Signing & Capabilities** and use a bundle identifier registered to your team.

Sign in with an existing account on `https://kutodo.app`, or enter the HTTPS origin of your deployment of the [mobile API](MOBILE_API.md). Open a list online to cache it. Tap a task to edit its note, assign it, manage subtasks, move it or clone it. Tap the up and down arrows to edit lists. Drag a handle to reorder a list within its group, or tap a star to add or remove a favourite. Tap the checkmark to finish. You can also swipe left on a list to star or unstar it. Pull down to refresh. Tap your avatar for appearance, picture and sign-out options.

In **List settings**, turn on **Shopping list** to reveal **Track shopping habits**. Enable tracking separately to see forecasts. Turning off **Shopping list** also turns off tracking and hides the option. Both settings are personal to your account on this device.

Check off purchases as you shop. Items and subtasks completed by any list member on the same local day count as one trip. After eight shopping days, see the estimated next trip above your tasks. Apple Create ML Components fits a model on device using the last 52 shopping days, trip spacing, basket size and time from adding items to checking them off. Reopening or clearing completed items removes those purchases from the estimate. Older items without timestamps are skipped.

You can edit cached tasks and reorder lists offline. KuToDo stores the session in Keychain and saves snapshots and pending edits separately per server and user on the device. Reopen the app online to sync, signing in to the same account if prompted. Shared content may be visible offline until the next access check. Copy any rejected note text from **Review sync issues** before dismissing it. Finish syncing and resolve issues before signing out. Use the web app for Microsoft To Do imports.

Run `swift test --package-path ios` with Swift 6.4 or later for the portable core tests. With the server dependencies and assets installed, run `MIX_ENV=prod mix run --no-start ios/integration.exs` for the Swift client round trip against a temporary SQLite database and a loopback server.

## Install the web app on iPhone

1. Open [kutodo.app](https://kutodo.app/) in Safari and tap **Share**. Depending on your toolbar, open the page menu first.
2. Tap **Add to Home Screen**. If it's missing, scroll down to **Edit Actions** and add it.
3. Turn on **Open as Web App** if shown, then tap **Add**.
4. Open **KuToDo** from your Home Screen and sign in online. Open each list you want to use offline.

## Offline use and sync

Use HTTPS or localhost for offline launch. After the first online visit, you can reopen KuToDo offline during your session and switch between previously opened lists. Add, check, assign, star or delete tasks, edit notes and manage subtasks without waiting for a server response. Go online to manage lists, sharing, imports, your profile or sign-in.

While offline, check the number of pending edits above the list. Reconnect with KuToDo open, or reopen it online to sync. If your session expired, sign in with the same account. The server checks list access for every edit and recognizes retries. If a shared note changed elsewhere, copy your version from the sync warning before dismissing it.

Use a trusted device. List snapshots, notes and pending edits are stored in the browser's localStorage. Shared data can be visible offline until the next access check. Wait for sync before signing out to clear cached lists. Clearing site data also deletes unsynced edits. If storage is blocked or full, keep the tab open and work online.

## Accounts and lists

1. Sign in with your existing username and password. Public registration is disabled.
2. Open the left menu to switch lists or enter a name and select **+ New list**. New lists are private. Use the button beside KuToDo to show or hide the menu.
3. Select the gear beside the list name to open **List settings**. To rename the list, edit its name and select **Rename**.
4. To share the list, enter another registered username and select **Share**. Everyone on a shared list is an admin. Any admin can change settings, invite people, remove anyone else (including the creator), clean up tasks or delete the list. Select **Remove access** beside a name to revoke access. Select **Refresh** to see changes.
5. To permanently delete a list and its tasks for everyone, select **Remove list**, check the list name and select **Confirm removal**.

Drag a list onto another row to take its position. On touch screens, drag the six dots beside the list. With a keyboard, focus the list and press **Alt + Up** or **Alt + Down**. Sort starred lists at the top and other lists below them. Your order is personal and syncs when you reconnect.

On mobile, scroll to the top of the list and pull down until you see **Release to refresh**. Lift your finger to reload KuToDo, or slide back up to cancel.

## Organizing tasks

- Select a task title to open its card. Enter a subtask and select **+ Add**. Check or reopen subtasks directly beneath their parent in the list or in the card. To remove the task and its subtasks, select **Delete task** and confirm **Delete all**.
- Enter a note of up to 4,000 characters and select **Save note**. The saved note appears below the task title in the list. Open the task card and select **Edit** to change the note or **Delete** to remove it. Everyone on the list can read and edit the note.
- In the task card, select **Move** or **Clone**, choose another list from the dropdown and confirm. Move removes the original from this list. Clone creates an independent copy. Both include the saved note, subtasks and completion states. Assignments carry over only for members of the destination list. If offline, check the destination after syncing.
- Select **Completed** below the open tasks to hide or show finished tasks. Select **Completed subtasks** in the card to do the same for its checklist. The open count refers to top-level tasks.
- For long lists, use **First**, **Previous**, **Next** and **Last** below each section to browse 40 tasks at a time, including offline.
- Select **List settings → Clean up completed items → Delete completed items** to permanently delete checked tasks and subtasks for everyone on that list. Open subtasks of deleted parents become top-level tasks.
- Select the star beside the list heading or a task to move it to the top of your sidebar or task list. Stars are personal. Select the star again to clear it.
- Choose an icon in **List settings** or select **No icon** to clear it. Everyone with access sees the icon.
- Select your initial or photo in the header to open **Preferences**. Under **Night mode**, choose **Auto** (follow the device), **On** or **Off**. Your choice applies immediately and is saved in this browser.
- Under **Profile picture**, upload, replace or remove your photo. Choose a JPEG, PNG or WebP up to 10 MB, check the square preview and select **Save picture**. Only the 96 × 96 thumbnail is stored.
- To sign out, select your initial or photo, then **Sign out** at the bottom of the card.
- On a shared list, open the task card and choose anyone on the list under **Assign to**. Select the thumbnail beside the task star to reopen the card, then choose another member or **Unassign**. Removing a member clears their assignments on that list.

## Import Microsoft To Do lists

Open **Lists → Import lists**. Select multiple Microsoft To Do JSON files, each with one entry in `lists` containing `displayName` and `tasks`. Review the list names and select **Import**. Choose up to 50 files (5 MB total) per batch.

- Import into a new or matching private list. If only a shared list matches, you get a separate private list.
- Import open and completed tasks with checklist steps nested under their parent. Each step has its own checked state. High-importance tasks get a personal star.
- Duplicate titles are skipped within each list for tasks and within each parent for subtasks, ignoring case and extra whitespace.
- To regroup steps from the earlier flat importer, select the same files again. KuToDo matches the original sequence of titles and preserves local checkmarks. If the original sequence is incomplete or ambiguous, review any separate tasks after import.

## Docker

With Docker Engine and Compose installed, run from the project directory:

```sh
docker compose up --build
```

Open http://localhost:4000. By default, Compose publishes KuToDo on `127.0.0.1:4000`. Set `BIND_IP` to an IP address on the host and `PORT` to the host port. You can override either value independently:

```sh
BIND_IP=192.168.1.50 PORT=4100 docker compose up --build
```

The SQLite database lives in the `tasks` volume at `/app/data/kutodo.db`. Migrations run at startup.

To run directly with Docker:

```sh
docker build -t kutodo .
docker run --rm -p 127.0.0.1:4000:4000 -v kutodo_tasks:/app/data kutodo
```

Keep the `tasks` volume across rebuilds and restarts so users stay signed in for up to 14 days from login. KuToDo saves a private signing key beside the database (`/app/data/kutodo.db.secret_key_base` in Docker). Back up both files securely. If you set `SECRET_KEY_BASE`, KuToDo uses that value instead. Keep it consistent across deployments.

When upgrading from a version that generated a temporary key at boot, users may need to sign in once after the upgrade.

Use a single instance per database. Passwords are hashed with Argon2id. Use HTTPS before allowing non-local access.

For a fresh database, provision accounts on the server with `KuToDo.Accounts.register(username, password)`. Use 3 to 32 letters, numbers or underscores for the username and 12 to 128 characters for the password.

### Before inviting users

Serve production builds over HTTPS, including on your LAN. Production session cookies require a secure connection. Set the public `KUTODO_OPERATOR`, `KUTODO_CONTACT` and `KUTODO_SERVICE_DETAILS` environment values before deployment. Include effective dates, providers, processing locations, safeguards, legal bases, retention and complaint channels in the details. Review `/privacy` and `/terms` while signed out and from iOS Preferences. On iOS these links use the selected server. The default pages describe software behavior, not a reviewed policy for your jurisdiction.

For hosted deployments, use `docker compose -f compose.yaml -f compose.hosted.yaml config --quiet` before rollout and include the same two files when starting the service. With the approved public fields exported and curl installed, run `MIX_ENV=test mix run --no-start scripts/check_notices.exs --origin https://your-host.example` from the matching checkout to verify both pages and the shipped licence files.

For the invite-only KuToDo installation, follow the [Luxembourg and Turkey review](docs/compliance/invited-service.md) and adapt the [public notice settings](docs/compliance/invited.env.example) in the deployment environment. For other installations, supply your own operator and service details.

Follow the [release checklist](docs/compliance/release-checklist.md), [account request procedure](docs/compliance/retention-policy.md), [security guide](SECURITY.md) and [third-party notices](THIRD_PARTY_NOTICES.md).

## Local development

Use Elixir 1.19.7, Erlang/OTP 28.5.0.9, Make and a C compiler. On Linux, install `inotify-tools` for live reload.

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
