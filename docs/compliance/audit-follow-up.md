# KuToDo audit follow-up | 31 December 2026

**Open.** The current scope is an invitation-only service for friends and family in Luxembourg and Turkey, plus personal iOS installation. The local implementation through `bb5356d` is committed. The mission stopped at a commit permission check that has since been resolved. Deployment and release approval are still pending.

## Where to resume

Start with the [invited service review](invited-service.md). At the last signed-out check, both [privacy](https://kutodo.app/privacy) and [terms](https://kutodo.app/terms) displayed “This server has not published its operator details.” The operator name and contact have already been supplied. Confirm the actual hosting arrangements and approve the service text before publishing.

Use the [release checklist](release-checklist.md) for the full LEG-01 to LEG-20 criteria. Record the date, build, reviewer, evidence and decision privately for each item.

## Current deployment

- [ ] **Hosting and privacy (LEG-01, 05–07, 13).** Confirm the planned DigitalOcean Frankfurt location, processing agreement, subprocessors and transfer safeguards. Review GDPR/KVKK applicability, legal bases, retention and deletion schedules, complaint channels and terms. Approve the notices and confirm whether explicit acceptance is needed.
- [ ] **Publish and verify (LEG-05, 13).** With deployment approval and access, configure `KUTODO_OPERATOR`, `KUTODO_CONTACT` and `KUTODO_SERVICE_DETAILS` using [the example](invited.env.example). Follow [the hosted deployment checks](../../README.md#before-inviting-users). Verify both pages and licence files signed out and from iOS.
- [ ] **Security and recovery (LEG-07, 09–12).** Verify HTTPS, proxy limits, headers, CSRF, log redaction, access controls and operator MFA. Run dependency and secret scans. Rehearse a data request and incident response. Restore an actual encrypted backup in isolation, time recovery and verify revoked sessions and erased data do not return. See [security procedures](../../SECURITY.md).
- [ ] **Web and iOS (LEG-08, 09, 14, 15).** Test offline edits, reload, reconnect, lost acknowledgements, conflicts, expiry, revoked membership, sign-out and isolation across accounts and servers. Check shared-list handoff, reminders, import traffic and logs, and shopping opt-in, opt-out and deletion on devices.
- [ ] **Rights and distribution (LEG-02–04, 16, 17).** Resolve GPL scope, source delivery and the proposed separate iOS licence. Check contribution rights, artwork and font provenance, trademarks, bundled notices and final artifact scans. See [licensing decisions](licensing-decision.md).
- [ ] **Native build (LEG-18).** Run the full Swift and mobile integration tests, build a signed archive and run `sh scripts/check_ios_resources.sh "$ARCHIVE/Products/Applications/KuToDo.app"` from the matching checkout. Inspect the generated privacy report and SDK signatures.

## Later milestones

- [ ] **Before public access or broader EU distribution:** revisit LEG-01–19. Assess Cyber Resilience Act applicability to the actual supply model before relevant distribution, including the current model if applicable (LEG-19).
- [ ] **Before App Store submission (LEG-18):** complete the native submission review, including distribution rights, privacy labels, support, account deletion requirements and review access.
- [ ] **Before charging (LEG-20):** review registration, taxes, billing, cancellation, refunds, consumer rights, accessibility and data return.

## Evidence already collected

- `1995e32`: legal pages, account lifecycle controls and release checks. `e2d4c6f`: dependency notices and synthetic encrypted SQLite recovery. The drill covered tamper rejection, session reset, revocation and erasure replay.
- `0f2f0fa`: hosted configuration and notice checks. `bb5356d`: import size boundary test and iOS resource checker. Formatting and 58 ExUnit tests passed. Inventory covered 34 packages and 19 assets.
- Direct Swift testing passed 13 tests. Offline replay hit a file-write restriction and the mobile round trip was skipped. The resource checker accepted XML and binary fixture manifests and rejected a changed manifest and missing licence. A signed archive has yet to be checked.
- Browser sockets, network downloads, SwiftPM and Xcode writes were restricted in the local environment. Docker and full scanners were unavailable. Run the outstanding checks in an environment with the required access.
