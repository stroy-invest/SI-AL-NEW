# SI Test Data Toolkit 1.0.0.0

Baseline: SI Proktek Integration 1.1.0.4, BC 28 / runtime 17. Proposed object range 66000–66099 (verify against current corporate ID registry before publishing).

## Installation
Place the new folder in C:\BC\SI-AL-NEW\SI-Test-Data-Toolkit. Download symbols and compile. Test in an isolated Sandbox company first. Install on PROD only for read-only export after verification. Assign SI TD EXPORT on source; SI TD IMPORT only to the designated Sandbox operator. Existing access to the Shipment list is required.

## Workflow
Select shipments on SI Prok Shipments, then Processing > Експортувати тестові дані. In the target Sandbox search for Імпорт тестових відвантажень, select Імпортувати JSON, review the count and confirm. The target must have Proktek 1.1.0.4 installed and no active integration/accounting jobs; use a dedicated test company. Do not post or run lifecycle actions on imported samples.

## Contract
Three tables: 57142, 57091, 57092. All declared scalar fields (132 total) serialized with stable field IDs, enum ordinals and invariant formatting. Canonical JSON BLOB and system fields excluded. UUID preserved; new auto-increment entry numbers assigned and the two internal relationships remapped. Other references remain source values, not resolved or imported. They may be absent or point to unrelated records in target; reports requiring them need additional fixtures. No accounting ledger, configuration, credentials or master data transferred. Real names, addresses and other business data are included; share only with authorized recipients.

Import checks sandbox, schema/version, internal keys, material ownership, duplicate material keys and existing UUID snapshots. Exact existing scalar snapshots are skipped; conflicting or partial bundles fail. No explicit commit, no Validate, no table triggers requested (Insert(false)); platform event subscribers in other extensions may still run. Import is designed as one transaction; verify rollback and repeat import in Sandbox. Preview is a count/confirmation, not a full dry-run. No modifications to source apps. No AL compilation or runtime testing performed here.
