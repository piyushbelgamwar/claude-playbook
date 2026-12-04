# Testing AWS code, and investigating in an account

Contents: test layers · emulators (team decision) · commands for the
developer · Logs Insights queries · redaction

## Test layers

1. **Unit, no AWS at all (default).** The v2 clients are interfaces: mock them
   and assert on the request your code builds.

   ```java
   DynamoDbClient dynamo = mock(DynamoDbClient.class);
   new OrderService(dynamo, "orders").record(event);

   ArgumentCaptor<PutItemRequest> sent = ArgumentCaptor.forClass(PutItemRequest.class);
   verify(dynamo).putItem(sent.capture());
   assertThat(sent.getValue().conditionExpression()).isEqualTo("attribute_not_exists(pk)");
   ```

   For the duplicate case, make the mock throw
   `ConditionalCheckFailedException.builder().message("dup").build()` and assert
   the service treats it as done.
2. **Handler tests with fixtures.** Real event shapes from
   `src/test/resources/events/`, see `lambda-handlers.md`.
3. **Emulator tests (only where the team has agreed).** See below.
4. **Never** point a test at a real AWS account, dev included.

## Emulators: a team decision, not a per-repo choice

- **DynamoDB Local** is AWS's own free emulator (`amazon/dynamodb-local`
  image). It is reasonable for testing conditional writes and queries through
  Testcontainers, if the module already runs Docker in tests.
- **LocalStack** has required an auth token for every image since March 2026,
  and its free plan is for non-commercial use. Using it for team work needs a
  team decision and a licence. Do not add it to a repo, CI job or
  `docker-compose.yml` on your own.
- Do not introduce other third-party AWS emulators without the same decision.

*Team decision to confirm:* which emulator (if any) is approved, and where its
token comes from in CI.

## Investigating a problem: commands for the developer

Write the commands; the developer runs them. Use placeholders, not real
names. Keep them read-only (`get`, `list`, `describe`, `head`, `tail`).

```bash
aws sts get-caller-identity                     # which account and role am I using?
aws logs tail /aws/lambda/<function> --since 30m --filter-pattern '"<correlation-id>"'
aws sqs get-queue-attributes --queue-url <dlq-url> \
  --attribute-names ApproximateNumberOfMessages ApproximateNumberOfMessagesNotVisible
aws stepfunctions describe-execution --execution-arn <execution-arn>
aws stepfunctions get-execution-history --execution-arn <execution-arn> --max-items 50
aws s3api head-object --bucket <bucket> --key <key> --version-id <version-id>
```

Reading a DLQ with `aws sqs receive-message` (or the console's "poll for
messages") hides each message for the visibility timeout and counts as a
receive. Agree with the team before anyone reads or redrives a DLQ.

## CloudWatch Logs Insights

Follow one item across functions by its correlation id:

```
fields @timestamp, @log, level, message, correlationId
| filter correlationId = "<correlation-id>"
| sort @timestamp asc
| limit 200
```

Errors in the last hour, grouped:

```
fields @timestamp, errorType, message
| filter level = "ERROR"
| stats count(*) as errors by errorType
| sort errors desc
```

Field names depend on the logger: check one log line first.

## Redaction

Ask the developer to remove document contents, personal data, tokens,
account ids and ARNs before pasting output back. If something sensitive is
pasted anyway, do not repeat it in your reply or write it to a file.
