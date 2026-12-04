# Chrome DevTools MCP

## What it does

Gives Claude the information you see in Chrome DevTools: console messages,
network requests, screenshots and performance traces.

## You need

Node.js (current LTS) and a current Google Chrome.

## Set up

```bash
claude mcp add chrome-devtools -- npx -y chrome-devtools-mcp@latest --isolated --no-usage-statistics
claude mcp list
```

- `--isolated` uses a temporary browser profile, not your everyday one.
- `--no-usage-statistics` stops usage statistics being sent to Google.
- Performance tools may send page addresses to Google. Add
  `--no-performance-crux` to stop that, especially for internal addresses.

## Examples

```text
Open http://localhost:4200/orders. The list is empty. Check the console and
network requests and tell me why.
```

```text
Record a performance trace of the home page and tell me the three biggest
reasons it loads slowly.
```

Details: <https://github.com/ChromeDevTools/chrome-devtools-mcp>
