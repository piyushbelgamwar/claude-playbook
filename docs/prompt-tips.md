# Prompt tips

Good prompts give Claude the outcome, the constraints, and a place to start.
Vague prompts burn budget on retries.

## Good versus bad

Bad: `fix the bugs`  
Good: `The logout button on the header does not clear the session cookie.
Reproduce from the failing Playwright spec, fix the Angular service, and
add a regression test.`

Bad: `add an API`  
Good: `Add POST /api/orders/{id}/cancel to the order-service. It should
move a CREATED order to CANCELLED, return 409 if it is already shipped,
and follow the existing ProblemDetail error format. Include a @WebMvcTest
and a service test.`

Bad: `refactor this`  
Good: `In payment.component.ts, extract the status-colour mapping into a
pure function so the template can stay OnPush. Do not change behaviour.
Keep the PR to that component and its unit test.`

Bad: `make it more secure`  
Good: `Review the new S3 upload endpoint for presigned URL TTL, encryption,
and IAM. Do not change code yet; list findings against CLAUDE.md.`

A useful prompt usually includes:

- The outcome, in one or two sentences
- The module or files to start from
- Constraints (do not change the API, keep the PR small, Java 17, OnPush)
- How you will know it is done (tests to run, behaviour to see)

## Commands and modes

- `/plan` (or Plan Mode) first for anything non-trivial. Approve the plan
  before coding. This is the single best way to cut wasted retries.
- `/clear` when you switch tasks. Old context is expensive and distracting.
- `/compact` when a long session is still on the same task but the context
  is getting heavy. Project `CLAUDE.md` is reloaded after compact.
- Use `/new-component`, `/new-endpoint`, `/write-tests`, `/fix-a11y`,
  `/review-mr`, and `/explain-module` instead of inventing a fresh prompt
  for those jobs.
- Ask Claude to use the `code-reviewer`, `ui-test-writer`,
  `java-test-writer`, or `aws-security-reviewer` subagent when that is the
  job; they keep large searches out of your main session.

## Habits that keep quality high

- Point at a nearby file that is already a good example.
- Say what not to do (`do not add a new state library`, `do not scan
  DynamoDB`, `do not log the email`).
- After a correction you expect to need again, propose a short addition
  to this repo or to the module's `CLAUDE.md` via an MR. Do not keep
  re-teaching the same rule in chat.
- If Claude drifts, stop and re-plan; do not pile on follow-up patches
  in a dirty session.
