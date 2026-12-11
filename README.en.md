# orchestra-harness

[한국어 README](README.md) · the skills and templates are written in Korean.

> **Start a project, then put it on a loop that agents keep running.**
> The main session only conducts. Making and verifying are done by different agents, and when one lap ends the next one starts.

A Claude Code plugin · 7 skills · 5 role agents · 2 hooks · MIT

The destination is not a single deliverable. It is a **loop that keeps turning**: the working assumption is that results are limited less by the model than by how fast one lap goes around.

## At a glance

```mermaid
flowchart LR
    A["1 Ask"] --> B["2 Plan"] --> C["3 Assign"] --> D["4 Set up the loop"]
    D --> Q["Pick a task"]
    subgraph LOOP ["5 One lap, again and again"]
        direction LR
        Q --> M["Make"] --> V["Verify"] --> L["Log"] --> U["Grow the rubric"] --> N["Queue next"]
        N --> Q
    end
```

Setup happens once. Laps keep going.

| | Skill | What it does | Leaves behind |
|---|---|---|---|
| 1 Ask | `interview` | Looks up facts itself, asks the user only for decisions | `context/agreement.md` |
| 2 Plan | `plan` | Turns goal and constraints into documents and a folder skeleton | `PLAN.md` `CLAUDE.md` |
| 3 Assign | `roles` | Decides who makes and who verifies | role table in `CLAUDE.md` |
| 4 Set up the loop | `loop` | Defines one lap, the rubric, the task queue, autonomy limits, stop conditions | `LOOP.md` `loop/` |
| 5 One lap | `lap` | One task from the queue → make → verify → log → update rubric → queue next | `loop/log.md` `loop/REPORT.md` |
| Hand off | `handoff` | When stopping or when the session ends | `HANDOFF.md` |

Not sure where you are? Call `start`. It looks at the folder and tells you the stage.

## How one lap works

- **State lives in files, not in the session.** `loop/queue.md` holds tasks (`PROPOSED → READY → RUNNING → DONE | BLOCKED | DROPPED`), `loop/rubric.md` holds the versioned acceptance criteria, `loop/log.md` is append-only, `loop/REPORT.md` puts whatever is waiting for a human at the top.
- **The maker never judges its own work.** A different agent checks the output against the rubric and writes `VERDICT: PASS | FIX | BLOCK` on the first line of its review. `FIX` gets one repair round, then everyone re-verifies.
- **The rubric grows.** When verification finds something the rubric missed, the loop adds an item and bumps the version. Lowering the bar needs human approval.
- **The loop stops in two cases only:** a `loop/STOP` file exists, or no runnable `READY` task is left. A human approves by editing a `PROPOSED` task to `READY`.
- **Submitting, publishing, deploying, paying and deleting stay with the user.** The loop prepares and then marks the task `BLOCKED`.

Three ways to keep it turning:

| How | When | Command |
|---|---|---|
| One lap by hand | The first few laps | `/orchestra-harness:lap` |
| Inside a session | While you watch | `/loop /orchestra-harness:lap` (Claude Code's built-in repeat command) |
| Scheduled, outside a session | Overnight | cron or launchd runs `loop/tick.sh <project folder>` |

## Install

```
/plugin marketplace add KoJiHyeok/orchestra-harness
/plugin install orchestra-harness@orchestra-harness
```

Then, in an empty folder: `/orchestra-harness:start`

## What this plugin runs on your machine

- **A PreToolUse hook on every Bash call** (`hooks/git-add-guard.js`, needs Node.js). It blocks bulk staging that does not name its target repository: `git add -A`, `git add .`, `git commit -a`. `git -C /absolute/path add -A` and explicit file paths pass. Turn it off with `ORCHESTRA_GIT_GUARD=off` in the environment Claude Code starts from.
- **`scripts/tick.sh`** runs only if you schedule it yourself. It calls `claude -p "/orchestra-harness:lap"` in the project folder you pass, with a lock, a time limit and an optional daily cap.
- **`scripts/pane.sh`** runs only if you use [herdr](https://herdr.dev) panes.
- **A PreToolUse hook on Agent calls** (`hooks/cross-model-nudge.js`). When the Antigravity CLI (`agy`) is on PATH and a verifier or judge agent is being launched, it adds a note asking the orchestrator to give one verifier seat to a different model family. It never blocks. Turn it off with `ORCHESTRA_CROSS_NUDGE=off`.
- **`scripts/cross-review.sh`** runs only when the orchestrator calls it. It sends a brief to Gemini 4 Neon via `agy -p` in read-only mode and writes the model's final answer to the review file; exit code 2 on quota, auth or timeout failures. The brief and any project files the model reads leave your machine. Check that your subscription terms allow this kind of automated use.
- Apart from those two, the plugin's own code makes no network requests and changes no permission settings. The `researcher` and `fact-checker` agents use Claude Code's web search and fetch tools when a task asks for sources.

## What has and has not been verified

Verified on macOS with Claude Code 2.1.337: `claude plugin validate --strict`, 93 guard-hook tests, 15 nudge-hook tests, one `cross-review.sh` fact-check on a toy project (Gemini 4 Neon caught a wrong row count), `tick.sh` against a stub `claude` (stop file, time window, blocked dependencies, daily cap, stale lock, timeout), and unattended laps on two toy projects, where the loop passed a task, raised its own rubric to v2, recovered an interrupted task, and left a publish task `BLOCKED` without pushing.

Not verified yet: the setup skills run end to end (the toy projects were filled in by hand), the repair round after `FIX`, a real cron job over several days, a closed-permission environment, Linux and Windows. **No real project has been run from start to finish with this plugin yet.** Details and the lessons behind each rule are in [docs/case-study.md](docs/case-study.md) (Korean).

## License

[MIT](LICENSE)
