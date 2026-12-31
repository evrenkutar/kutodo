# Security reporting and operations

Report privately to the installation operator listed on `/privacy` or your account provider. For upstream defects use the repository's private vulnerability reporting option if available. Include version, platform, impact and minimal steps with synthetic data. Omit credentials and real task content. Avoid public disclosure while users are exposed.

No supported-version window or response SLA has been confirmed. Before external release, assign monitored primary and backup contacts, test delivery, and publish supported builds, patch channels and end dates.

## Deployment review

- Restrict ingress to a trusted HTTPS proxy. Verify host allowlists, forwarding, redirects, HSTS, production cookies (Secure, HttpOnly, SameSite=Lax), CSP and no-store on authenticated responses. Check Hologram CSRF and `/sync` custom header and JSON requirements. Reject untrusted cross-origin requests. Restrict direct origin access.
- Apply edge rate and concurrency controls. `LoginLimit` shares a fixed budget of 12 attempts per normalized name and 120 total per minute across clients on one instance. A restart resets it and heavy traffic can deny legitimate logins. Monitor saturation without logging passwords.
- Require MFA and least privilege for operators. Review administrative access quarterly and on departure. Protect the signing key, SQLite volume, WAL, snapshots and backups with limited permissions and encryption. Separate backup keys from copies. Test rotation and session invalidation.
- Scan source history and built images for secrets privately. Rotate exposed credentials before removing traces. Inspect proxy, application, telemetry and crash logs with synthetic markers for tokens, cookies, notes, filenames, profile data and request bodies. Phoenix parameter filters alone do not cover every sink.
- At each release and weekly, check locked dependencies, native libraries, build tools, runtime and image against advisories. Record affected versions, exploitability, owner, fix target, verification and release notices privately.

## Backup and recovery drill

Approve maximum data loss and recovery time before launch. Take encrypted, access-controlled, consistent SQLite backups using the backup API or a stopped instance. Protect signing material separately. Monitor backup failures and expiry. Quarterly and after storage changes, restore to an isolated host with ingress and outbound delivery disabled. Verify integrity, foreign keys and schema. Reapply all subsequent deletions, retired names and membership changes from the separate restricted journal. Reconcile ID high-water marks to prevent offline account collisions. Invalidate restored sessions. Test with synthetic deleted and surviving users before permitting traffic. Record elapsed time, data loss, exceptions and destruction of test copies.

Run `MIX_ENV=test mix run --no-start scripts/check_restore.exs` to rehearse against disposable migrated SQLite files. The drill snapshots synthetic accounts before revocation and deletion, authenticates the encrypted copy, rejects a changed copy and replays the changes after restoring. Use the production backup system separately to verify key custody, retention and recovery time.

## Incident runbook

1. Assign incident lead and privacy lead. Log discovery and awareness times in UTC. Preserve minimal evidence with restricted access and chain of custody. Identify versions, affected people, records, countries, providers and ongoing exposure.
2. Contain immediately: isolate affected paths, revoke sessions and keys as appropriate, stop unsafe sync and coordinate providers. Keep a decision timeline.
3. Assess risk to individuals and service availability immediately. Determine applicable regulator, controller, user, product-security and contractual thresholds and clocks with counsel. For example, evaluate GDPR Articles 33 and 34 separately for supervisory and individual notices, and check applicable KVKK and CRA procedures. Record reasons and deadlines even when no notice is due. Send required preliminary reports without waiting for root cause.
4. Patch, test access boundaries, restore safely and monitor recurrence. Communicate impact, mitigation, user actions and a private contact. Track residual risk and corrective actions to verified closure.

Rehearse a stolen device followed by a stale backup restore before public hosting. Capture detection, escalation, notification decisions, recovery times and follow-up owners in a private exercise report.
