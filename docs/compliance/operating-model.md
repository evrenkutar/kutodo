# Operating model, 31 December 2026

Review baseline: `68269700f04a6296ad27deb5ef784497889ddef5` plus the changes introducing this document. Record the actual deployed revision, image digest, native build and notice versions separately for each operator. No production deployment was inspected.

KuToDo supports an operator-managed Phoenix/Hologram installation with a single instance per SQLite database, a browser client and an iOS client pointed at a chosen origin. The operator provisions accounts through `KuToDo.Accounts.register/2`. There is no public signup workflow. List sharing grants existing accounts administrative rights. A self-hosting operator controls invitations, infrastructure, data access and recovery.

## Operator’s plan, 31 December 2026

The operator runs KuToDo under their own name. Current users are invited friends and family living in Luxembourg and Turkey. For this installation, set `KUTODO_CONTACT=info@kutodo.app` and test receipt of privacy requests. Other operators should supply their own contact.

Review the service under Luxembourg/EU and Turkish privacy rules. Document where service decisions and administration take place, assess cross-border data flows and check whether a household exemption applies under each regime. Reassess before expanding invitations.

The current hosting choice is DigitalOcean in Frankfurt, Germany. Confirm the region, backup locations and remote access arrangements against the deployment. Review provider and notice details before moving.

The iOS app is for personal installation for now. Public hosting and App Store distribution are planned separately. Charging to cover operating costs is a possibility, with no pricing or payment model decided.

## Decisions required before onboarding

The operator must record the following privately and publish the relevant details on `/privacy` and `/terms` using the [deployment settings](../../README.md#before-inviting-users):

- Legal identity, establishment, monitored contact, countries served and minimum age. Distinguish an actual household from friends, teams and unrelated users. Record evidence before relying on a household exemption.
- Who determines each purpose and who acts under instructions, including self-hosting, support, telemetry, backups and incident handling. Complete the [provider register](data-inventory.md).
- Whether there is a hosted offering, source download, container registry, TestFlight or store release. Record recipients, territories, fees, donations, employer involvement and planned support period. A free account alone does not establish noncommercial status.
- Confirm signed-out behavior at every ingress, including alternate hosts. Retain dated, redacted evidence of provisioning restrictions, HTTPS, posted contacts, notice versions and review of account creation routes. Recheck after changes to routing, providers or account policy.

Use the [release gates](release-checklist.md) for the current invitation process and reassess before each expansion.
