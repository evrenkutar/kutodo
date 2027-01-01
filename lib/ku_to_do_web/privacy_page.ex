defmodule KuToDoWeb.PrivacyPage do
  use Hologram.Page

  route "/privacy"
  layout KuToDoWeb.LegalLayout, title: "Privacy and contact"

  def template do
    ~HOLO"""
    <h2 class="font-bold">On your chosen server</h2>
    <p>The operator provisions accounts. When you sign in, the server checks your username and password against a stored password hash. It uses session records to keep you signed in for up to 14 days. The browser uses a signed cookie. The iOS app stores its session in Keychain.</p>
    <p>The operator and its infrastructure providers may have access to stored content, backups and connection information such as IP address, request time and browser type. Ask the operator about providers, countries, logs, diagnostics and backup schedules before entering sensitive information.</p>
    <h2 class="font-bold">Lists and other people</h2>
    <p>The server stores lists, tasks, subtasks, notes, assignments, priorities, due dates, creation and completion times, memberships and sync records to save and synchronize your work. Members share stars and ordering for lists and tasks. They can see each other's usernames and profile thumbnails, read and change shared content, invite or remove people and delete the list for everyone.</p>
    <p>Web imports send selected list, task and checklist fields from your Microsoft To Do files to this server. You can remove your picture in Preferences. Accounts and content have no automatic expiry in the app. Delete items you no longer need. Deleting content from the live service does not erase independent copies or existing backups.</p>
    <h2 class="font-bold">On your device</h2>
    <p>Your browser or app saves preferences, list snapshots including notes, queued edits and sync issues. The browser also caches app files. Previously downloaded shared data can still be read offline after access is revoked, until the device reconnects and checks access. Unsynced text can survive as a conflict for review. Finish syncing and sign out on each device. Clearing local data first can lose edits.</p>
    <p>Optional iOS reminders may show task details on the lock screen. If you enable shopping tracking, the device estimates your next trip from up to 52 shopping days using everyone's completed items, timing and basket size. The estimate can be wrong. Turn it off in List settings. Turning it off does not delete shared tasks or timestamps.</p>
    <h2 class="font-bold">Requests</h2>
    <p>Contact the operator privately for access, a copy, correction, objection, restriction, account closure or deletion. Identify your username and server, never your password. The operator may need to verify your identity and consider other members' rights. You can raise concerns with your local data protection authority where applicable.</p>
    <p>On account deletion, private lists are deleted. Shared lists must first pass to another member or be resolved with the group. Shared text may persist. The server keeps a hash of the retired username indefinitely to prevent another account inheriting offline edits.</p>
    """
  end
end
