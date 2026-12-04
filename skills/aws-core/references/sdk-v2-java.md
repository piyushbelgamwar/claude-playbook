# AWS SDK for Java v2: team snippets

Contents: client beans · conditional writes · forward-only status · S3 reads and
presigned URLs · errors and logging

Match the module first. If it already has a client factory, an enhanced
DynamoDB client or async clients, extend those instead of adding a second style.

## Client beans (Spring)

```java
@Configuration
class AwsClients {

    @Bean
    DynamoDbClient dynamoDbClient(@Value("${aws.region}") String region) {
        return DynamoDbClient.builder()
            .region(Region.of(region))                 // from config, never hardcoded
            .httpClientBuilder(ApacheHttpClient.builder()
                .connectionTimeout(Duration.ofSeconds(2))
                .socketTimeout(Duration.ofSeconds(10)))
            .overrideConfiguration(ClientOverrideConfiguration.builder()
                .apiCallAttemptTimeout(Duration.ofSeconds(5))   // one attempt
                .apiCallTimeout(Duration.ofSeconds(15))         // all retries together
                .build())
            .build();                                  // credentials: default chain
    }
}
```

- Leave the credentials provider unset. The default chain picks up the task,
  pod or function role in AWS and `AWS_PROFILE` on a laptop.
- `apiCallTimeout` must be shorter than the caller's own deadline (the HTTP
  request timeout, the Lambda timeout, the SQS visibility timeout).
- Build each client once and inject it. Creating a client per request leaks
  connections and adds latency.

## Conditional write: record an event once

```java
Map<String, AttributeValue> item = Map.of(
    "pk", AttributeValue.fromS(idempotencyKey),        // e.g. bucket/key#versionId
    "status", AttributeValue.fromS("RECEIVED"),
    "receivedAt", AttributeValue.fromS(Instant.now().toString()));
try {
    dynamoDb.putItem(PutItemRequest.builder()
        .tableName(tableName)
        .item(item)
        .conditionExpression("attribute_not_exists(pk)")
        .build());
} catch (ConditionalCheckFailedException duplicate) {
    log.info("event already recorded key={}", idempotencyKey);  // not an error
}
```

## Forward-only status change

A late or repeated event must not move a record backwards.

```java
dynamoDb.updateItem(UpdateItemRequest.builder()
    .tableName(tableName)
    .key(Map.of("pk", AttributeValue.fromS(id)))
    .updateExpression("SET #s = :next, updatedAt = :now")
    .conditionExpression("#s = :expected")
    .expressionAttributeNames(Map.of("#s", "status"))
    .expressionAttributeValues(Map.of(
        ":next", AttributeValue.fromS("INDEXED"),
        ":expected", AttributeValue.fromS("RECEIVED"),
        ":now", AttributeValue.fromS(Instant.now().toString())))
    .build());
```

Catch `ConditionalCheckFailedException` here too, then read the item to
decide: already at or past `INDEXED` means done; anything else is a real
conflict to log and send to the failure path.

## S3: read a specific version, presign a download

```java
GetObjectRequest request = GetObjectRequest.builder()
    .bucket(bucket).key(key).versionId(versionId)      // the version from the event
    .build();
try (ResponseInputStream<GetObjectResponse> in = s3.getObject(request)) {
    process(in);                                       // stream; do not load large files into memory
}

// S3Presigner is also built once and reused.
PresignedGetObjectRequest presigned = s3Presigner.presignGetObject(
    GetObjectPresignRequest.builder()
        .signatureDuration(Duration.ofMinutes(5))
        .getObjectRequest(r -> r.bucket(bucket).key(key))
        .build());
```

Listing: the `listObjectsV2Paginator` iterates every page. Always pass a
prefix, and stop early when you have what you need.

## Errors and logging

- Catch the service exception you can act on (`ConditionalCheckFailedException`,
  `NoSuchKeyException`), not `Exception`. Let the rest reach the failure path.
- For an `AwsServiceException`, log `e.statusCode()`,
  `e.awsErrorDetails().errorCode()` and `e.requestId()`. Never log the request
  or response body, object contents or headers.
- The SDK already retries throttling and 5xx errors. Do not wrap calls in a
  second retry loop unless the module has an agreed pattern.
