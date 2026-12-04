---
paths:
  - "**/lambda/**"
  - "**/lambdas/**"
  - "**/functions/**"
  - "**/*-handler/**"
  - "**/*Handler*.java"
  - "**/handler.py"
  - "**/handler.ts"
  - "**/handler.js"
  - "**/*.handler.ts"
  - "**/template.yml"
  - "**/template.yaml"
  - "**/serverless.yml"
---

# Event-driven Lambda rules (S3, SNS, Step Functions, EventBridge)

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

Context: event-driven serverless systems (S3 events, SNS, SQS, Lambda, Step Functions, EventBridge, often across several AWS accounts). Everything below assumes **at-least-once delivery**: any event can arrive twice, late, or out of order. Project-specific flows and bucket ownership live in the project rules a repo receives (for example `.claude/rules/<project>-*.md`), not here.

- **Idempotent handlers.** Derive an idempotency key from the event, never from time or a random id: the S3 bucket + object key + **version id** (or ETag), or the SNS `MessageId` / an application `eventId`. Make the write itself conditional (DynamoDB `attribute_not_exists`, a unique constraint, an overwrite of the same key with the same content) so a replay is a no-op. Do not rely on "check, then write" in two steps.
- **Partial-batch failures.** For SQS or Kinesis-style batch triggers, return `batchItemFailures` (enable `ReportBatchItemFailures`) so one bad record does not retry the whole batch. An S3-to-SNS-to-Lambda trigger is one record per invocation; still handle `Records` as a list.
- **DLQs and retries.** Every async-invoked Lambda has a dead-letter queue or an on-failure destination; every SNS subscription has a redrive policy; every SQS source queue has a redrive policy with a bounded `maxReceiveCount`. Set the retry attempts explicitly (the async default is 2) instead of relying on it. A poison message must end in a DLQ with an alarm, not loop. *Team decision to confirm:* DLQ type (SQS vs SNS) and who owns the alarm.
- **Timeouts.** Lambda timeout is shorter than the upstream visibility timeout / SNS delivery window, and each downstream call has its own client timeout. Never use the 15-minute maximum "to be safe". Size memory from measurement.
- **Least privilege per function.** One IAM role per function with only the actions and resource ARNs it uses (a specific bucket prefix, one table, one topic). No `*` actions or resources in new policies. Cross-account access is granted explicitly on both sides (role policy and resource policy).
- **Structured logging, no PII.** Log JSON with a correlation id (take it from the event, or generate one at the first hop and pass it on in messages and S3 object metadata) plus the bucket/key/version, function name and outcome, so one item can be traced across accounts in the log platform (Datadog). **Never log document contents, authorisation headers, tokens, or personal data.** *Team decision to confirm:* the exact field names of the correlation id.
- **No AWS writes from a laptop or from Claude.** Do not create, update, delete or publish AWS resources or data (any `aws` write command, `aws s3 cp/mv/sync`, `lambda invoke`, `sns publish`, `start-execution`, DynamoDB batch/transact writes and PartiQL, `sam/cdk deploy`, `terraform apply`, or HTTP calls to `*.amazonaws.com`) against any real account, including dev, without the user's explicit approval for that exact command. In the shared settings every `aws` command asks for approval; a repo can deny the AWS CLI entirely, and then you ask the user to run the command instead. Test with unit tests, local fakes, or a stubbed SDK.
- **Do not write to buckets or tables you do not own** from handler code: the writer of each bucket, topic and index is documented per project (see the repo's project rules).
- **Handlers stay small.** Parse the event, call a plain function, return. Keep business logic out of the handler so it can be tested without AWS.
- **Tests.** Cover the duplicate-delivery case (same event twice gives one effect), the malformed event, and a downstream failure path. Include a sample event fixture per trigger type.
