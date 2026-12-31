---
repairledger_schema: repairledger.report.v1
generated_at: '2026-12-30T15:22:51Z'
repair_count: 1
status_filter:
- observed
---
# Repairledger Report

- **Generated:** 2026-12-30T15:22:51Z
- **Repair count:** 1
- **Statuses:** observed

## Severity distribution

- **medium:** 1

## Observation kind distribution

- **tool_failure:** 1

## Repair observations

### 1. Parallel Taskledger change writes reused an ID

- **ID:** repair-0001 (rl:repair-0001)
- **Status:** observed
- **Severity:** medium
- **Observation kind:** tool_failure
- **Target tool:** taskledger
- **Target project:** taskledger
- **Version:** 1

**Summary:**

Two concurrent implement change commands returned change-0010; the dossier retained only one of the distinct file additions.

**Tool call / command:**

```
taskledger implement change --task task-0001 --todo todo-0003 --path ... (two calls launched in parallel)
```

**Expected behavior:**

Each concurrent change write should receive a distinct ID and both file changes should appear in the task dossier.

**Actual behavior:**

Both calls reported change-0010; task dossier showed the main.blood addition but not the main_tests.blood addition until it was re-logged sequentially.

**Reproduction:**

Run two taskledger implement change commands concurrently for different paths under the same task and todo, then inspect task dossier. Both calls may return the same change ID and one change can be absent.

**Workaround:**

Serialize taskledger implement change writes and verify task dossier or change count afterward.

**Suggested fix:**

Serialize change-ID allocation and append operations per task, or reject concurrent mutations with a clear conflict.

**Validation plan:**

Add a concurrency test that submits distinct changes simultaneously and asserts unique IDs and both entries are present.
