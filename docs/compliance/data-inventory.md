# Processing inventory

Browser or native client → chosen server over HTTPS → SQLite → authorized members' devices. Separately, infrastructure may receive request metadata and database backups. A self-hosted server is its own trust boundary. See [retention](retention-policy.md) and [permissions](authorization-matrix.md).

| Source and data | Purpose, store and recipients |
|---|---|
| Provisioning and sign-in | Normalized username, Argon2id password hash, session digest, account ID and expiry in SQLite for authentication. Sign-in counts in process memory for abuse control. Signed browser cookie or iOS bearer session in Keychain. |
| Profile | User-selected picture reduced to a 96×96 PNG thumbnail for identification. Server and authorized peers can see it. |
| Members | List names, icons, usernames, assignments, tasks, notes, subtasks, statuses, priorities, calendar days and timestamps in SQLite for collaboration. Free text can identify non-users or reveal sensitive information. Members share task and list stars and order. Retry receipts are per account. |
| File import | `priv/static/import.js` reads up to 50 selected JSON exports, 20 MB total, one list per file. Sends up to 5 MB of whitelisted names, titles, status, importance and checklist fields. `MicrosoftToDo` validates and merges into private lists transactionally. Source files stay with the user. No Microsoft sign-in. |
| Browser | Origin-local storage holds preferences, identity, snapshots, pending edits and conflicts. Same-origin scripts can read this data. Cache Storage holds anonymous shell and assets via `worker.js`. |
| iOS | JSON workspace in Application Support by origin and user ID. `Cache.swift` requests complete file protection and directory backup exclusion on save. Appearance in app defaults. Local reminders can expose titles on lock screens. |
| Shopping | Optional per-list device preference. The iOS estimate uses up to 52 shopping days from shared completion history, intervals and basket sizes. Shared creation/completion timestamps sync independently of the preference. No forecast field in the mobile protocol. Turning tracking off stops display, not storage of shared history. |
| Infrastructure | IP, request metadata, crash reports, logs, support tickets, backup copies and privileged access depend on the installation. Verify by inspecting actual configuration and redacted network traces. |

## Provider register and assessment

Operator to complete one private entry per host, DNS/CDN/proxy, support channel, monitoring/crash service, backup destination and app distribution channel. Record legal entity and role, data, purposes, processing and support countries, subprocessors, transfer mechanism and assessment, contract and deletion terms, security review, incident contact, review date and owner. No providers have been verified.

Before collection, assess GDPR, Turkish KVKK and local law by establishment, targeting, monitoring and actual user relationships. Decide controller and processor roles, exemption evidence, purpose-specific legal bases, necessity, sensitive data, minors, third-party notice, transfers, registration (including VERBIS), representative, DPO and impact-assessment requirements. Review cookies and device storage separately for necessity and consent. Compare actual traffic with the register, including both shopping settings and platform diagnostics. Review prediction purpose, profiling risk and AI Act scope before expansion. Publish applicable outcomes and rights channels, retaining legal analysis privately.
