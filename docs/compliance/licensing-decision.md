# Licensing decision record

**Decision: defer relicensing and new binary distribution pending rights review.** The [root text](../../LICENSE) is GPL version 3. The text alone does not resolve the grant for every component, `only` versus `or-later`, or authority to offer a second license. Preserve existing notices and grants. Do not infer an App Store exception.

At the [review baseline](operating-model.md), `git shortlog -sn HEAD` shows 55 commits under Evren Kutar and one under evren kutar. Author strings are not chain-of-title evidence. Reconcile aliases and imported history privately. For each of the following, record paths and revision, author, source, permission, modifications, license expression and reviewer:

| Boundary | Review |
|---|---|
| Elixir server, migrations, release scripts | Project grant, linked dependencies, BEAM runtime and native libraries |
| Browser | Delivered Hologram bundles, handwritten JS, CSS and static assets, including delivery by a hosted service |
| Swift client | Authorship, copied code versus independent API implementation, SDK terms, fonts, icons and distribution agreement |
| Container | Application plus runtime, Debian packages and notices in each distributed image |

Obtain written confirmation for employer assignments, contractor work, equipment and working time, prior inventions, generated code and artwork, tool terms and copied snippets. Keep private materials out of Git. Resolve disputed portions by permission, replacement or exclusion. Compare the exact Apple agreement and store restrictions with applicable grants. Consider separate native licensing only with all necessary rights and compatible dependencies.

## Source delivery procedure

For each conveyed build, retain its hash, immutable source revision, modifications and dates, license texts, corresponding preferred source, required dependencies, interface definitions, scripts for building and installation, and installation information where applicable. Exclude secrets. Verify a clean rebuild following the README and native build instructions. Offer the matching archive beside the download at no extra cost and link the exact version from distributed clients. Test access without a developer account and record availability and retention. A link to the latest branch alone is insufficient evidence. Review [GPLv3 sections 4–6](https://www.gnu.org/licenses/gpl-3.0.html) and [third-party notices](../../THIRD_PARTY_NOTICES.md) for each channel before approval.
