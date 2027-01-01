# KuToDo mobile API v1

Use the server's HTTPS origin plus `/api/v1`. Send JSON objects with `Content-Type: application/json` (maximum 1,000,000 bytes). Responses are JSON with `Cache-Control: no-store`.

## Session

1. `POST /session` with string fields `username` and `password` for an existing account. On 201, read `token` and `user`. The user object contains integer `id`, `username`, `picture` (key or empty string) and `expires` (Unix seconds). Sessions last 14 days.
2. Store the opaque token in OS secure storage. Send `Authorization: Bearer <token>` on every subsequent request. Browser cookies are ignored. `GET /session` returns `{ "user": ... }`.
3. `DELETE /session` revokes this session. Finish syncing before signing out, then remove the token and account data. Partition queues and snapshots by server and account. After a 401, sign in to the same account before replaying edits.

## Lists

| Request | Body or result |
| --- | --- |
| `GET /lists` | `lists` in shared order filtered by membership and `icons` (allowed strings) |
| `POST /lists` | Send `name` (1–60 characters). Returns 201 with integer `id`. |
| `GET /lists/{id}` | Current snapshot: `list`, `members` (usernames), `pictures` (username to picture key), `tasks`, `errors` (empty) |
| `POST /lists/{id}/actions` | Send `kind` and, where applicable, `value` as described below. |
| `DELETE /lists/{id}` | Delete the list and its tasks for everyone. |

List fields: `id`, `name`, `icon`, `owner` (username), `mine`, `shared`, `starred`. All members can administer the list. List and task stars and ordering apply to everyone with access. For `rename`, `icon`, `share` or `revoke`, supply the new name, icon string, or target username in `value`. For `toggle_star` or `clear_completed`, omit `value`. Actions and deletion return `{"ok":true}`. Refresh after online list changes. Reconcile with the current state before retrying a lost response to a list creation or action.

Tasks contain `id`, `title`, `done`, `starred`, `assignee` (username or null), `due_date` (shared calendar date in `YYYY-MM-DD` format or null), `note` and `subtasks`. Subtasks have the same fields except `subtasks`. Preserve ID types: a task or step created through sync uses its creation UUID for that account; other IDs are integers. Use the ID from the signed-in account's snapshot.

Both levels include `due_time` (`HH:mm` or null). Treat missing times as null. Compare against each viewer's local clock, without zone conversion. Unfinished items become overdue after the specified minute or at midnight after a date-only deadline.
Tasks and subtasks also include `created_at` and `done_at` (UTC Unix seconds, null for unknown historical times). Reopening clears `done_at`. Treat missing fields in old snapshots as null. For `add`, `step` and `done`, send an optional positive integer `occurred_at` in Unix seconds captured when queuing the edit. Reuse it on retry. The server uses receipt time for missing, invalid or future values and clamps completion to creation time at the earliest. Cloned and imported items use their insertion time.

## Ordered edits

`POST /lists/{id}/sync` accepts up to 50 operations per request. For example, create a task and immediately add a note:

```json
{
  "operations": [
    {"key":"042dbb4a-34c1-42e4-b8cf-5df4fb089f33","kind":"add","value":"Pack"},
    {"key":"8880b4ab-ccbe-4902-b506-5f6548abe719","kind":"note","id":"042dbb4a-34c1-42e4-b8cf-5df4fb089f33","base":"","value":"Passport"}
  ]
}
```

Generate a fresh UUID string for each `key` across all lists on the account. Persist operations before sending. Retry lost acknowledgements in order with identical keys and payloads. Each successful operation commits independently. A 200 response contains the updated list snapshot, including `errors` with `{key, message}` for each rejected edit. Later edits may have succeeded. Remove acknowledged edits, keep rejected note text for the user and compare with the current server note before submitting a new edit. Refresh `GET /lists` after reordering and the destination list after transfers.

| `kind` | `id` | `value` | `base` |
| --- | --- | --- | --- |
| `add` | omit | title (1–200 characters) | omit |
| `step` | parent task | subtask title | omit |
| `done` | task or step | boolean | omit |
| `set_due_date` | task or step | `YYYY-MM-DDTHH:mm`, `YYYY-MM-DD` to omit or remove time, or `""` to clear both | omit |
| `starred` | task | boolean | omit |
| `task_order` | top-level task | `[targetTaskId, "before"]` or `[targetTaskId, "after"]` within the same list, completion and star group | omit |
| `assign` | task | member username or empty string to unassign | omit |
| `note` | task | new text (up to 4,000 characters) | previous note text |
| `move`, `clone` | task | destination list ID | `[previousNote, [stepIds...]]` |
| `delete` | task or step | array of confirmed child IDs, `[]` if none | omit |
| `list_order` | list | `[targetListId, "before"]` or `[targetListId, "after"]` within the same star group | omit |

## Profile pictures

`PUT /profile/picture` with `rgba` containing standard Base64 of 96 × 96 raw RGBA pixels, four bytes per pixel in row order. Read `picture` from the response. `GET /pictures/{key}` returns `png` (Base64 PNG) for your own picture or a current list collaborator's. `DELETE /profile/picture` removes yours and returns an empty `picture` string.

## Errors

For unsuccessful requests read `error` and optional `message`. Statuses: 400 malformed request, 401 invalid credentials or session, 404 unavailable resource or route, 413 body too large, 415 JSON required, 422 rejected list action, list name or picture. On a list 404, remove the inaccessible snapshot and stop replaying its queue. Keep unsynced note drafts private to the account for recovery.
