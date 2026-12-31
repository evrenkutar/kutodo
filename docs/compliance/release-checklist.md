# Release review

**Current review: invited users and personal iOS installation.** Follow the [operating model](operating-model.md). Review LEG-01–17 for the hosted service, including code delivered to browsers. Check native privacy and packaging now. Complete the App Store submission review before submitting. Assess LEG-19 based on actual EU supply and commercial context. Revisit LEG-01–19 before public access and complete LEG-20 before charging.

Copy this index to a private release record. For each row record applicability and reason, responsible person, milestone, revision or build, dated evidence, unresolved risks, reviewer and decision. Leave unknowns open. Keep personal information, agreements and credentials out of this repository.

Household installations: establish scope and verify security and any existing distribution. Public source or self-hosted builds: review 01–04, 12 and 14–19 as applicable. Public hosting: review 01–19 even if free. Native distribution: include source/binary, client privacy, security and Apple gates. Commercial releases: add 20. Review applicable obligations for artifacts already available, too.

| ID | Repository evidence | Required before approval |
|---|---|---|
| LEG-01 | [Operating model](operating-model.md), server provisioning | Operator: confirm audience, territories, providers, funding, release commit and signup restrictions. |
| LEG-02 | [Licensing record](licensing-decision.md) | Rights holders: resolve GPL scope and variant, source delivery and store terms. |
| LEG-03 | [SBOM, bundled notices and shared Apache text](../../THIRD_PARTY_NOTICES.md), [CI](../../.github/workflows/notices.yml) | Maintainer: check embedded notices and scan final artifacts. Review changes before merge. |
| LEG-04 | Matching Nunito font and OFL copies | Confirm provenance, version and modification history. Inspect actual release archives. |
| LEG-05 | [Privacy page](../../lib/ku_to_do_web/privacy_page.ex), `/privacy` includes contact | Operator: configure real details, review jurisdictions, publish and test anonymous and in-app access. |
| LEG-06 | [Processing and provider register](data-inventory.md) | Privacy lead: verify legal bases, agreements, transfer safeguards, cookie use, diagnostics and applicability. |
| LEG-07 | [Retention and requests](retention-policy.md), `AccountData`, ExUnit | Approve schedules, automate operational cleanup, rehearse a request and restore. Assess self-service deletion per channel. |
| LEG-08 | [Cache inventory](data-inventory.md), `Cache.swift`, `storage.js`, `worker.js` | Test offline revocation, expiry, conflicts, reminders, logout, multiple accounts and origins on both clients. |
| LEG-09 | [Matrix and scenarios](authorization-matrix.md) | Verify all entry points, ownership handoff and destructive actions against deployed versions. |
| LEG-10 | `Accounts`, `LoginLimit`, `Endpoint`, [security checks](../../SECURITY.md) | Verify proxy abuse controls, CSRF, HTTPS, header and logging behavior, operator MFA and advisory scans. |
| LEG-11 | [Recovery procedure](../../SECURITY.md) | Infrastructure owner: attach redacted access, rotation, secret scan, encryption and timed restore evidence. |
| LEG-12 | [Reporting and incident procedure](../../SECURITY.md) | Test private intake, assign patch support period, verify notification deadlines and run tabletop. |
| LEG-13 | [Versioned terms](../../lib/ku_to_do_web/terms_page.ex) | Operator: approve eligibility, consumer terms, changes and complaints. If assent is required, capture account, exact version, time and affirmative action before access and on material changes. Links alone do not capture acceptance. |
| LEG-14 | [Import flow](data-inventory.md), `test/microsoft_to_do_test.exs` | Confirm authorized export source and naming. Inspect malformed, oversized and cross-account imports, traffic and logs with synthetic data. |
| LEG-15 | [Shopping inputs](data-inventory.md) | Test opt-in, opt-out, insufficient history, deletion and revocation. Compare network traces. Record model lifecycle and AI classification. |
| LEG-16 | Asset hashes in SBOM | Rights reviewer: search exact and similar names and logos in relevant trademark registries, stores and domains. Record classes, dates, markets, conflicts, artwork provenance and fork policy. |
| LEG-17 | [Contribution policy](../../CONTRIBUTING.md) | Reconcile author identities, employer and contractor rights, AI inputs and licenses. Block disputed material. |
| LEG-18 | Native legal links and `PrivacyInfo.xcprivacy` | Complete native submission review below. |
| LEG-19 | SBOM and incident process | Before EU supply, evaluate [Cyber Resilience Act](https://eur-lex.europa.eu/eli/reg/2024/2847/oj) scope per product, remote processing, role and commercial context. Record exemption evidence or schedule reporting, risk documentation, conformity assessment, marking, updates and support dates. |
| LEG-20 | No commercial approval recorded | Before monetization review entity and tax registration, invoicing, pricing, subscriptions, cancellation, refunds, withdrawal, payments, marketplace rules, consumer support, accessibility and local disclosure duties. Test termination and data return. |

## Native submission review

- Check the [current Apple guidelines](https://developer.apple.com/app-store/review/guidelines/) against the specific build. Resolve distribution rights first. Record seller, territories, age rating, encryption/export classification, content rights, support URL, review account and working test server with synthetic data.
- Publish a stable privacy URL for App Store Connect covering the app and independently selected hosts. Compare labels for identifiers, photos, user content, usage and diagnostics with actual transmissions and provider access. Include purpose, linkage and tracking decisions. Test legal links before and after login, including with older servers.
- From the archived revision on macOS, run `sh scripts/check_ios_resources.sh "$ARCHIVE/Products/Applications/KuToDo.app"` with `ARCHIVE` set to the `.xcarchive` directory. Record the build number and result. Compare the Nunito font and licence byte for byte and the decoded app privacy manifest against the checkout.
- Inspect the signed archive, fonts, notices, SDK signatures and generated privacy report. The manifest covers app-only preferences under [CA92.1](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons). Verify other required reasons and declarations against the final binary.
- Recheck whether account creation is offered or linked. Where required, provide and test in-app initiation of deletion, including shared lists and credential revocation. The current operator procedure is manual. Review user-content reporting, blocking and moderation requirements, notifications, permission prompts and purchasing rules.

## Rehearsal

Run project checks in `AGENTS.md` and the [inventory procedure](../../THIRD_PARTY_NOTICES.md). With dependencies installed, export the three public notice settings and run `HOLOGRAM_START=1 DATABASE_PATH="$PWD/tmp/notices.db" mix run scripts/check_notices.exs` against a fresh disposable path. Compare the [deployed origin](invited-service.md#deployment) with the approved copy. Verify keyboard and touch at 360 px in a browser. Archive sanitized results against the exact build. Repeat on changes to processing, business model, licensing, distribution or applicable rules.
