# Invited service: Luxembourg and Turkey, 31 December 2026

## Scope decision

Apply privacy controls now. The operator chooses who receives accounts, how the service works and where records are stored. Treat the operator as controller for those decisions. Document where stable operations, decisions and administration actually occur before concluding which establishments, authorities or registration duties apply. Residence, citizenship and the database region alone cannot settle that question.

Under [GDPR Articles 2 and 3 and recital 18](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng), assess EU establishment and offering services to people in the EU, including free services. A limited social circle supports a personal purpose but does not establish that running this shared service is purely personal. Under [Turkish Law 6698, Article 28(1)(a)](https://www.kvkk.gov.tr/Icerik/6649/Personal-Data-Protection-Law), the narrow personal and cohabiting family exception is a poor fit for a service including friends. Do not rely on either exception. Reassess before public signup, business use, payments or changes of host.

## Processing decisions to validate

Use the [data inventory](data-inventory.md) and [retention schedule](retention-policy.md) for actual fields and storage. The following are candidates to review, not published legal bases.

| Purpose | Decision before collection |
|---|---|
| Accounts, authentication, task storage and sync | Consider GDPR 6(1)(b) and KVKK 5(2)(c) only for a valid agreement with the person and objectively necessary processing. Document the agreement and what cannot function without the data. Providing a terms link alone does not prove agreement. |
| Abuse prevention, recovery and offline identity protection | For GDPR 6(1)(f) and KVKK 5(2)(f), record the interest, alternatives, necessity and balance against individual rights. Review the indefinite retired-name digest against migration to stable account identifiers. |
| Shared lists, imports and optional photos | Identify sources and recipients, including data supplied by other members. Address GDPR 14 and KVKK 10 notice duties. One user's agreement cannot establish a basis for another person. Avoid sensitive content pending a separate GDPR 9 and KVKK 6 review. |
| Reminders and shopping estimates | Separate device permissions from a legal basis. Assess local storage rules and effects on other members whose activity informs estimates. If relying on consent, document a freely given choice and withdrawal for each affected person. |

Record a decision on minors, risk assessment, DPO, representative and Turkish VERBIS registration against actual scale, establishment and data types. Review before introducing behavioural monitoring or sensitive data. Provide understandable notices to each audience before provisioning accounts.

## Transfer assessment

1. Map direct submissions from Luxembourg and Turkey, shared downloads to other members, imports, administration, support email, backups and provider access separately. For each, identify exporter, recipient, role, country and purpose. Differentiate direct collection and access within one controller from disclosure to a separate organisation under the [EDPB transfer guidelines](https://www.edpb.europa.eu/system/files/documents/2023-02/edpb_guidelines_05-2021_interplay_between_the_application_of_art3-chapter_v_of_the_gdpr_v2_en_0.pdf).
2. Confirm Frankfurt against the deployed instance and separately verify snapshots, logs and support. Retain the applicable [DigitalOcean DPA](https://www.digitalocean.com/legal/data-processing-agreement), contracting entity, subprocessor list and change notifications. Review GDPR 28 and any non-EEA disclosures under Articles 44–49, including safeguards and onward access. Frankfurt alone does not establish EEA-only processing.
3. Where a Turkish controller or processor exports data, including routine foreign hosting, check KVKK 9 separately. Verify a valid adequacy decision or appropriate safeguard and processing condition before proceeding. EU clauses alone do not establish a Turkish mechanism. If using Turkish standard contracts, choose the correct parties and module and [notify the Authority within five business days of signature](https://www.kvkk.gov.tr/Icerik/8170/Yurt-Disina-Kisisel-Veri-Aktariminda-Kullanilacak-Standart-Sozlesmelerde-Dikkat-Edilmesi-Gereken-Hususlara-Iliskin-Kamuoyu-Duyurusu). Do not use an occasional-transfer exception for ongoing hosting. Escalate unresolved transfers before further use.

## Requests and incidents

Monitor info@kutodo.app and test delivery privately. Provide an accepted formal Turkish application channel in addition to general email intake where needed. Use the [verified request procedure](retention-policy.md). Track GDPR 12's one-month response period and the [Turkish 30-day limit](https://www.kvkk.gov.tr/Icerik/6603/Obligation-to-Respond-to-the-Request-of-Data-Subject-) separately. Work to the earlier deadline when both apply. Explain refusals, applicable extensions and routes to the [CNPD](https://cnpd.public.lu/en/particuliers/faire-valoir/formulaire-plainte.html) and [Turkish Board](https://www.kvkk.gov.tr/Icerik/6616/Right-to-Lodge-a-Complaint-with-the-Board-).

For a lost device, assume cached notes may be readable after session revocation. Identify affected lists and members, revoke sessions, restrict compromised accounts and record awareness time. Follow the [incident runbook](../../SECURITY.md). Under GDPR 33–34 notify the competent authority without undue delay and where feasible within 72 hours unless risk is unlikely. For high risk notify affected individuals without undue delay subject to statutory exceptions. Assess Turkish unlawful acquisition separately: [Decision 2019/10](https://www.kvkk.gov.tr/Icerik/6647/The-Board-Decision-No-2019-10-of-24-01-2019-about-Procedures-and-Principles-of-Personal-Data-Breach-Notification-) calls for Board notification without delay and within 72 hours of awareness and communication to affected people as soon as reasonably possible after identification.

## Deployment

Merge the three public fields from [invited.env.example](invited.env.example) into the existing private Compose environment. Confirm the operator name and add effective date, approved purposes and bases, recipients, actual provider regions, transfer safeguards, retention periods, rights and complaint procedures to `KUTODO_SERVICE_DETAILS`. Keep private evidence and credentials out of these public fields. Review the combined notice before publishing.

Use `docker compose -f compose.yaml -f compose.hosted.yaml config --quiet` on the host. Include both `-f` arguments for the approved rollout so Compose rejects unset or empty notice fields. Check the displayed text for accuracy separately.

After rollout, export the three approved public fields on a verification machine with curl and the matching source revision. Run `MIX_ENV=test mix run --no-start scripts/check_notices.exs --origin https://kutodo.app` to compare anonymous HTTPS responses with those values and the local licence files. Check the links in iOS Preferences and retain the deployed build and dated notice privately. Recheck after provider, processing or audience changes.
