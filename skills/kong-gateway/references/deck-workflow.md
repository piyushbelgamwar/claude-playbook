# decK workflow

Contents: commands by risk · select_tags and lookups · environment
substitution · OpenAPI generation · dumps

## Commands by risk

| Command | Touches a gateway? | From this session |
|---|---|---|
| `deck file validate kong.yaml` | No (schemas only) | Run freely |
| `deck file lint -s kong.yaml ruleset.yaml` | No | Run freely |
| `deck file openapi2kong -s openapi.yaml -o out.yaml` | No | Run freely |
| `deck file render kong.yaml -o out.yaml` | No | Run freely (see substitution below) |
| `deck file add-plugins`, `deck file patch` | No | Run freely; review the output |
| `deck gateway ping` / `validate` / `diff` | Reads, with admin credentials | Local Kong: freely. Shared gateway: the developer runs it |
| `deck gateway dump -o file.yaml` | Reads, writes a local file that may contain secrets | Local only; shared gateway: developer, with `--sanitize` |
| `deck gateway sync` / `apply` | **Writes** | Local Kong you started only; otherwise never |
| `deck gateway reset` | **Deletes everything** | Never (denied in settings) |

Connection settings come from flags or `DECK_` environment variables (any flag
works as an environment variable: replace `-` with `_`, uppercase it and
prefix `DECK_`, for example `DECK_KONG_ADDR`). Never write an admin token into
a command line that ends up in shell history or a file.

## select_tags: why a sync can delete other teams' routes

A sync makes the gateway match the file *within its scope*. With no
`select_tags`, the scope is the whole gateway (or workspace), so a file that
holds only your service deletes everyone else's.

```yaml
_format_version: "3.0"
_info:
  select_tags:
    - team-orders            # every entity in this file gets this tag, and sync only manages tagged entities
services:
  - name: orders
    url: https://orders.internal.example:8443
    routes:
      - name: orders-public
        paths: ["/orders"]
        protocols: ["https"]
```

- Keep the tags in the file. Kong's docs advise against passing
  `--select-tag` to `diff` and `sync` instead.
- One file, one set of tags: you cannot sync half of a file.
- Referencing something another file owns (a consumer group, a shared
  certificate) needs `_info.default_lookup_tags` naming that owner's tags.

## Environment substitution

```yaml
plugins:
  - name: rate-limiting
    config:
      minute: 600
      policy: redis
      redis:
        host: ${{ env "DECK_REDIS_HOST" }}
        password: ${{ env "DECK_REDIS_PASSWORD" }}
```

- decK only substitutes variables whose names start with `DECK_`, and every
  decK command that reads the file fails if one it references is unset. Offline
  (`deck file validate`, `render`), export dummy values first.
- Substitution happens in decK, not in Kong. A file loaded straight into Kong
  (DB-less) still contains the `${{ ... }}` text: render it first (see
  `local-run.md`).
- Kong vault references (`{vault://env/redis-password}`) are resolved by Kong
  at runtime, only on fields the plugin marks as referenceable. Prefer them
  for secrets when the team's Kong supports them.

## OpenAPI to Kong

```bash
deck file openapi2kong -s openapi.yaml -o generated.yaml
```

The output names services and routes from the spec and can carry ids. Copy
what you need into the owned file, keep the repo's existing names (renaming an
entity is a delete plus a create on sync), add the file's tags, then validate.
Apply team plugins with `deck file add-plugins` or by hand, consistently with
the rest of the file.

## Dumps

`deck gateway dump` exports live configuration, including consumer
credentials unless you pass `--skip-consumers` or `--sanitize`. A dump is for
inspection: do not commit it or overwrite the repo's file with it.
