# Run a Kong change locally

Use this when the change affects routing, authentication or plugin behaviour.
A local DB-less Kong loads the file at start-up; nothing reaches a shared
gateway. Needs Docker.

## 1. Render the file with dummy values

decK resolves `${{ env "DECK_..." }}` itself; Kong does not. Render a local
copy with **dummy** values, and keep it out of git:

```bash
export DECK_REDIS_HOST=127.0.0.1 DECK_REDIS_PASSWORD=dummy-local-only
deck file render --populate-env-vars kong.yaml -o .kong-local.yaml
grep -qx '.kong-local.yaml' .gitignore || echo '.kong-local.yaml' >> .gitignore
```

Never render with real secrets: `--populate-env-vars` writes the values into
the output file.

## 2. Start Kong in DB-less mode

```bash
docker run --rm -d --name kong-local \
  -e KONG_DATABASE=off \
  -e KONG_DECLARATIVE_CONFIG=/kong/kong.yaml \
  -e KONG_PROXY_LISTEN="0.0.0.0:8000, 0.0.0.0:8443 ssl" \
  -e KONG_ADMIN_LISTEN=0.0.0.0:8001 \
  -v "$PWD/.kong-local.yaml:/kong/kong.yaml:ro" \
  -p 127.0.0.1:8000:8000 -p 127.0.0.1:8443:8443 -p 127.0.0.1:8001:8001 \
  <team Kong image>:<team version>
docker logs kong-local 2>&1 | tail -20      # a bad file fails here, with the key that Kong rejected
```

Ports are bound to `127.0.0.1` so the Admin API is not exposed on the
network. If Kong refuses to start, its log names the entity or key it
rejected: fix the source file, render again, restart.

## 3. Call the routes

```bash
curl -sk -o /dev/null -w '%{http_code}\n' https://localhost:8443/orders           # expect 401 without a key
curl -sk -o /dev/null -w '%{http_code}\n' -H 'apikey: <local test key>' https://localhost:8443/orders
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8000/orders             # 426 on an https-only route
curl -s http://localhost:8001/routes | jq '.data[].name'                           # local Admin API: read-only checks
```

`-k` accepts Kong's default self-signed certificate; use it only against this
local container.

Upstreams that exist only inside the company network will return 502 or 503
locally; that still proves the route, auth and plugins in front of them. For a
fuller test, point the service at a local stub with a separate local file.

## 4. Optional: diff against the local Kong

`deck gateway diff` needs a database-backed Kong to compare against. With
DB-less, restarting with the new file is the test. Leave diffs against shared
gateways to the developer or the pipeline.

## 5. Clean up

```bash
docker stop kong-local
rm -f .kong-local.yaml
```
