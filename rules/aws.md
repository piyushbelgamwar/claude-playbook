---
paths:
  - "**/*.tf"
  - "**/*.tfvars"
  - "**/template.yml"
  - "**/template.yaml"
  - "**/cdk/**"
  - "**/*policy*.json"
  - "**/*Aws*.java"
  - "**/*S3*.java"
  - "**/*Dynamo*.java"
  - "**/*OpenSearch*.java"
  - "**/*Iam*.java"
---

# AWS rules

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

- Least-privilege IAM. New policies are scoped to the actions and resources
  required. No wildcard `*` on actions or resources in new policies without
  review. Prefer task, pod, or instance roles over long-lived users.
- Never hardcode credentials, access keys, secret keys, or session tokens.
  Use the default credential chain and IAM roles. Do not check in
  `~/.aws/credentials` or similar files.
- Use AWS SDK v2 (`software.amazon.awssdk.*`) for new Java code, consistent
  with the module. Configure clients as Spring beans with explicit regions
  and timeouts.
- S3: enable encryption (SSE-S3 or SSE-KMS, matching the module). Block
  public access unless a public object is an explicit, reviewed requirement.
  Use short-lived presigned URLs for client uploads or downloads; do not
  proxy large objects through the service if presigning is the established
  pattern. Set sensible prefixes and lifecycle rules when adding buckets or
  key layouts.
- DynamoDB: design partition and sort keys for the query patterns you have.
  Do not add `Scan` in production code paths. Use `Query`, and add a GSI
  only when a new access pattern requires it. Keep item size and hot-key
  risk in mind. Use conditions for safe writes.
- OpenSearch: define explicit index names and mappings; do not rely on
  dynamic mapping for new indexes. Use bulk APIs for ingest. Avoid wildcard
  deletes and unbounded queries. Treat query input as untrusted.

## DynamoDB and OpenSearch: event-driven write patterns

- DynamoDB: make handler writes idempotent with a **conditional put** (`attribute_not_exists(pk)`) or a versioned update condition, and treat `ConditionalCheckFailedException` as "already done", not as an error. Let item status move forward only (state transitions checked in the condition expression) so a late or duplicated event cannot move it backwards. Prefer deterministic keys derived from the event (bucket + key + version id, or an event id) over random ids.
- OpenSearch: use the document's stable id as `_id` and `index` (overwrite) or `update` with `doc_as_upsert`, so a re-run produces the same index state; do not let OpenSearch generate ids for documents a pipeline may re-send. Send `_bulk` batches (5 to 15 MB, tuned by measurement), check **per-item** results (a 200 can contain item failures), retry only retryable item errors (429, 503) with backoff, and send the rest to a DLQ.
- Reindex through **aliases**: read and write via an alias (`documents` -> `documents-v7`); to change a mapping create a new versioned index, reindex, switch the alias atomically (one `_aliases` call with remove+add), and keep the old index until verified. Never change a live mapping in place or delete an index an alias still points to.
- Give every writer its own role and, where several components write to one index, a clear field ownership (for example a metadata writer and a text writer), so partial updates do not overwrite each other. Search and dashboard users get read-only roles.
- AWS CLI commands (and `curl`/`wget` to `*.amazonaws.com`, which is how OpenSearch is reached over HTTP) need approval in a Claude session (`ask`), and repos can deny them outright. Do not work around a denial; ask the user to run the command.
