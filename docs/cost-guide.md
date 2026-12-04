# Staying within $70 a month

Each teammate has a Claude Code budget of up to $70 per month. The habits
below keep routine UI and service work on Sonnet, and reserve expensive
context and models for work that needs them.

## Choose the model on purpose

- The shared `settings.json` defaults the model to **Sonnet**. Leave it
  there for implementation, tests, reviews, and most debugging.
- Switch to **Opus** only for hard design, tricky incident debugging, or
  a review that truly needs deeper reasoning. Switch back when that step
  is done (`/model sonnet`).
- Do not use a more expensive model because a prompt was vague. Tighten
  the prompt or start a new session instead.

## Keep the context small

- One task per session. Run `/clear` when you start something else.
- Start with `/plan` or Plan Mode so Claude is not exploring and coding
  in circles.
- Be specific about files and modules. A pointed request is cheaper than
  a repo-wide search.
- Run `/compact` on a long session that is still on the same task, rather
  than pasting the same instructions again and again.
- Prefer the specialist subagents for large reviews or test writing.
  They work in their own context and return a summary.

## Watch the spend

- Run `/cost` at the end of a day, and once a week in the team channel.
- If someone is consistently high, look at session length, model choice,
  and whether they are clearing between tasks, not at "using Claude too
  much" in general.
- Share prompt wins that got the job done in one pass. The cheapest
  session is the one that does not have to be repeated.

## What not to do

- Do not paste large secrets, data dumps, or unrelated logs into the
  session.
- Do not keep a week-old session alive and keep asking new questions of
  it.
- Do not retry a failing approach more than a couple of times; re-plan.
- Do not turn on Opus as a personal default in your own settings.
