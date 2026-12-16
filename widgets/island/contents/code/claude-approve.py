#!/usr/bin/env python3
"""claude-approve.py: answer Claude Code's permission prompts from the desktop (CB Island).

A Claude Code `PermissionRequest` hook (CB Island → Settings → Connections turns it on and off).
When Claude is about to ask "may I use this tool?", this shows a notification with Allow / Deny /
Ask in terminal. CB Island shows it as an alert with those buttons (Plasma's own popup has them too).

  Allow            → the tool runs, as if you'd said yes in the terminal (this once).
  Deny             → Claude is told you said no.
  Ask in terminal, closing the notification, no answer within WAIT seconds, or no desktop
                   → prints nothing, so Claude Code asks in the terminal as usual.

Usage (from settings.json):  python3 -I claude-approve.py [WAIT_SECONDS]
"""
import json
import os
import subprocess
import sys
import threading

WAIT = 60


def detail(tool, inp):
    if not isinstance(inp, dict):
        return ""
    for k in ("command", "file_path", "notebook_path", "url", "pattern", "path", "query", "prompt"):
        v = inp.get(k)
        if isinstance(v, str) and v.strip():
            return " ".join(v.split())
    return ""


def close(nid):
    subprocess.run(["gdbus", "call", "--session", "--dest", "org.freedesktop.Notifications",
                    "--object-path", "/org/freedesktop/Notifications",
                    "--method", "org.freedesktop.Notifications.CloseNotification", str(nid)],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)


def main():
    wait = WAIT
    if len(sys.argv) > 1 and sys.argv[1].isdigit():
        wait = max(5, min(600, int(sys.argv[1])))
    try:
        req = json.load(sys.stdin)
    except Exception:
        return
    if not os.environ.get("DBUS_SESSION_BUS_ADDRESS") and not os.environ.get("WAYLAND_DISPLAY") and not os.environ.get("DISPLAY"):
        return                       # no desktop (ssh, CI): the terminal asks
    tool = req.get("tool_name") or "a tool"
    what = detail(tool, req.get("tool_input"))
    project = os.path.basename((req.get("cwd") or "").rstrip("/")) or "Claude Code"
    if tool.startswith("mcp__"):
        tool = tool.split("__", 2)[-1].replace("_", " ")
    title = f"Claude wants to use {tool}"
    body = (what[:240] + ("…" if len(what) > 240 else "")) if what else f"in {project}"
    if what:
        body += f"\n{project}"

    try:
        p = subprocess.Popen(["notify-send", "--app-name=Claude Code", "--icon=dialog-question",
                              "--urgency=critical", "--print-id", "--expire-time=0",
                              "--action=allow=Allow", "--action=deny=Deny", "--action=terminal=Ask in terminal",
                              title, body], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    except OSError:
        return
    lines = []

    def read():
        for line in p.stdout:
            lines.append(line.strip())
    t = threading.Thread(target=read, daemon=True)
    t.start()
    try:
        p.wait(timeout=wait)
    except subprocess.TimeoutExpired:
        p.kill()
        if lines and lines[0].isdigit():
            close(lines[0])          # nobody answered here: take it down and let the terminal ask
        return
    t.join(timeout=1)
    answer = lines[1] if len(lines) > 1 else ""
    if answer == "allow":
        decision = {"behavior": "allow"}
    elif answer == "deny":
        decision = {"behavior": "deny", "message": "The user denied this from the desktop (CB Island)."}
    else:
        return
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": decision}}))


if __name__ == "__main__":
    main()
