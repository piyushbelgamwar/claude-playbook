# MCP

## What is MCP?

MCP (Model Context Protocol) is a standard way to give Claude **new tools**. An
MCP server is a small program that connects Claude to something outside your
code: a browser, a ticket system, a database.

Without MCP, Claude can read files and run commands. With a browser MCP server,
it can also open your page, click, and read the errors.

## What problem does it solve?

**Problem:** the button on your page does nothing. You copy the console error
into the chat, then a screenshot, then the network response, again and again.

**Solution:** Claude opens the page itself and reads the console and network
requests.

## Browser tools in this folder

| Guide | Use it when | Setup |
| --- | --- | --- |
| [chrome.md](chrome.md) | You want Claude to use **your** Chrome, with your logins | `claude --chrome` and an extension |
| [devtools.md](devtools.md) | You are **debugging**: console, network, speed | MCP server |
| [playwright.md](playwright.md) | You are **testing** a user journey, step by step | MCP server |

Start with one. Every server you add uses some context.

## How to add an MCP server

```bash
claude mcp add <name> -- <command to start the server>
claude mcp list              # is it connected?
claude mcp remove <name>     # take it away
```

Inside a session, type `/mcp` to see the servers.

| Scope | Who gets it | Add with |
| --- | --- | --- |
| `local` (default) | You, in this project | nothing |
| `user` | You, in all projects | `--scope user` |
| `project` | Everyone who has the repository, through `.mcp.json` | `--scope project` |

[mcp.example.json](mcp.example.json) shows a project `.mcp.json`. Copy it to the
root of a repository as `.mcp.json`. Claude Code asks you to approve it the
first time. `install.sh` does not install anything from this folder.

## Safety rules

- Claude sees what the browser shows. Do not open pages with real customer data
  or personal information.
- Use test accounts and test environments, not production.
- A web page can contain text that tries to instruct Claude. Check what it does.
- Never put passwords or tokens in `.mcp.json`. Use `${VARIABLE_NAME}`.
- Add only servers you trust. For a team, fix the version number instead of
  `@latest`.
