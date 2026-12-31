# Licensing decision record

**Decision: plan a separate licence for the iOS client.** Personal installation is the current scope. Before App Store distribution, choose the exact terms and identify the Swift sources, shared assets and dependencies they cover. The [root text](../../LICENSE) is GPL version 3. Confirm its scope and `only` versus `or-later` status. This record grants no new licence or App Store exception. Preserve existing grants.

The operator reports directing the creation of project code and artwork with ChatGPT and claims ownership of that work. For the rights review, document human contributions, input sources, applicable tool terms and any third-party material separately. Verify the right to offer each component under the proposed licence.

At the [review baseline](operating-model.md), `git shortlog -sn HEAD` shows 55 commits under Evren Kutar and one under evren kutar. Author strings are not chain-of-title evidence. Reconcile aliases and imported history privately. For each of the following, record paths and revision, author, source, permission, modifications, license expression and reviewer:

| Boundary | Review |
|---|---|
| Elixir server, migrations, release scripts | Project grant, linked dependencies, BEAM runtime and native libraries |
| Browser | Delivered Hologram bundles, handwritten JS, CSS and static assets, including delivery by a hosted service |
| Swift client | Authorship, copied code versus independent API implementation, SDK terms, fonts, icons and distribution agreement |
| Container | Application plus runtime, Debian packages and notices in each distributed image |

Obtain written confirmation for employer assignments, contractor work, equipment and working time, prior inventions and copied snippets. Keep private materials out of Git. Resolve disputed portions by permission, replacement or exclusion. Compare the exact Apple agreement and store restrictions with applicable grants.

## Source delivery procedure

For each conveyed build, retain its hash, immutable source revision, modifications and dates, license texts, corresponding preferred source, required dependencies, interface definitions, scripts for building and installation, and installation information where applicable. Exclude secrets. Verify a clean rebuild following the README and native build instructions. Offer the matching archive beside the download at no extra cost and link the exact version from distributed clients. Test access without a developer account and record availability and retention. A link to the latest branch alone is insufficient evidence. Review [GPLv3 sections 4–6](https://www.gnu.org/licenses/gpl-3.0.html) and [third-party notices](../../THIRD_PARTY_NOTICES.md) for each channel before approval.
