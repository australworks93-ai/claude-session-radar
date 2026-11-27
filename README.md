# Claude Session Radar

**Your Claude Code sessions are blind to each other. This makes them see.**

If you run five or six Claude Code sessions at once, you have five or six agents
that each think they are the only one. They clobber each other's files, and one
contradicts a decision you made in another window ten minutes ago. You end up
being the messenger, re-typing the same context into every chat.

Session Radar fixes that with **no server, no daemon, no API calls, no LLM**.
Claude Code already writes everything to disk. This reads it.

```
RADAR OF THE OTHER SESSIONS (read live from their transcripts, not from memory)

▸ api-3f · ~/work/backend · just now
    owner: "refactor the billing module and add tests"
    ran: /code-review
    touched: billing.py, test_billing.py

▸ web-9a · ~/work/frontend · 4 min ago
    owner: "the checkout button should call the new billing endpoint"
    touched: Checkout.tsx, billing.py

⚠ SAME FILE IN TWO SESSIONS — re-read it before editing:
    /tmp/demo/billing.py ← api-3f, web-9a
```

## It does not just warn. It stops the clobber.

The radar block above keeps every session aware. But by the time an agent
actually reaches the `Edit` call, that warning has gone stale and nothing is
holding it back.

So there is a second piece: a `PreToolUse` hook that looks at **the specific file
about to be written**, and if another live session touched it inside the window,
exits `2`. Claude Code shows the reason to the agent and **the write never
happens**.

```
RADAR STOP · billing.py is being touched by ANOTHER live session (api-3f)
and your write would clobber it.

  1. Re-read /tmp/demo/billing.py NOW (it changed since you read it).
  2. Redo your edit on what is there, not on what you remembered.
  3. Commit by explicit path, never 'git add -A'.
```

It fires **once per file per session**. After the agent has re-read, stopping it
again would be pure friction and it would learn to route around it.

## Install

```bash
git clone https://github.com/australworks93-ai/claude-session-radar.git
cd claude-session-radar
./install.sh
```

The installer copies one script to `~/.claude/tools/`, merges three hooks into
`~/.claude/settings.json` (**backup first, JSON validated after** — a broken
`settings.json` silently kills every setting in the file), and adds a `/radar`
slash command. Nothing else on your machine is touched. `./install.sh --print`
shows you the JSON and changes nothing.

No restart needed: Claude Code reloads `settings.json` hot. Sessions already open
pick it up on their next message.

To remove it: `./install.sh --uninstall`.

## How it works

| File Claude Code already writes | What the radar takes from it |
|---|---|
| `~/.claude/sessions/<pid>.json` | `sessionId`, `cwd`, `pid`, and the name the session answers to (`api-3f`). Claude Code **2.1.224+** only. |
| `~/.claude/projects/<slug>/<sessionId>.jsonl` | The whole conversation, one JSON object per line. |
| `CLAUDE_CODE_SESSION_ID` | Who *I* am, so a session never reports itself. |

A session counts as alive when **the process still exists** (`kill -0` on the
registered pid) **and** its transcript was touched inside the window. An orphan
registry entry — Claude killed hard — does not count, because its last prompt is
no longer "what is happening".

Where `~/.claude/sessions/` does not exist (older Claude Code), it falls back to
deriving live sessions from recently-touched transcripts.

## Commands

| | |
|---|---|
| `session_radar.py see` | The situation report. (`ver` also works.) |
| `session_radar.py see --deep` | More prompts per session, no cap on sessions. |
| `session_radar.py hook` | For the harness. Silent when nothing changed. |
| `session_radar.py guardian` | `PreToolUse`: stops a write that would clobber. |
| `session_radar.py note "..."` | Leave a decision on the board for the other sessions. |
| `session_radar.py board` | Read recent notes. |

The board is the deliberate channel: `note "switching billing to Stripe, don't
touch billing.py"` and every other session sees it on its next prompt.

## Configuration

| Env var | Default | |
|---|---|---|
| `RADAR_WINDOW_MIN` / `RADAR_VENTANA_MIN` | `45` | How many minutes of silence before a session stops counting as live. |
| `RADAR_LANG` | from your locale | `en` or `es`. The radar prints **into Claude's context**, so its language matters. |

## Design decisions worth not undoing

These are not style preferences. Each one is a bug that was fixed.

- **Never read a whole transcript.** They reach hundreds of MB. It seeks to the
  last 350 KB — a full sweep over 1 GB of transcripts takes about 35 ms.
- **Throttle by fingerprint.** Without it the radar repeats the same block on
  every single prompt and drowns the conversation.
- **Cap of 6 sessions** in the automatic block. It enters on *every* prompt; with
  twelve chats open it would eat the context instead of helping. `/radar` has no
  cap, because you asked for it by hand.
- **Only the owner's prompts**, never the other Claude's replies: they are ten
  times longer and tell you less than the list of files touched.
- **Filter the harness noise** that Claude Code injects into the user turn —
  `<system-reminder>`, editor selection, skill bodies, pasted-image notices, and
  other hooks' output. Without that filter the real prompt is buried.
- **Fail silently.** A hook that throws cannot be allowed to block anyone: the
  script always exits 0 (except the guardian's deliberate `2`).

## Limits

- It only sees sessions **on that machine**. claude.ai in a browser or on a phone
  leaves no local transcript.
- The friendly name (`api-3f`) needs Claude Code 2.1.224+; without it you get the
  short id.
- It is **passive**. Nobody is told they were read. To deliberately interrupt
  another session there is `SendMessage`, which is a different thing for a
  different purpose.
- Tested on macOS and Linux. On Windows use `py -3` in the hook commands.

## Requirements

Python 3.8+. Standard library only — no pip install, no dependencies, ever.

## License

MIT. See [LICENSE](LICENSE).

---

Spanish: [README.es.md](README.es.md)
