# Retention and verified requests

| Record | Current behavior |
|---|---|
| Account, lists and profile | No inactivity expiry. Delete explicitly. Clear completed content only by member action. Shared content can outlive the requester. |
| Sessions | 14 days maximum validity. Expired rows cleaned on next session start. Sign-out invalidates that session. Revoke all for a lost device. |
| Sign-in counters | Fixed one-minute windows in memory, reset on process restart. |
| Sync receipts | Account lifetime to prevent duplicate offline retries, including after task deletion. |
| Retired name | Unsalted SHA-256 digest retained indefinitely to prevent username reuse with old browser queues. Treat as identifiable. Review necessity annually and before changing offline identity. |
| Devices | Until replaced, removed or cleared. Sync before sign-out. Expiry is not erasure. Conflicts can contain unsynced text. Remote deletion cannot recall independent copies. |
| Logs, backups, support and exports | Operator-managed. Before onboarding set and enforce category-specific limits, review inactivity, define holds and publish actual schedules. Suggested starting limits pending review: 14 days for access logs, 30 days for rolling backups and 7 days for protected export delivery. No automatic enforcement of these targets in KuToDo. |

## Private operator procedure

1. Accept requests at the contact on `/privacy`. Record case ID, jurisdiction, receipt time, applicable response deadline, requested action and assigned operator. Verify through the original provisioning channel or independent proof of account control. Never request passwords or tokens. Resolve a mismatch before proceeding. Record minimal verification evidence.
2. Confirm the immutable account ID and normalized username independently. The functions below are for a trusted server operator. The ID/name check guards against mistakes, not impersonation. Use a private maintenance process without console capture. Avoid returning export contents to a shell or logs.
3. For access, call `KuToDo.AccountData.export(id, username)`. Encode the successful map with `Jason.encode!/1` directly to protected storage. Review visible lists, tasks, members and Base64 profile picture for third-party rights. Check other records separately, including infrastructure logs. Deliver via an authenticated expiring channel and destroy staging copies. For correction, restriction or objection, agree scope, resolve shared records with affected members, and document action or reasoned refusal and appeal options.
4. For containment call `KuToDo.AccountData.revoke_sessions(id, username)`. This does not prevent a fresh login. Coordinate a password change or restrict service access if credentials are compromised.
5. For erasure, offer export first. Confirm private-list loss and ask the user to sync and sign out everywhere. With explicit authorization call `KuToDo.AccountData.delete(id, username, :delete_private_lists)`. On `:transfer_required`, arrange for another current member to remove the departing owner from each listed group, verify ownership and retry. Do not delete a shared list to bypass this check. Review references to the person inside surviving notes and tasks separately.
6. Verify session rejection, private data removal, surviving shared access and retired name protection. Record the minimum deletion and revocation information needed to reapply changes after a restore, separately from backups. Notify relevant processors. Tell the requester what was removed, exceptions, residual copies and backup expiry. Close and expire the case under the approved schedule.

See `test/account_data_test.exs` and [restore procedure](../../SECURITY.md). Do not roll back the retired-name migration on a live system without preserving the exclusion records.
