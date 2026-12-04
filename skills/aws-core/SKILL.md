---
name: aws-core
description: Team workflow for code and infrastructure that calls AWS (Java/Spring with SDK v2, Lambda handlers, S3, SQS, SNS, DynamoDB, Step Functions, IAM). Use when adding or changing code that calls an AWS service, adding a Lambda handler or event trigger, writing or reviewing an IAM policy, choosing how to test AWS code locally, or preparing commands to investigate a problem in an AWS account.
---

# AWS core workflow

The AWS rules (`aws.md`, `aws-lambda-events.md`, `step-functions.md`) load by
themselves when you open matching files and say *what* good AWS code looks
like. This skill is the *how*: the order of work, the snippets the team uses,
and what to hand back to the developer. If the repo has project rules
(`.claude/rules/<project>-*.md`), they win over anything here.

## Ground rules

- **No changes to any real AWS account from this session**, dev included:
  no `aws` write commands, no `sam/cdk deploy`, no `terraform apply`, no HTTP
  calls to `*.amazonaws.com`. The shared settings make every `aws` command
  ask for approval, and project repos can deny the CLI outright. When a
  command is denied, do not look for another way to run it: write it out for
  the developer to run.
- **Read-only investigation is still the developer's call.** Prepare the
  command or the Logs Insights query; let them run it and paste back a
  redacted result. See [references/testing-and-investigation.md](references/testing-and-investigation.md).
- **No credentials, account ids or ARNs with account ids** in code, tests,
  fixtures, logs or chat. Use parameters, substitutions or environment
  variables.

## Workflow: add or change code that calls AWS

Copy this checklist into your reply and tick it off:

```
- [ ] 1. Delivery: who calls this, sync or async, and can it arrive twice?
- [ ] 2. Idempotency key and conditional write chosen
- [ ] 3. SDK client built once, with region from config and explicit timeouts
- [ ] 4. IAM: one statement per new call, scoped ARNs, no "*"
- [ ] 5. Failure path: DLQ or on-failure destination, and who gets alerted
- [ ] 6. Tests: happy path, duplicate event, malformed event, downstream failure
- [ ] 7. Build and tests pass; "check in AWS" notes written for the developer
```

1. **Delivery.** S3 notifications, SNS, SQS, EventBridge and async Lambda
   invocations are at-least-once. Assume duplicates and reordering.
2. **Idempotency.** Key on the event (bucket + key + version id, a message id,
   an application event id), never on time or a random id. Make the write
   itself conditional; a `ConditionalCheckFailedException` means "already
   done". Snippets: [references/sdk-v2-java.md](references/sdk-v2-java.md).
3. **Clients.** One client per service, built at startup (a Spring bean, or a
   static field in a Lambda handler), with explicit timeouts.
   [references/sdk-v2-java.md](references/sdk-v2-java.md) has the team's
   builder settings; [references/lambda-handlers.md](references/lambda-handlers.md)
   has the Lambda-specific ones.
4. **IAM.** Trace every action in the policy to a call in the code. Follow
   [references/iam-policies.md](references/iam-policies.md).
5. **Failure path.** Every async consumer ends in a DLQ or an on-failure
   destination with an alarm. Decide it with the change, not later.
6. **Tests.** Stub the SDK client (the v2 clients are interfaces), keep one
   JSON fixture per trigger type, and test the duplicate case explicitly.
   Local emulators need a team decision first:
   [references/testing-and-investigation.md](references/testing-and-investigation.md).
7. **Hand-off.** End with what the developer should check in AWS after the
   pipeline deploys (alarm, DLQ depth, a log query), written as commands they
   can run.

## Limits that change designs

Check the current AWS quota pages when a value is close to one of these.

| Limit | Value |
|---|---|
| Lambda payload, synchronous | 6 MB request, 6 MB response |
| Lambda payload, asynchronous (S3, SNS, EventBridge, `Event` invoke) | 1 MB |
| Lambda streamed response | up to 200 MB |
| Lambda timeout | 15 minutes maximum; size it from measurement |
| SQS visibility timeout for a Lambda trigger | at least 6 x the function timeout, plus the batching window |
| SQS `maxReceiveCount` before the DLQ | at least 5 (AWS recommendation) |
| Step Functions state input/output | 256 KiB: pass S3 references, not documents |
| DynamoDB item | 400 KB |
| API Gateway limits | see the `aws-api-gateway` skill |

## Other languages

Python and TypeScript handlers follow the same workflow. Powertools for AWS
Lambda exists for Java, Python, TypeScript and .NET (logging, idempotency,
batch processing); use it if the module already does, and do not add it to a
module only for one function.

## When to stop and ask

- The change needs a new bucket, queue, topic, table or cross-account path:
  that is an infrastructure change for the team, not a code change.
- A policy needs `*` on actions or resources, `iam:PassRole` on a broad ARN,
  or a new trust relationship.
- You cannot tell who owns a bucket, table or index you are about to write to.
