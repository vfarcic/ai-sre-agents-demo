---
name: crossplane-database
description: Troubleshoot an app whose PostgreSQL database is managed by Crossplane (a SQL claim, kind sqls.devopstoolkit.live) and runs outside the cluster in AWS, Google Cloud or Azure. Use when such an app is down, slow, or failing to connect to its database.
---

# Apps on Crossplane-managed databases

## Goal

Find whether the problem is in the app, in Crossplane, or in the cloud database itself, and say which.

## Workflow

1. Read the app's logs and look for database errors: connection refused, timeouts, authentication failures.
2. Find the app's `SQL` claim in its namespace (`kubectl get sqls.devopstoolkit.live --namespace <namespace>`) and check its `Ready` and `Synced` conditions.
3. Trace the claim to its managed resources (`kubectl get managed --namespace <namespace>`, or `crossplane beta trace sql <name> --namespace <namespace>` when the CLI is there). Look at each resource's conditions and messages.
4. Read the cloud database's own state from its managed resource:
   - AWS: `instances.rds.aws.m.upbound.io`, field `status.atProvider.status` (anything but `available` means the instance isn't serving)
   - Google Cloud: `databaseinstances.sql.gcp.m.upbound.io`, `status.atProvider.settings[0].activationPolicy` (`NEVER` means stopped)
   - Azure: `flexibleservers.dbforpostgresql.azure.com`, `status.state`
5. Compare what Crossplane wants with what the cloud reports. A database stopped or changed in the cloud console shows up as a difference, not always as an error.

## Synthesize Findings

State where the problem is (app, Crossplane, cloud database), the evidence for it, and whether Crossplane will repair it on its own.

## Recommended Remediation Steps

- Cloud database stopped: start it in the cloud, then confirm the claim is `Ready` again.
- Crossplane not synced: fix what its condition message names (credentials, quota, a field the cloud rejected).
- App only: fix the app's configuration; the database is fine.
