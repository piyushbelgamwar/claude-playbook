# Plugin and service baseline

Contents: scope and precedence · authentication · rate limiting · CORS ·
request limits and correlation id · logging and metrics · example

Plugins marked *Enterprise* need Kong Gateway Enterprise. Check what the
team's gateway runs before choosing one.

## Scope and precedence

A plugin can be global, or attached to a service, route, consumer or consumer
group. When the same plugin is configured at several scopes, the most specific
combination wins (consumer + route + service beats route, which beats
service, which beats global). Before adding a route-level plugin, look for a
global or service-level one that it would override.

## Authentication

| Need | Plugin | Notes |
|---|---|---|
| Machine clients with a key | `key-auth` | Set `hide_credentials: true` so the key is not passed upstream; keys come from vault or `DECK_` variables, never the file |
| Tokens from the team's identity provider | `openid-connect` (*Enterprise*) or `jwt` | `jwt` verifies signatures and `exp`; it does not fetch keys from an IdP |
| Restrict a route to some consumers | `acl` with `allow` groups | Pair with an auth plugin; `acl` alone identifies nobody |
| Client certificates | `mtls-auth` (*Enterprise*) | |

No route is unauthenticated without a reviewed reason recorded in the MR.

## Rate limiting

`rate-limiting` keeps counters according to `policy`:

| Policy | Counters | Use when |
|---|---|---|
| `local` (default) | In each node's memory | One node, or approximate limits are fine (each node enforces its own limit, so N nodes allow about N times the limit) |
| `redis` | Shared in Redis | Several nodes must enforce one limit |
| `cluster` | In Kong's database | Not available in DB-less mode; every request reads and writes the database |

`rate-limiting-advanced` (*Enterprise*) adds sliding windows, several limits
and Redis Cluster or Sentinel. Set `limit_by` deliberately (consumer,
credential, IP, header) and return 429 with the standard headers.

## CORS

```yaml
- name: cors
  config:
    origins: ["https://app.example.org"]   # explicit list; never "*" with credentials
    methods: ["GET", "POST"]
    headers: ["Authorization", "Content-Type"]
    credentials: true
    max_age: 3600
```

## Request limits and correlation id

- `request-size-limiting` on every public route, sized to the largest real
  request.
- `correlation-id` with `header_name` set to the team's correlation header and
  `echo_downstream: true`, so a request can be traced from gateway logs into
  the service.

## Logging and metrics

- Logging plugins (`http-log`, `file-log`, `tcp-log` and the like) serialise
  request and response metadata, including headers. Check that tokens, API
  keys and cookies are not in what is shipped; never log bodies.
- `prometheus` (or the team's OpenTelemetry setup) for request counts and
  latency. Per-consumer labels can explode metric cardinality: enable them
  only where needed.

## Example: one service, one route, a team baseline

```yaml
services:
  - name: orders
    url: https://orders.internal.example:8443
    connect_timeout: 2000
    read_timeout: 10000
    write_timeout: 10000
    retries: 0                  # POST /orders creates an order: do not re-send it
    routes:
      - name: orders-public
        paths: ["/orders"]
        protocols: ["https"]
        strip_path: false       # the upstream expects /orders
        plugins:
          - name: key-auth
            config:
              hide_credentials: true
          - name: rate-limiting
            config:
              minute: 600
              policy: redis
              limit_by: consumer
              redis:
                host: ${{ env "DECK_REDIS_HOST" }}
                password: ${{ env "DECK_REDIS_PASSWORD" }}
          - name: request-size-limiting
            config:
              allowed_payload_size: 1   # megabytes
```
