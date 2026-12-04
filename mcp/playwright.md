# Playwright MCP

## What it does

Lets Claude drive a browser step by step: open, click, type and check. It reads
the page structure (the accessibility tree), not only pictures. It is useful for
trying a user journey before writing an automated test.

## You need

Node.js 20 or newer.

## Set up

```bash
claude mcp add playwright -- npx -y @playwright/mcp@latest --isolated
claude mcp list
```

- `--isolated` keeps nothing on disk after the browser closes.
- Add `--headless` to run without a visible window.

## Example

```text
Use Playwright to open http://localhost:4200, add a product to the cart and
check that the cart shows 1 item. Then write a Playwright test for these steps.
```

For writing the final test files, you can also use the `ui-test-writer` agent.

## Be careful

Playwright MCP is not a security boundary, and some of its tools can run code
on your machine. Use it only with sites you trust, such as your own app.

Details: <https://github.com/microsoft/playwright-mcp>
