---
name: kong-gateway
description: Team workflow for Kong Gateway configuration kept in a repo - decK state files (kong.yaml), services, routes, plugins, consumers, select_tags ownership, vault references and decK environment substitution, plus Kong Ingress Controller resources. Use when editing decK or Kong YAML, adding or changing a route or plugin on Kong, generating Kong config from an OpenAPI spec, testing Kong config locally, or reviewing a Kong change before the pipeline syncs it.
---

# Kong Gateway (decK)

This skill covers Kong configuration that lives in a repo and reaches a
gateway through the team's pipeline. If the repo has project rules
(`.claude/rules/<project>-*.md`), they win.

## Ground rules

- **No changes to a shared gateway from this session.** Never run
  `deck gateway sync`, `deck gateway apply` or `deck gateway reset` (or the
  older `deck sync` / `deck reset`) against anything but a local Kong you
  started yourself, and never send `POST`/`PUT`/`PATCH`/`DELETE` to a Kong Admin
  API. The shared settings ask before `sync`/`apply` and deny `reset`. The
  pipeline syncs after review.
- **Read-only commands against a shared gateway need the developer's
  approval** too (`deck gateway diff`, `validate`, `dump`, `ping`): they use
  admin credentials. Prefer writing the command for the developer to run.
- **No secrets in the file.** Credentials, API keys, JWT secrets, client
  secrets and Redis passwords come from vault references (`{vault://...}`) on
  referenceable fields, or from decK substitution `${{ env "DECK_..." }}`.

## Workflow: change Kong config

Copy this checklist into your reply and tick it off:

```
- [ ] 1. Found the repo's layout: which file owns which entities, and its _info.select_tags
- [ ] 2. Made the change in that file (or generated it from OpenAPI and fitted it in)
- [ ] 3. deck file validate passes
- [ ] 4. deck file lint passes (if the repo has a ruleset)
- [ ] 5. Ran it on a local Kong and called the route (if the change affects behaviour)
- [ ] 6. Wrote the diff command for the developer or pipeline, and what the diff should show
```

1. **Layout and ownership.** `deck gateway sync` deletes every entity in its
   scope that is not in the file. The scope is the file's
   `_info.select_tags`: keep them, never remove them, and never pass
   `--select-tag` on the command line instead. A file that references an
   entity owned by another file (a consumer group, a shared upstream) needs
   `default_lookup_tags`, or the sync fails with "not found". Details:
   [references/deck-workflow.md](references/deck-workflow.md).
2. **Change.** Follow the plugin and service baseline in
   [references/plugin-baseline.md](references/plugin-baseline.md). Starting
   from an OpenAPI spec: `deck file openapi2kong -s openapi.yaml -o generated.yaml`,
   then fit the result into the existing file's names, tags and split.
   Generated output is scaffolding, not the final file.
3. **Offline validation:** `deck file validate kong.yaml` (schemas only, no
   gateway needed). Export dummy values for any `DECK_` variables the file
   uses first. Fix and repeat until it passes.
4. **Lint:** `deck file lint -s kong.yaml <ruleset.yaml>` when the repo has a
   governance ruleset.
5. **Local run** for routing, auth or plugin behaviour:
   [references/local-run.md](references/local-run.md).
6. **Hand-off.** Give the exact `deck gateway diff kong.yaml` command for the
   target environment and say which entities it should show as created,
   updated or deleted. Anything else in the diff is a reason to stop. After
   the pipeline syncs, the same diff should show no changes.

## Service and route defaults to set on purpose

- Services default to 60 s connect, read and write timeouts and **5 retries**.
  Retries re-send the request after a connection failure or timeout: for an
  upstream that is not idempotent (a `POST` that creates something), set
  `retries` deliberately, usually low or `0`, and set timeouts from the
  upstream's real latency.
- Routes strip the matched path by default (`strip_path: true`) and do not
  preserve the host (`preserve_host: false`). Check what the upstream expects.
- Regex paths start with `~` in Kong 3.x; prefer plain prefix paths.
- Serve routes over `https` only, and use TLS to the upstream with
  verification where the upstream supports it.

## Kong Ingress Controller

In a Kubernetes repo the same configuration is expressed as `KongPlugin`,
`KongClusterPlugin` and `KongConsumer` resources plus `konghq.com/*`
annotations on Ingress or Gateway API routes. Keep the repo's existing style;
`deck file kong2kic` converts a decK file when a migration is the task.

## Kong's own skills (optional, team decision)

Kong publishes a Claude Code plugin with deeper decK, Terraform and Konnect
skills and a hosted Konnect MCP server:

```
/plugin marketplace add kong/ai-marketplace
/plugin install kong-konnect@ai-marketplace
```

It is third-party content that can auto-update, and its MCP server can act on
Konnect. Champions review it before anyone enables it for team repos, and the
MCP server is never pointed at production without approval. This skill's
ground rules still apply when it is installed.

## Which Kong image and version

Kong stopped publishing open-source Gateway images after 3.9; `kong/kong-gateway`
is the Enterprise image. Use the same image and version as the team's
environments for local runs. *Team decision to confirm:* the image, version,
and whether a licence is needed for local use.
