#!/usr/bin/env bash
# Claude Session Radar — installer.
#
# Copies one script into ~/.claude/tools/, merges three hooks into
# ~/.claude/settings.json (backup first, JSON validated after) and adds the
# /radar slash command. It never replaces your hooks block: it merges into it,
# and it is safe to run twice.
#
#   ./install.sh              install or update
#   ./install.sh --print      print the hook JSON, change nothing
#   ./install.sh --uninstall  remove the hooks, the command and the script
set -euo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PY="${PYTHON:-python3}"

command -v "$PY" >/dev/null 2>&1 || {
  echo "error: python3 not found. Set PYTHON=/path/to/python3 and retry." >&2
  exit 1
}

exec "$PY" - "$AQUI" "${1:---install}" <<'PYEOF'
import json, os, shutil, stat, sys
from pathlib import Path

AQUI = Path(sys.argv[1])
MODO = sys.argv[2]

CASA = Path.home()
DIR_CLAUDE = CASA / ".claude"
DESTINO = DIR_CLAUDE / "tools" / "session_radar.py"
AJUSTES = DIR_CLAUDE / "settings.json"
COMANDO = DIR_CLAUDE / "commands" / "radar.md"
MARCA = "session_radar.py"


def hooks_de(ruta):
    r = str(ruta)
    return {
        "SessionStart": [{"hooks": [{
            "type": "command",
            "command": f"/usr/bin/env python3 {r} hook",
            "timeout": 20,
            "statusMessage": "Checking what the other sessions are up to...",
        }]}],
        "UserPromptSubmit": [{"hooks": [{
            "type": "command",
            "command": f"/usr/bin/env python3 {r} hook",
            "timeout": 15,
        }]}],
        "PreToolUse": [{"matcher": "Edit|Write|NotebookEdit", "hooks": [{
            "type": "command",
            "command": f"/usr/bin/env python3 {r} guardian",
            "timeout": 15,
        }]}],
    }


def contiene_marca(entrada):
    return MARCA in json.dumps(entrada)


if MODO == "--print":
    print(json.dumps({"hooks": hooks_de(DESTINO)}, indent=2))
    sys.exit(0)

if MODO not in ("--install", "--uninstall"):
    sys.exit(f"unknown option: {MODO}  (use --install, --print or --uninstall)")

# ── settings.json: read, back up, merge, validate ────────────────────────────
ajustes = {}
if AJUSTES.exists():
    try:
        ajustes = json.loads(AJUSTES.read_text() or "{}")
    except json.JSONDecodeError as e:
        sys.exit(
            f"error: {AJUSTES} is not valid JSON ({e}).\n"
            "Fix it by hand first — this installer will not overwrite a file it "
            "cannot parse."
        )
    copia = AJUSTES.with_suffix(".json.radar-backup")
    shutil.copy2(AJUSTES, copia)
    print(f"  backup   {copia}")

hooks = ajustes.setdefault("hooks", {})

# Always drop our own previous entries first: makes install idempotent and
# uninstall exact. Everything that is not ours is left untouched.
for evento in list(hooks):
    if not isinstance(hooks[evento], list):
        continue
    hooks[evento] = [e for e in hooks[evento] if not contiene_marca(e)]
    if not hooks[evento]:
        del hooks[evento]

if MODO == "--install":
    DESTINO.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(AQUI / "session_radar.py", DESTINO)
    DESTINO.chmod(DESTINO.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    print(f"  script   {DESTINO}")

    for evento, entradas in hooks_de(DESTINO).items():
        hooks.setdefault(evento, []).extend(entradas)

    COMANDO.parent.mkdir(parents=True, exist_ok=True)
    COMANDO.write_text(
        "---\n"
        "description: What the other chats are working on right now\n"
        f"allowed-tools: Bash(python3 {DESTINO}:*)\n"
        "---\n"
        f"!`python3 {DESTINO} see --deep`\n\n"
        "Summarise in 3-5 lines what each session is doing and, above all, what "
        "collides with what we are doing here. If nothing collides, say so in one "
        "line.\n"
    )
    print(f"  command  {COMANDO}")
else:
    for f in (DESTINO, COMANDO):
        if f.exists():
            f.unlink()
            print(f"  removed  {f}")

if not hooks:
    ajustes.pop("hooks", None)

texto = json.dumps(ajustes, indent=2, ensure_ascii=False) + "\n"
json.loads(texto)  # a broken settings.json silently kills every setting in it
AJUSTES.parent.mkdir(parents=True, exist_ok=True)
AJUSTES.write_text(texto)
print(f"  settings {AJUSTES}")

if MODO == "--install":
    print(
        "\nDone. Claude Code reloads settings.json hot — open sessions pick it up\n"
        "on their next message. Try it with two chats open:\n"
        f"\n    python3 {DESTINO} see\n"
        "\nIt must list the OTHER session and not itself.\n"
    )
else:
    print("\nUninstalled.\n")
PYEOF
