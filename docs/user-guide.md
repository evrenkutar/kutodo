# Using KuToDo

[Back to the README](../README.md) · [Lists](#lists-and-sharing) · [Tasks](#tasks) · [Offline use](#offline-use) · [Shopping](#shopping-forecasts-on-ios) · [Imports](#import-microsoft-to-do-lists)

## Sign in

Use the account provided by your server operator. Public registration is disabled.

- **Web:** Open [kutodo.app](https://kutodo.app/) or your own server in a browser.
- **iPhone Home Screen:** Open the site in Safari. Tap **Share** (or open the page menu first), then **Add to Home Screen**. If needed, enable it under **Edit Actions**. Turn on **Open as Web App** if shown, tap **Add**, then open KuToDo and sign in online.
- **Native iPhone and iPad app:** [Build the app in Xcode](../README.md#native-iphone-and-ipad-app). Sign in at `https://kutodo.app` or enter the HTTPS origin of your own [mobile API](../MOBILE_API.md).

## Lists and sharing

On the web, use the button beside KuToDo to open the sidebar. Select a list to switch to it, or enter a name and select **+ New list**. New lists are private.

- **Organize:** Star a list to pin it above unstarred lists. Drag a row onto another row to take its position within the group. On touch screens, drag the six dots. With a keyboard, focus a list and press **Alt + Up** or **Alt + Down**. List and task stars and ordering sync across members. Each person sees only lists they belong to.
- **On iOS:** Tap the up and down arrows to edit lists. Drag a handle to reorder, or tap a star or swipe left to change favourites.
- **Rename or change icons:** Open **List settings** with the gear beside the list name. Edit the name and select **Rename**. Pick an icon or select **No icon**. Everyone sees these changes.
- **Share:** In **List settings**, enter a registered username and select **Share**. Every member is an admin, including people you invite. Any member can invite others, change settings, clean up tasks, remove anyone else (including the creator) or delete the list for everyone.
- **Revoke access:** Select **Remove access** beside a member. Their assignments on this list are cleared. Select **Refresh** to see changes. On mobile, pull down from the top until **Release to refresh** appears, then release. Slide back up to cancel.
- **Delete for everyone:** Select **Remove list**, check the name and select **Confirm removal**. This permanently deletes the list and its tasks.

## Tasks

Select a task title to open its card. On iOS, tap the checkmark to finish a task.

- **Subtasks:** A checklist icon marks tasks with subtasks. Open the task to check or reopen steps. To add a step, enter a title and select **+ Add**. To delete a task and its subtasks, select **Delete task** and confirm **Delete all**.
- **Notes:** Enter up to 4,000 characters and select **Save note**. The note appears under the title. Open the card to **Edit** or **Delete** it. Everyone on the list can read and edit notes.
- **Assignments:** On shared lists, choose a member under **Assign to**. Select the thumbnail beside the task star to reopen the card and reassign or **Unassign**.
- **Stars and order:** Select a task’s star to pin it for everyone on the list. Select it again to clear it. On the web, drag the ⠿ handle or focus it and press ↑ or ↓ to reorder tasks on the same page within a completion and star group.
- **Move or clone:** Choose **Move** or **Clone**, select another list and confirm. Moving removes the original. Cloning makes an independent copy. Both include saved notes, subtasks and completion states. Assignments carry over only for members of the destination list. If offline, check the destination after syncing.

### Due dates and reminders

Open a task or subtask and choose **Due date**, then optionally set a time. You can clear the time alone or clear both by removing the date, even offline. Everyone sees the same clock time in their own time zone. Unfinished items show **Overdue** after the selected minute, or the following day if you set only a date.

On iOS, turn on **Remind me** under **Due date**, choose a local time and tap **Save**. Allow notifications when prompted. Expand a notification and choose **Snooze 10 minutes** to get another alert without changing the date.

Reminders work offline and are private to your account on this device. A shared date change updates the reminder after sync. Completing the item, clearing its date or signing out cancels the reminder.

### Completed items

Select **Completed** below open tasks or **Completed subtasks** in a card to show or hide finished items. The open count covers top-level tasks only. On the web, use **First**, **Previous**, **Next** and **Last** to browse 40 tasks per section at a time, even offline.

To permanently delete checked tasks and subtasks for everyone, select **List settings → Clean up completed items → Delete completed items**. Open subtasks of deleted parents become top-level tasks.

## Offline use

Sign in online and open each list you want to use offline. On the web, use HTTPS or localhost. During your session you can reopen KuToDo, switch between cached lists, add or delete tasks, check items, assign or star tasks, edit notes and manage subtasks. On iOS you can also reorder lists offline. Go online for sharing, imports, profile changes, sign-in and web list administration.

1. On the web, check the pending edit count above the list. If browser storage is blocked or full, keep the tab open and work online.
2. Reconnect with KuToDo open or reopen it online. If prompted, sign in to the same account. The server checks access for each edit and recognizes retries.
3. If another member changed a note, copy your rejected text before dismissing the web sync warning or **Review sync issues** on iOS.

**Use a trusted device.** Shared content may be readable offline until the next access check. The browser stores snapshots, notes and pending edits in localStorage. The native app stores the session in Keychain and separates snapshots and edits by server and account. Finish syncing and resolve issues before signing out to clear cached lists. Clearing local data first can lose unsynced edits.

## Preferences and sign-out

Select your initial or photo in the header to open **Preferences**. On iOS, tap your avatar for appearance, picture and sign-out options.

- **Night mode:** Choose **Auto** to follow the device, **On** or **Off**. The change applies immediately and is saved in this browser.
- **Profile picture:** Upload, replace or remove your photo. Choose a JPEG, PNG or WebP up to 10 MB, check the square preview and select **Save picture**. Only the 96 × 96 thumbnail is stored.
- **Sign out:** Select **Sign out** at the bottom of the card after syncing.

## Shopping forecasts on iOS

In **List settings**, turn on **Shopping list**, then enable **Track shopping habits** separately. Both settings are personal to your account on this device. Turning off **Shopping list** also disables tracking and hides the option.

Check off purchases as you shop. Items and subtasks completed by any member on the same local day count as one trip. After eight shopping days, look above the tasks for an estimated next trip.

KuToDo uses Apple Create ML Components on device to estimate the next trip from the last 52 shopping days, trip spacing, basket size and time between adding and checking off items. Reopening or clearing completed items removes those purchases from the estimate. Older items without timestamps are skipped.

## Import Microsoft To Do lists

On the web, open **Lists → Import lists**. Select up to 50 Microsoft To Do JSON files (20 MB total). Each file should have one entry in `lists` containing `displayName` and `tasks`. Review the names and select **Import**. If the selected fields exceed 5 MB, import fewer files at a time. Task and step titles can be up to 255 characters.

- Imports go to a new or matching private list. If only a shared list matches, you get a separate private list.
- Open and completed tasks keep their checklist steps, each with its own checked state. High-importance tasks get a star.
- Duplicate titles are skipped within each list for tasks and within each parent for subtasks, ignoring case and extra whitespace.
- To regroup steps from the earlier flat importer, select the same files again. KuToDo matches the original title sequence and preserves local checkmarks. If the sequence is incomplete or ambiguous, review separate tasks after import.
