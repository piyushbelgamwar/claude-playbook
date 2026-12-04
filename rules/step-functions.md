---
paths:
  - "**/*.asl.json"
  - "**/*.asl.yml"
  - "**/*.asl.yaml"
  - "**/*statemachine*"
  - "**/*state-machine*"
  - "**/*stepfunction*"
  - "**/step-functions/**"
  - "**/stepfunctions/**"
  - "**/*parser*/**/*.json"
---

# Step Functions rules

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

- **Retry and Catch on every Task state** that calls a Lambda, another service or an AWS SDK integration. Retry only errors that can succeed later (`Lambda.ServiceException`, `Lambda.TooManyRequestsException`, `States.Timeout`, throttling), with `IntervalSeconds`, `BackoffRate` and a small `MaxAttempts`, plus `JitterStrategy: FULL`. Do not retry validation errors. Catch ends in a defined failure path (record the failure, notify, or send to a DLQ); never leave a Catch that just swallows the error.
- **Idempotent tasks.** A Task can run more than once (retries, redrive, Standard-workflow at-least-once semantics for some integrations). Key writes on the execution input (document id + version) and use conditional writes, as in `rules/aws-lambda-events.md`. Name executions deterministically from the idempotency key where the caller can start a duplicate (`StartExecution` with the same name and input is idempotent for Standard workflows).
- **Payload limit: 256 KiB** of state input/output. Never carry a document or a long list through the state machine. Pass an S3 reference (bucket, key, version id) and read it in the task that needs it, and use `ResultPath` / `ResultSelector` / `OutputPath` to keep only what later states need. Map states over large lists use Distributed Map with an S3 source, not an inline array.
- **Timeouts.** Set `TimeoutSeconds` (and `HeartbeatSeconds` for long tasks) on every Task so a hung task cannot hold an execution for the default of a year. Standard vs Express: choose Standard for anything that must not be lost or runs long; Express only for short, idempotent work. *Team decision to confirm:* which type each existing workflow uses.
- **Business rejections are data, not exceptions.** An input that fails validation is a normal outcome (a Choice state to a "rejected" path that records the result), not a failed execution.
- **No hardcoded ARNs or account ids.** Use substitutions or parameters per environment. IAM role: least privilege, only the Lambdas and resources this machine invokes.
- **Observability.** Enable logging at ERROR (or ALL in non-production) with execution data excluded when inputs may contain document metadata or PII. Put the correlation id in the execution input and carry it through.
- Change an ASL file with a test or a recorded execution, and keep the diff small; states renamed in a deployed machine break in-flight executions.
