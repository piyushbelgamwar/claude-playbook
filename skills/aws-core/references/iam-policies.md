# IAM policies

Contents: authoring checklist · example policy · KMS · cross-account · bucket
TLS · PassRole · validation

## Checklist for a new or changed policy

```
- [ ] Every action maps to an SDK call in the code (name the call next to it in the review)
- [ ] Resources are specific ARNs (bucket/prefix/*, one table, one queue); no "*"
- [ ] Account ids, regions and names come from substitutions, not literals
- [ ] One role per function or task; no shared "lambda-role"
- [ ] KMS decrypt is granted when the bucket, queue or table uses a customer key
- [ ] Cross-account access is granted on both sides
- [ ] Conditions narrow it further where they can (prefix, ViaService, SecureTransport)
```

## Example: read one prefix, record once, consume one queue

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ReadIncomingObjects",
      "Effect": "Allow",
      "Action": ["s3:GetObject", "s3:GetObjectVersion"],
      "Resource": "arn:aws:s3:::${IncomingBucket}/incoming/*"
    },
    {
      "Sid": "RecordEventOnce",
      "Effect": "Allow",
      "Action": ["dynamodb:PutItem", "dynamodb:UpdateItem", "dynamodb:GetItem"],
      "Resource": "arn:aws:dynamodb:${AWS::Region}:${AWS::AccountId}:table/${EventTable}"
    },
    {
      "Sid": "ConsumeOrderQueue",
      "Effect": "Allow",
      "Action": ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"],
      "Resource": "arn:aws:sqs:${AWS::Region}:${AWS::AccountId}:${OrderQueue}"
    }
  ]
}
```

The `${...}` placeholders stand for whatever the repo's IaC uses
(CloudFormation substitutions, Terraform references, CDK tokens).
`s3:GetObjectVersion` is needed only when the code passes a `versionId`.

## KMS

A bucket, queue or table encrypted with a customer managed key also needs
`kms:Decrypt` (and `kms:GenerateDataKey` for writers) on that key ARN. Narrow
it with the `kms:ViaService` condition so the key is usable only through that
service. The key policy must allow the role as well.

## Cross-account

Access between accounts needs both an identity policy on the caller's role and
a resource policy on the target (bucket policy, queue policy, topic policy, KMS
key policy). Adding one side only gives `AccessDenied`. A new cross-account
path is an infrastructure decision: flag it rather than adding it.

## Bucket policies: TLS only

```json
{
  "Sid": "DenyInsecureTransport",
  "Effect": "Deny",
  "Principal": "*",
  "Action": "s3:*",
  "Resource": ["arn:aws:s3:::${Bucket}", "arn:aws:s3:::${Bucket}/*"],
  "Condition": { "Bool": { "aws:SecureTransport": "false" } }
}
```

## iam:PassRole

Scope `iam:PassRole` to the exact role ARN and add the `iam:PassedToService`
condition (for example `lambda.amazonaws.com` or `states.amazonaws.com`).
`iam:PassRole` on `*` lets the holder run code as any role: stop and ask.

## Validation

IAM Access Analyzer policy validation and `terraform plan` / `cdk diff` run in
the pipeline or by the developer, because they call AWS. Write the policy,
explain each statement in the MR description, and leave validation to them.
