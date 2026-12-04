# Check whether a Jenkins deployment is done

Check the deployment job below and report its state. Only read from Jenkins.

- Job: `REPLACE_WITH_JOB_NAME`
- Build number: `lastBuild` (replace with a number to follow one build)

## Steps

1. Run exactly one request. `JENKINS_URL` is set in the environment and the
   login comes from `~/.netrc`:

   ```bash
   curl -sS --fail --netrc "$JENKINS_URL/job/REPLACE_WITH_JOB_NAME/lastBuild/api/json?tree=number,result,building,timestamp,url"
   ```

2. Read the answer:

   | Answer | Meaning | What to do |
   | --- | --- | --- |
   | `building` is `true` | Still running | Say so in one line and keep looping |
   | `result` is `SUCCESS` | Deployment done | Report it and stop the loop |
   | `result` is `FAILURE`, `ABORTED` or `UNSTABLE` | Not successful | Report it with the build URL and stop the loop |
   | anything else | Unknown | Report what you got and keep looping |

3. Report like this: `Build #42: SUCCESS - <build url>`

## Rules

- Never start, stop, retry or approve a build. Send no `POST` request.
- Never read, print or ask for the password or API token, or open `~/.netrc`.
- If the request fails (login, network, wrong job name), report the error and
  stop the loop. Do not try another way to get in.
- If it is still building after 30 minutes, tell me and stop the loop.
