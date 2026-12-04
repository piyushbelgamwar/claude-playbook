# Claude in Chrome

## What it does

Lets Claude use your own Chrome window: open pages, click, type, take
screenshots and read the console. It uses your existing logins. You set it up
with a browser extension, not with `claude mcp add`.

## You need

- Chrome, Edge or another Chromium browser
- The "Claude in Chrome" extension from the Chrome Web Store
- A Claude Pro, Max, Team or Enterprise plan, signed in with `/login`
  (an API key does not work)
- It is not supported in WSL, or through Bedrock or similar cloud platforms

## Set up

```bash
claude --chrome
```

Inside a session, `/chrome` shows the status and can reconnect.

## Example

```text
Open http://localhost:4200, fill in the login form with the test user,
click Sign in, and tell me if any error appears in the console.
```

## Be careful

Claude acts as **you** in the sites you are signed in to. Do not leave it on
production, banking or mail pages. It pauses for logins and CAPTCHAs.

Details: <https://code.claude.com/docs/en/chrome>
