# Loop

## What is a loop?

`/loop` is a Claude Code command that runs the same prompt again and again. You
can give a fixed time, or let Claude choose when to check next.

## Why use it?

- You do not have to keep asking "is it done yet?".
- Claude checks, reports, and can stop when the work is finished.

## What problem does it solve?

**Problem:** you start a deployment in Jenkins and refresh the page every few
minutes. Or you forget, and find a failed deployment an hour later.

**Solution:** a loop checks the job every few minutes and tells you whether it
succeeded or failed.

## Files in this folder

| File | What it does |
| --- | --- |
| `check-jenkins-deploy.md` | Checks whether a Jenkins deployment is done |

These files are examples. `install.sh` does not install this folder.

## How to use `/loop`

| You type | What happens |
| --- | --- |
| `/loop 5m check the build` | Runs every 5 minutes |
| `/loop check the build` | Claude chooses the delay each time |
| `/loop 5m` | Runs your `loop.md` every 5 minutes |

The shortest interval is 1 minute. The loop works only while Claude Code is
running. A repeating task also expires after some days.

To stop it, ask: `cancel the deploy check loop`. For a loop without a fixed
time, you can also press `Esc` on an empty prompt.

## How to create one

1. Write a Markdown file that says: what to check, how to check it, what
   "done" means, and when to stop.
2. Keep it read-only. A loop runs many times without you watching.
3. To use it with plain `/loop`, save it as `.claude/loop.md` in a repository,
   or `~/.claude/loop.md` for all your work. The repository file wins.

## Example: check a Jenkins deployment

**Set up once.** Create a Jenkins API token (your Jenkins user page). In your
own terminal, not in the Claude chat, add this line to `~/.netrc`:

```text
machine jenkins.example.com login YOUR_USER password YOUR_API_TOKEN
```

Then protect the file and set the address before you start Claude Code:

```bash
chmod 600 ~/.netrc
export JENKINS_URL="https://jenkins.example.com"
```

**Copy the example** into the repository you deploy, and put your job name in
both places where it says `REPLACE_WITH_JOB_NAME`:

```bash
mkdir -p .claude
cp ~/claude-playbook/loop/check-jenkins-deploy.md .claude/loop.md
```

For a job inside a Jenkins folder, the path is `job/<folder>/job/<name>`.

**Start the loop:**

```text
/loop 3m
```

**What you see:**

```text
Build #42: still building
Build #42: still building
Build #42: SUCCESS - https://jenkins.example.com/job/order-service/42/
```

Claude Code may ask you to approve the `curl` command. Check that it is a read
request to your Jenkins before you approve.

`lastBuild` is the newest build. If your deployment is still waiting in the
queue, that is the previous one, so check the build number.
