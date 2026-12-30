# Authorization matrix

| Operation | Anonymous or expired | Signed in, outside list | Current member including owner |
|---|---|---|---|
| Read notices, public assets | Yes | Yes | Yes |
| Read board, members, tasks, notes, dates | No | No | Yes |
| Edit, assign to members, delete content, change settings | No | No | Yes, shared |
| Invite, revoke, delete list for everyone | No | No | Yes, all are admins |
| Move or clone | No | No | Require both memberships |
| Star, reorder sidebar | No | No | Own preferences only |
| Profile image | No | Own or shared-list peer only | Read peers, write own only |
| Create list or import | No | Own account | Own account, private import |
| Provision, account export, revoke all sessions, delete account | No | No | Operator procedure only |

The owner ID is a storage relationship. When another member removes the owner, check reassignment before account deletion. Treat list deletion as destructive even when other members have offline work. Review membership before sharing and coordinate a handoff before leaving.

## Verification

Use synthetic accounts A, B and C with distinct private lists. Share one list between A and B. Exercise both directions as owner and peer. Repeat through Hologram commands, mobile bearer requests and queued sync. Validate the database and returned boards, not just button visibility. See `test/{tasks,sync,mobile_api,web_app,account_data}_test.exs`.

1. Check C cannot read the shared board or pictures, assign a task or modify either endpoint of a transfer. Change B's star/order and check A's view.
2. Cache two lists as B. Disconnect, edit a note and queue a transfer. Revoke B from one list as A. Reload offline, reconnect, then replay after losing an acknowledgment. Verify denial, no duplicate writes, removal of inaccessible snapshots including inactive boards, and recovery of B's own unsynced text only.
3. Inspect localStorage, Cache Storage, app files, Keychain, reminders and back navigation after sign-out, expiry, account switch and server switch. Verify that a new account cannot see or submit the former user's queue. Repeat with two tabs and during in-flight sync. Record platform, build and redacted results.

A disconnected device cannot receive revocation. These device checks require a release rehearsal, not just server tests.
