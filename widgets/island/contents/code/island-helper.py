#!/usr/bin/env python3
"""CB Island helper: things QML can't do by itself. Prints one JSON object on stdout.

  island-helper.py wallpaper            -> {"path": "/abs/image"} for the current desktop wallpaper
  island-helper.py usage [--claude-dir D] [--opencode-dir D] [--servers URL|TOKEN,…]
                                        -> Claude Code + OpenCode usage from their local logs; local LLM servers
  island-helper.py ask --mode cmd|api [--cmd C] [--url U --model M --token T] --messages JSON
  island-helper.py calendar [--proton] URL [URL…]
                                        -> events from the Proton bridge and/or ICS links
  island-helper.py bridge-status|bridge-login|bridge-logout|bridge-start
                                        -> the Proton bridge (pcb): state, sign in (in a terminal), out, start
  island-helper.py bridge-install     -> download this version's pcb from GitHub (checked against SHA256SUMS)
  island-helper.py sysinfo cpu|ram|gpu|net
                                        -> details and top apps for the System tab
  island-helper.py refresh|extras-status|diagnose
  island-helper.py bridge-add --calendar HREF --title T --start ISO [--end ISO] [--all-day 1] [--location L] [--notes N]

Only the standard library is used. Nothing is written except a small cache in ~/.cache/cb-island/.
"""
import datetime as dt
import glob
import json
import os
import re
import sqlite3
import sys
import urllib.error
import urllib.request

HOME = os.path.expanduser("~")
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.join(HOME, ".cache")), "cb-island")
UTC = dt.timezone.utc


def out(obj):
    sys.stdout.write(json.dumps(obj, separators=(",", ":")))
    sys.stdout.write("\n")


# ------------------------------------------------------------------ wallpaper
def wallpaper():
    rc = os.path.join(HOME, ".config", "plasma-org.kde.plasma.desktop-appletsrc")
    path = ""
    try:
        group = ""
        for line in open(rc, encoding="utf-8", errors="replace"):
            line = line.strip()
            if line.startswith("["):
                group = line
            elif line.startswith("Image=") and "org.kde.image" in group and "[General]" in group:
                path = line[6:]
                break
    except OSError:
        pass
    if path.startswith("file://"):
        path = path[7:]
    if os.path.isdir(path):  # a wallpaper package: take its biggest picture
        pics = glob.glob(os.path.join(path, "contents", "images", "*")) or glob.glob(os.path.join(path, "**", "*.*"), recursive=True)
        pics = [p for p in pics if p.lower().endswith((".png", ".jpg", ".jpeg", ".webp", ".svg"))]
        path = max(pics, key=os.path.getsize) if pics else ""
    out({"path": path if os.path.isfile(path) else ""})


# ------------------------------------------------------------------ usage
def parse_ts(s):
    try:
        return dt.datetime.fromisoformat(s.replace("Z", "+00:00"))
    except Exception:
        return None


def claude_dirs(override=""):
    """Where Claude Code keeps transcripts: CLAUDE_CONFIG_DIR (may list several, comma-separated),
    ~/.claude and ~/.config/claude. Each has a projects/ folder."""
    cands = []
    if override:
        cands += [os.path.expanduser(p.strip()) for p in override.split(",") if p.strip()]
    else:
        env = os.environ.get("CLAUDE_CONFIG_DIR", "")
        cands += [os.path.expanduser(p.strip()) for p in env.split(",") if p.strip()]
        xdg = os.environ.get("XDG_CONFIG_HOME", os.path.join(HOME, ".config"))
        cands += [os.path.join(HOME, ".claude"), os.path.join(xdg, "claude")]
    out_, seen = [], set()
    for c in cands:
        proj = c if os.path.basename(c.rstrip("/")) == "projects" else os.path.join(c, "projects")
        real = os.path.realpath(proj)
        if os.path.isdir(proj) and real not in seen:
            seen.add(real)
            out_.append(proj)
    return out_


def claude_usage(now, override=""):
    """Tokens from Claude Code transcripts, grouped like Claude's limits: the current
    5-hour window (starting at the first message, hour-floored) and the last 7 days."""
    week_ago = now - dt.timedelta(days=7)
    dirs = claude_dirs(override)
    seen = set()
    rows = []  # (time, tokens, output, model)
    for d0 in dirs:
        for root_, _dirs, files in os.walk(d0):          # includes subagent logs
            for name in files:
                if not name.endswith(".jsonl"):
                    continue
                f = os.path.join(root_, name)
                try:
                    if dt.datetime.fromtimestamp(os.path.getmtime(f), UTC) < week_ago:
                        continue
                    with open(f, encoding="utf-8", errors="replace") as fh:
                        for line in fh:
                            if '"usage"' not in line:
                                continue
                            try:
                                d = json.loads(line)
                            except ValueError:
                                continue
                            m = d.get("message") if isinstance(d, dict) else None
                            if not isinstance(m, dict):
                                continue
                            u = m.get("usage")
                            t = parse_ts(str(d.get("timestamp", "")))
                            if not isinstance(u, dict) or not t or t < week_ago:
                                continue
                            key = (m.get("id"), d.get("requestId"))
                            if key != (None, None) and key in seen:
                                continue
                            seen.add(key)
                            n = lambda k: int(u.get(k) or 0)
                            tok = n("input_tokens") + n("output_tokens") + n("cache_creation_input_tokens")
                            rows.append((t, tok, n("output_tokens"), str(m.get("model", ""))))
                except OSError:
                    continue
    rows.sort(key=lambda r: r[0])
    # 5-hour blocks: a block starts at the hour of its first message and lasts 5 h;
    # a gap past the block's end starts a new one.
    block_start = None
    for t, *_ in rows:
        if block_start is None or t >= block_start + dt.timedelta(hours=5):
            block_start = t.replace(minute=0, second=0, microsecond=0)
    active = block_start is not None and now < block_start + dt.timedelta(hours=5)
    block = [r for r in rows if active and r[0] >= block_start]
    today0 = now.astimezone().replace(hour=0, minute=0, second=0, microsecond=0)
    models = [r[3] for r in rows if r[3] and not r[3].startswith("<")]   # skip "<synthetic>"
    return {
        "available": bool(dirs),
        "dirs": dirs,
        "blockActive": active,
        "blockTokens": sum(r[1] for r in block),
        "blockStart": block_start.isoformat() if active else "",
        "blockResetsAt": (block_start + dt.timedelta(hours=5)).isoformat() if active else "",
        "todayTokens": sum(r[1] for r in rows if r[0] >= today0),
        "weekTokens": sum(r[1] for r in rows),
        "weekRequests": len(rows),
        "lastModel": models[-1] if models else "",
        "daily": [sum(r[1] for r in rows if today0 - dt.timedelta(days=6 - i) <= r[0] < today0 - dt.timedelta(days=5 - i))
                  for i in range(7)],
    }


def opencode_dir(override=""):
    if override:
        return os.path.expanduser(override)
    return os.path.join(os.environ.get("XDG_DATA_HOME", os.path.join(HOME, ".local", "share")), "opencode")


def opencode_usage(now, override=""):
    """OpenCode keeps messages in opencode.db (newer) or storage/message/*/*.json (older).
    Only assistant messages are counted; nothing but the message table/files is read."""
    base = opencode_dir(override)
    db = os.path.join(base, "opencode.db")
    store = os.path.join(base, "storage", "message")
    res = {"available": os.path.isfile(db) or os.path.isdir(store), "dir": base,
           "weekMessages": 0, "todayMessages": 0, "weekTokens": 0, "lastModel": "", "lastProvider": ""}
    week_ms = int((now - dt.timedelta(days=7)).timestamp() * 1000)
    today_ms = int(now.astimezone().replace(hour=0, minute=0, second=0, microsecond=0).timestamp() * 1000)
    last_t = 0

    def add(j, t):
        nonlocal last_t
        if not isinstance(j, dict) or j.get("role") != "assistant" or not t or t < week_ms:
            return
        tk = j.get("tokens") or {}
        res["weekMessages"] += 1
        try:
            res["weekTokens"] += int(tk.get("input", 0) or 0) + int(tk.get("output", 0) or 0)
        except (TypeError, ValueError):
            pass
        if t >= today_ms:
            res["todayMessages"] += 1
        if t >= last_t:
            last_t = t
            res["lastModel"] = j.get("modelID", "") or res["lastModel"]
            res["lastProvider"] = j.get("providerID", "") or res["lastProvider"]

    if os.path.isfile(db):
        try:
            con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=2)
            cols = {r[1] for r in con.execute("pragma table_info(message)")}
            if {"data", "time_created"} <= cols:
                for t, data in con.execute("select time_created, data from message where time_created >= ?", (week_ms,)):
                    try:
                        add(json.loads(data), t)
                    except (ValueError, TypeError):
                        continue
            else:
                res["error"] = "unknown OpenCode database layout"
            con.close()
        except sqlite3.Error as e:
            res["error"] = str(e)
    elif os.path.isdir(store):
        for f in glob.glob(os.path.join(store, "*", "*.json")):
            try:
                if os.path.getmtime(f) * 1000 < week_ms:
                    continue
                j = json.load(open(f, encoding="utf-8"))
                add(j, int(((j.get("time") or {}).get("created")) or 0))
            except (OSError, ValueError, TypeError):
                continue
    return res


def local_servers(spec):
    """Which models a local LLM server has loaded. spec: "url|token,url|token" (token optional).
    LM Studio (port 1234) and Ollama (11434) are recognised; anything else gets an OpenAI /v1/models probe."""
    found = []
    for item in [x.strip() for x in spec.split(",") if x.strip()]:
        url, _, token = item.partition("|")
        url = url.rstrip("/")
        if not re.match(r"^https?://(localhost|127\.0\.0\.1|\[::1\]|[\w.-]+\.local|192\.168\.|10\.)", url):
            found.append({"url": url, "state": "skipped", "detail": "only local addresses are checked"})
            continue
        hdr = {"User-Agent": "cb-island/1.0"}
        if token:
            hdr["Authorization"] = "Bearer " + token
        entry = {"url": url, "state": "offline", "kind": "", "models": []}

        def get(path):
            req = urllib.request.Request(url + path, headers=hdr)
            with urllib.request.urlopen(req, timeout=1.5) as r:
                return json.loads(r.read(2_000_000).decode("utf-8", "replace"))
        try:
            try:
                d = get("/api/ps")                         # Ollama: running models
                entry.update(kind="Ollama", state="running",
                             models=[m.get("name", "") for m in d.get("models", [])])
            except urllib.error.HTTPError as e:
                if e.code in (401, 403):
                    raise
                d = get("/api/v0/models")                  # LM Studio: all models with state
                entry.update(kind="LM Studio", state="running",
                             models=[m.get("id", "") for m in d.get("data", []) if m.get("state") == "loaded"])
        except urllib.error.HTTPError as e:
            if e.code in (401, 403):
                entry.update(state="locked", detail="running, needs an API token")
            else:
                try:
                    d = get("/v1/models")
                    entry.update(state="running", models=[m.get("id", "") for m in d.get("data", [])][:5])
                except Exception:
                    entry.update(state="running", detail=f"HTTP {e.code}")
        except Exception:
            pass
        if not entry["kind"]:
            entry["kind"] = "LM Studio" if ":1234" in url else "Ollama" if ":11434" in url else "Server"
        found.append(entry)
    return found


def usage(argv):
    opts = {"claude-dir": "", "opencode-dir": "", "servers": ""}
    for i in range(0, len(argv) - 1, 2):
        if argv[i].startswith("--") and argv[i][2:] in opts:
            opts[argv[i][2:]] = argv[i + 1]
    now = dt.datetime.now(UTC)
    out({"claude": claude_usage(now, opts["claude-dir"]),
         "opencode": opencode_usage(now, opts["opencode-dir"]),
         "servers": local_servers(opts["servers"]) if opts["servers"] else [],
         "at": now.isoformat()})


# ------------------------------------------------------------------ ask (AI prompt)
def find_exe(name):
    """Like `which`, but also looks where user-installed CLIs live; plasmashell's PATH often lacks them."""
    import shutil
    extra = [os.path.join(HOME, p) for p in (".local/bin", ".npm-global/bin", ".claude/local", ".bun/bin",
                                             ".cargo/bin", ".opencode/bin", "bin", ".volta/bin")]
    extra += glob.glob(os.path.join(HOME, ".nvm", "versions", "node", "*", "bin"))
    path = os.environ.get("PATH", "") + os.pathsep + os.pathsep.join(extra)
    return shutil.which(name, path=path)


def ask(argv):
    """Send a conversation to an AI client. Prints {"text": answer} or {"error": ...}.
    --mode cmd  --cmd "claude -p"           run a CLI with the prompt as its last argument (no shell)
    --mode api  --url URL --model M --token T   POST to an OpenAI-compatible /chat/completions
    --messages JSON   [{"role": "user"|"assistant", "content": "..."}, ...] (last one is the question)"""
    import shlex
    import subprocess
    opts = {"mode": "cmd", "cmd": "claude -p", "url": "", "model": "", "token": "", "messages": "[]",
            "session": "", "resume": "", "permission": "", "folder": "", "claude-model": ""}
    for i in range(0, len(argv) - 1, 2):
        if argv[i].startswith("--") and argv[i][2:] in opts:
            opts[argv[i][2:]] = argv[i + 1]
    try:
        msgs = [m for m in json.loads(opts["messages"]) if isinstance(m, dict) and m.get("content")]
    except ValueError:
        return out({"error": "bad conversation data"})
    if not msgs:
        return out({"error": "empty prompt"})

    if opts["mode"] == "api":
        base = opts["url"].rstrip("/") or "http://localhost:1234/v1"
        if not base.endswith("/v1"):
            base += "/v1"
        hdr = {"Content-Type": "application/json", "User-Agent": "cb-island/1.0"}
        if opts["token"]:
            hdr["Authorization"] = "Bearer " + opts["token"]
        model = opts["model"]
        try:
            if not model:   # first model the server offers
                req = urllib.request.Request(base + "/models", headers=hdr)
                with urllib.request.urlopen(req, timeout=5) as r:
                    data = json.loads(r.read().decode("utf-8", "replace")).get("data", [])
                if not data:
                    return out({"error": "the server has no model loaded"})
                model = data[0].get("id", "")
            body = json.dumps({"model": model, "messages": msgs, "stream": False}).encode()
            req = urllib.request.Request(base + "/chat/completions", data=body, headers=hdr)
            with urllib.request.urlopen(req, timeout=300) as r:
                d = json.loads(r.read().decode("utf-8", "replace"))
            text = d["choices"][0]["message"].get("content") or ""
            text = re.sub(r"(?s)^\s*<think>.*?</think>\s*", "", text)   # drop reasoning blocks
            return out({"text": text.strip(), "model": model})
        except urllib.error.HTTPError as e:
            msg = "needs an API token (set it in Connections)" if e.code in (401, 403) else f"HTTP {e.code}"
            return out({"error": f"{base}: {msg}"})
        except Exception as e:
            return out({"error": f"{base}: {e.__class__.__name__}: {e}"[:300]})

    # Command mode: the CLI only sees one prompt, so earlier turns are included as context.
    try:
        cmd = shlex.split(opts["cmd"] or "claude -p")
    except ValueError as e:
        return out({"error": f"bad command: {e}"})
    exe = find_exe(cmd[0])
    if not exe:
        return out({"error": f"'{cmd[0]}' was not found. Install it or set the full path in Connections."})
    question = msgs[-1]["content"]
    # Claude Code keeps a real session: the first message starts it under our ID, later ones resume it,
    # so the conversation can be opened in a terminal or the desktop app (see open_session).
    session = opts["session"] if re.fullmatch(r"[0-9a-f-]{36}", opts["session"] or "") else ""
    is_claude = os.path.basename(exe) == "claude"
    if is_claude and opts["permission"] in ("acceptEdits", "auto", "plan"):
        cmd = cmd + ["--permission-mode", opts["permission"]]
    if is_claude and re.fullmatch(r"[A-Za-z0-9._\[\]-]{2,64}", opts["claude-model"] or ""):
        cmd = cmd + ["--model", opts["claude-model"]]
    if is_claude and session:
        cmd = cmd + (["--resume", session] if opts["resume"] == "1" else ["--session-id", session])
    elif len(msgs) > 1:
        hist = "\n\n".join(("User: " if m["role"] == "user" else "Assistant: ") + m["content"] for m in msgs[-7:-1])
        question = "Conversation so far:\n" + hist + "\n\nNow answer this (reply in plain text, briefly):\n" + question
    env = dict(os.environ)
    env["PATH"] = os.path.dirname(exe) + os.pathsep + env.get("PATH", "")
    try:
        p = subprocess.run(cmd[:1] and [exe] + cmd[1:] + [question], capture_output=True, text=True,
                           timeout=600, cwd=work_dir(opts["folder"]), env=env, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        return out({"error": "no answer after 10 minutes"})
    text = (p.stdout or "").strip()
    if p.returncode != 0 and not text:
        return out({"error": (p.stderr or f"exit code {p.returncode}").strip()[-400:]})
    out({"text": text, "model": os.path.basename(exe), "session": session if is_claude else ""})


def open_session(argv):
    """open --where terminal|desktop --session ID [--cmd "claude -p"]: continue an Ask-tab Claude Code
    session in a terminal (claude --resume ID) or the Claude desktop app (claude --resume ID --desktop)."""
    import shlex
    import subprocess
    opts = {"where": "terminal", "session": "", "cmd": "claude", "folder": ""}
    for i in range(0, len(argv) - 1, 2):
        if argv[i].startswith("--") and argv[i][2:] in opts:
            opts[argv[i][2:]] = argv[i + 1]
    if not re.fullmatch(r"[0-9a-f-]{36}", opts["session"]):
        return out({"error": "no session to open yet"})
    try:
        first = shlex.split(opts["cmd"] or "claude")[0]
    except (ValueError, IndexError):
        first = "claude"
    exe = find_exe(first if os.path.basename(first) == "claude" else "claude")
    if not exe:
        return out({"error": "'claude' was not found"})
    claude = [exe, "--resume", opts["session"]]
    if opts["where"] == "desktop":
        argv_ = claude + ["--desktop"]
    else:
        argv_ = None
        for term, pre in (("konsole", ["--workdir", HOME, "-e"]), ("kgx", ["--"]), ("gnome-terminal", ["--"]),
                          ("ptyxis", ["--"]), ("kitty", []), ("alacritty", ["-e"]), ("wezterm", ["start", "--"]),
                          ("foot", []), ("xterm", ["-e"])):
            t = find_exe(term)
            if t:
                argv_ = [t] + pre + claude
                break
        if not argv_:
            return out({"error": "no terminal app found"})
    env = dict(os.environ)
    env["PATH"] = os.path.dirname(exe) + os.pathsep + env.get("PATH", "")
    folder = work_dir(opts["folder"])
    if argv_[0].endswith("konsole"):
        argv_[2] = folder
    subprocess.Popen(argv_, cwd=folder, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)
    out({"ok": True})


def work_dir(folder):
    """The folder to run in: the given one if it exists (~ allowed), else the home folder."""
    f = os.path.expanduser((folder or "").strip()) if folder else ""
    return f if f and os.path.isdir(f) else HOME


def terminal(argv, inner=None):
    """term [--folder DIR] [--run claude|shell] [--cmd "claude"]: open a new terminal tab (Konsole) or window.
    inner: a command to run instead (callers in this file only)."""
    import shlex
    import subprocess
    opts = {"folder": "", "run": "shell", "cmd": "claude"}
    for i in range(0, len(argv) - 1, 2):
        if argv[i].startswith("--") and argv[i][2:] in opts:
            opts[argv[i][2:]] = argv[i + 1]
    folder = work_dir(opts["folder"])
    inner = list(inner or [])
    env = dict(os.environ)
    if not inner and opts["run"] == "claude":
        try:
            first = shlex.split(opts["cmd"] or "claude")[0]
        except (ValueError, IndexError):
            first = "claude"
        exe = find_exe(first if os.path.basename(first) == "claude" else "claude")
        if not exe:
            return out({"error": "'claude' was not found"})
        inner = [exe]
        env["PATH"] = os.path.dirname(exe) + os.pathsep + env.get("PATH", "")
    k = find_exe("konsole")
    if k:
        argv_ = [k, "--new-tab", "--workdir", folder] + (["-e"] + inner if inner else [])
    else:
        argv_ = None
        for term, pre in (("kgx", ["--"]), ("gnome-terminal", ["--"]), ("ptyxis", ["--"]), ("kitty", []),
                          ("alacritty", ["-e"]), ("wezterm", ["start", "--"]), ("foot", []), ("xterm", ["-e"])):
            t = find_exe(term)
            if t:
                argv_ = [t] + ((pre + inner) if inner else [])
                break
        if not argv_:
            return out({"error": "no terminal app found"})
    subprocess.Popen(argv_, cwd=folder, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)
    out({"ok": True, "folder": folder})


# ------------------------------------------------------------------ calendar (ICS)
def unfold(text):
    return re.sub(r"\r?\n[ \t]", "", text).splitlines()


def parse_dt(value, params):
    """Returns (aware datetime, all_day)."""
    tzid = params.get("TZID")
    if params.get("VALUE") == "DATE" or re.fullmatch(r"\d{8}", value):
        d = dt.datetime.strptime(value[:8], "%Y%m%d")
        return d.astimezone(), True  # local midnight
    utc = value.endswith("Z")
    d = dt.datetime.strptime(value.rstrip("Z")[:15], "%Y%m%dT%H%M%S")
    if utc:
        return d.replace(tzinfo=UTC), False
    if tzid:
        try:
            from zoneinfo import ZoneInfo
            return d.replace(tzinfo=ZoneInfo(tzid)), False
        except Exception:
            pass
    return d.astimezone(), False


def unescape(s):
    return s.replace("\\n", "\n").replace("\\N", "\n").replace("\\,", ",").replace("\\;", ";").replace("\\\\", "\\")


WD = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]


def expand(start, rule, exdates, win0, win1, limit=400):
    """Expand the common RRULE forms (DAILY/WEEKLY/MONTHLY/YEARLY, INTERVAL, COUNT, UNTIL, weekly BYDAY)."""
    r = dict(p.split("=", 1) for p in rule.split(";") if "=" in p)
    freq = r.get("FREQ", "")
    step = int(r.get("INTERVAL", "1") or 1)
    count = int(r["COUNT"]) if "COUNT" in r else None
    until = parse_dt(r["UNTIL"], {})[0] if "UNTIL" in r else None
    byday = [WD.index(x[-2:]) for x in r.get("BYDAY", "").split(",") if x[-2:] in WD] if freq == "WEEKLY" else []
    out_, n, i = [], 0, 0
    while i < limit:
        if freq == "DAILY":
            cands = [start + dt.timedelta(days=i * step)]
        elif freq == "WEEKLY":
            base = start + dt.timedelta(weeks=i * step)
            if byday:
                monday = base - dt.timedelta(days=base.weekday())
                cands = sorted(monday + dt.timedelta(days=w) for w in byday)
                cands = [c for c in cands if c >= start]
            else:
                cands = [base]
        elif freq == "MONTHLY":
            y, m = divmod(start.month - 1 + i * step, 12)
            try:
                cands = [start.replace(year=start.year + y, month=m + 1)]
            except ValueError:
                cands = []
        elif freq == "YEARLY":
            try:
                cands = [start.replace(year=start.year + i * step)]
            except ValueError:
                cands = []
        else:
            return [start]
        for c in cands:
            if until and c > until:
                return out_
            n += 1
            if count and n > count:
                return out_
            if c not in exdates and win0 <= c <= win1:
                out_.append(c)
        if cands and cands[0] > win1:
            break
        i += 1
    return out_


def parse_ics(text, cal_name, win0, win1):
    events, cur, name = [], None, cal_name
    for line in unfold(text):
        if ":" not in line:
            continue
        head, value = line.split(":", 1)
        parts = head.split(";")
        key = parts[0].upper()
        params = dict(p.split("=", 1) for p in parts[1:] if "=" in p)
        if key == "X-WR-CALNAME" and not cal_name:
            name = value
        if key == "BEGIN" and value == "VEVENT":
            cur = {"exdates": set()}
        elif key == "END" and value == "VEVENT" and cur is not None:
            if "start" in cur:
                events.append(cur)
            cur = None
        elif cur is not None:
            if key == "DTSTART":
                cur["start"], cur["allDay"] = parse_dt(value, params)
            elif key == "DTEND":
                cur["end"] = parse_dt(value, params)[0]
            elif key == "SUMMARY":
                cur["title"] = unescape(value)
            elif key == "LOCATION":
                cur["location"] = unescape(value)
            elif key == "DESCRIPTION":
                cur["description"] = unescape(value)
            elif key == "URL":
                cur["url"] = value
            elif key == "RRULE":
                cur["rrule"] = value
            elif key == "EXDATE":
                for v in value.split(","):
                    cur["exdates"].add(parse_dt(v, params)[0])
            elif key == "STATUS":
                cur["status"] = value
    result = []
    for e in events:
        if e.get("status") == "CANCELLED":
            continue
        dur = (e["end"] - e["start"]) if "end" in e else (dt.timedelta(days=1) if e["allDay"] else dt.timedelta(hours=1))
        starts = expand(e["start"], e["rrule"], e["exdates"], win0 - dur, win1) if "rrule" in e else [e["start"]]
        text = " ".join([e.get("location", ""), e.get("description", ""), e.get("url", "")])
        link = re.search(r"https://[^\s<>\"]*(meet\.google|zoom\.us|teams\.microsoft|meet\.jit\.si|whereby|webex|proton\.me/meet)[^\s<>\"]*", text)
        for s in starts:
            if s + dur < win0 or s > win1:
                continue
            result.append({
                "title": e.get("title", "(no title)"),
                "start": s.isoformat(), "end": (s + dur).isoformat(),
                "allDay": e["allDay"], "location": e.get("location", ""),
                "join": link.group(0) if link else "", "calendar": name or "Calendar",
            })
    return result


def calendar(urls):
    os.makedirs(CACHE, exist_ok=True)
    cache_file = os.path.join(CACHE, "calendar.json")
    now = dt.datetime.now().astimezone()
    win0 = now.replace(hour=0, minute=0, second=0, microsecond=0) - dt.timedelta(days=35)
    win1 = win0 + dt.timedelta(days=35 + 70)
    events, errors = [], []
    proton, calendars = None, []
    if urls and urls[0] == "--proton":
        urls = urls[1:]
        proton = bridge_status_data()
        if proton["state"] in ("ready", "attention"):
            try:
                ev, calendars = bridge_events(win0, win1)
                events += ev
            except BridgeError as e:
                errors.append(f"Proton: {e}")
        else:
            errors.append(f"Proton: {proton['message']}")
    for i, url in enumerate(urls):
        url = url.strip()
        if not url:
            continue
        if url.startswith("webcal://"):
            url = "https://" + url[9:]
        if not url.startswith("https://"):
            errors.append(f"Link {i + 1} must start with https:// or webcal://")
            continue
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "cb-island/1.0"})
            with urllib.request.urlopen(req, timeout=12) as resp:
                text = resp.read(8_000_000).decode("utf-8", "replace")
            if "BEGIN:VCALENDAR" not in text:
                raise ValueError("not an ICS calendar")
            events += parse_ics(text, "", win0, win1)
        except Exception as e:  # keep going with the other links
            errors.append(f"Link {i + 1}: {e.__class__.__name__}: {e}"[:200])
    events.sort(key=lambda e: e["start"])
    result = {"events": events, "errors": errors, "fetched": now.isoformat(), "cached": False,
              "proton": proton, "calendars": calendars}
    if events or not errors:
        # Proton events are never written here: the bridge keeps them sealed with the keyring key and
        # serves them from that copy when offline. Only share-link (ICS) events are cached in plain text.
        try:
            keep = dict(result, events=[e for e in events if not e.get("proton")], calendars=[])
            fd = os.open(cache_file + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            with os.fdopen(fd, "w", encoding="utf-8") as fh:
                json.dump(keep, fh)
            os.replace(cache_file + ".tmp", cache_file)
        except OSError:
            pass
    elif os.path.isfile(cache_file):  # offline: last good copy
        try:
            old = json.load(open(cache_file, encoding="utf-8"))
            old["errors"], old["cached"] = errors, True
            old["proton"], old["calendars"] = proton, old.get("calendars") or []
            result = old
        except (OSError, ValueError):
            pass
    out(result)


# ------------------------------------------------------------------ Proton bridge (pcb, in this repo's bridge/)
# The bridge signs in to Proton itself and serves the calendars over CalDAV on 127.0.0.1. The island never
# sees the Proton password: sign-in runs `pcb login` in a terminal. It reads and writes events over CalDAV
# with an app password of its own (pcb client "cb-island"), which is never stored by the island.
PCB_CLIENT = "cb-island"
DAV_NS = {"D": "DAV:", "C": "urn:ietf:params:xml:ns:caldav", "A": "http://apple.com/ns/ical/"}


class BridgeError(Exception):
    pass


def pcb(*args, timeout=25):
    """Runs pcb --json and returns its envelope's data; raises BridgeError with pcb's message."""
    import subprocess
    exe = find_exe("pcb")
    if not exe:
        raise BridgeError("the bridge (pcb) isn't installed")
    try:
        p = subprocess.run([exe, "--json", "--non-interactive", *args], capture_output=True, text=True,
                           timeout=timeout, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        raise BridgeError("the bridge didn't answer")
    try:
        env = json.loads(p.stdout)
    except ValueError:
        raise BridgeError((p.stderr or p.stdout or "no answer").strip().splitlines()[-1][:200])
    if not env.get("ok"):
        err = env.get("error") or {}
        raise BridgeError(err.get("message") or "failed")
    return env.get("data") or {}


def bridge_status_data():
    """{state: missing|stopped|signed-out|ready|attention, address, message, alerts: [..]}"""
    if not find_exe("pcb"):
        return {"state": "missing", "address": "", "message": "The bridge isn't installed", "alerts": []}
    try:
        d = pcb("status")
    except BridgeError as e:
        return {"state": "stopped", "address": "", "message": str(e), "alerts": []}
    alerts = [a for a in (d.get("alerts") or [])]
    accounts = d.get("accounts") or []
    for a in accounts:
        alerts += a.get("alerts") or []
    msgs = [a.get("message", "") for a in alerts if a.get("severity") == "error"]
    if not d.get("daemon"):
        return {"state": "stopped", "address": "", "message": "The bridge isn't running", "alerts": msgs}
    acc = accounts[0] if accounts else {}
    login = acc.get("login") or {}
    address = acc.get("address") or login.get("address") or ""
    phase = login.get("phase") or acc.get("phase") or ""
    if not accounts or any(a.get("code") in ("needs-login", "logged-out", "relogin") for a in alerts) \
            or phase in ("logged-out", ""):
        return {"state": "signed-out", "address": address, "message": "Not signed in to Proton", "alerts": msgs}
    if msgs:
        return {"state": "attention", "address": address, "message": msgs[0], "alerts": msgs}
    return {"state": "ready", "address": address, "message": "Signed in" + (" as " + address if address else ""),
            "alerts": msgs}


def bridge_status():
    out(bridge_status_data())


def bridge_creds():
    """(base URL ending in /, password) for the island's own CalDAV client; created on first use."""
    try:
        c = pcb("client", "show", PCB_CLIENT, "--reveal")
    except BridgeError:
        pcb("client", "add", PCB_CLIENT)
        c = pcb("client", "show", PCB_CLIENT, "--reveal")
    url, pw = c.get("url") or "", c.get("password") or ""
    if not url or not pw:
        raise BridgeError("no CalDAV address or password from the bridge")
    if not re.match(r"^https?://(127\.0\.0\.1|localhost|\[::1\])(:\d+)?/", url):
        raise BridgeError("the bridge isn't on this computer")  # never send the password anywhere else
    return url.rstrip("/") + "/", pw


def dav(method, url, password, body=None, depth=None, headers=None):
    import base64
    h = {"Authorization": "Basic " + base64.b64encode(f"{PCB_CLIENT}:{password}".encode()).decode(),
         "User-Agent": "cb-island/1.0"}
    if body is not None:
        h["Content-Type"] = "application/xml; charset=utf-8"
    if depth is not None:
        h["Depth"] = depth
    h.update(headers or {})
    req = urllib.request.Request(url, data=body.encode() if isinstance(body, str) else body, headers=h,
                                 method=method)
    # No proxies: the bridge is local.
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(req, timeout=20) as resp:
            return resp.status, resp.read(16_000_000).decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        if e.code == 503:
            raise BridgeError("the bridge is busy or not signed in; try again shortly")
        if e.code == 401:
            raise BridgeError("the bridge refused the island's app password")
        if e.code == 412:
            raise BridgeError("that event already exists")
        if e.code == 403:
            raise BridgeError("that calendar is read-only")
        raise BridgeError(f"HTTP {e.code}")
    except urllib.error.URLError as e:
        raise BridgeError(f"can't reach the bridge ({e.reason})")


def bridge_calendars(base, pw):
    import xml.etree.ElementTree as ET
    body = ('<?xml version="1.0"?><D:propfind xmlns:D="DAV:" xmlns:C="urn:ietf:params:xml:ns:caldav" '
            'xmlns:A="http://apple.com/ns/ical/"><D:prop><D:resourcetype/><D:displayname/><A:calendar-color/>'
            '<D:current-user-privilege-set/><C:supported-calendar-component-set/></D:prop></D:propfind>')
    _, text = dav("PROPFIND", base + "calendars/me/", pw, body, depth="1")
    cals = []
    for r in ET.fromstring(text).findall("D:response", DAV_NS):
        href = (r.findtext("D:href", "", DAV_NS) or "").strip()
        props = {}
        for ps in r.findall("D:propstat", DAV_NS):
            if "200" in (ps.findtext("D:status", "", DAV_NS) or ""):
                prop = ps.find("D:prop", DAV_NS)
                for p in (prop if prop is not None else []):
                    props[p.tag] = p
        rt = props.get("{DAV:}resourcetype")
        if rt is None or rt.find("C:calendar", DAV_NS) is None:
            continue
        comps = props.get("{urn:ietf:params:xml:ns:caldav}supported-calendar-component-set")
        if comps is not None and not any(c.get("name") == "VEVENT" for c in comps):
            continue
        privs = props.get("{DAV:}current-user-privilege-set")
        writable = privs is not None and any(
            p.find("D:" + n, DAV_NS) is not None for p in privs.findall("D:privilege", DAV_NS)
            for n in ("write", "write-content", "bind", "all"))
        name = props.get("{DAV:}displayname")
        color = props.get("{http://apple.com/ns/ical/}calendar-color")
        cals.append({"href": href, "name": (name.text if name is not None else "") or "Calendar",
                     "color": ((color.text or "")[:7] if color is not None else ""), "writable": writable})
    return cals


def bridge_events(win0, win1):
    """Every Proton event in the window, repeats expanded by the bridge; and the calendars."""
    import urllib.parse
    import xml.etree.ElementTree as ET
    base, pw = bridge_creds()
    origin = "{0.scheme}://{0.netloc}".format(urllib.parse.urlsplit(base))
    z = lambda d: d.astimezone(UTC).strftime("%Y%m%dT%H%M%SZ")
    body = ('<?xml version="1.0"?><C:calendar-query xmlns:D="DAV:" xmlns:C="urn:ietf:params:xml:ns:caldav">'
            f'<D:prop><D:getetag/><C:calendar-data><C:expand start="{z(win0)}" end="{z(win1)}"/></C:calendar-data>'
            '</D:prop><C:filter><C:comp-filter name="VCALENDAR"><C:comp-filter name="VEVENT">'
            f'<C:time-range start="{z(win0)}" end="{z(win1)}"/></C:comp-filter></C:comp-filter></C:filter>'
            '</C:calendar-query>')
    cals = bridge_calendars(base, pw)
    events = []
    for cal in cals:
        _, text = dav("REPORT", origin + cal["href"], pw, body, depth="1")
        for r in ET.fromstring(text).findall("D:response", DAV_NS):
            data = r.find(".//C:calendar-data", DAV_NS)
            if data is None or not data.text:
                continue
            for e in parse_ics(data.text, cal["name"], win0, win1):
                e["color"] = cal["color"]
                e["proton"] = True
                events.append(e)
    return events, cals


def ics_text(s):
    return (s.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,")
            .replace("\r\n", "\\n").replace("\n", "\\n"))


def ics_fold(line):
    b = line.encode()
    if len(b) <= 75:
        return line
    parts, cur = [], b""
    for ch in line:
        cb = ch.encode()
        if len(cur) + len(cb) > (75 if not parts else 74):
            parts.append(cur.decode())
            cur = b""
        cur += cb
    parts.append(cur.decode())
    return "\r\n ".join(parts)


def bridge_add(argv):
    """bridge-add --calendar HREF --title T --start ISO --end ISO [--all-day 1] [--location L] [--notes N]
                  [--repeat daily|weekdays|weekly|biweekly|monthly|monthly-nth|yearly] [--repeat-count N]
                  [--repeat-until YYYY-MM-DD] [--alarm MINUTES_BEFORE[,…]]  (negative = after the start, all-day)"""
    import urllib.parse
    import uuid
    opts = {"calendar": "", "title": "", "start": "", "end": "", "all-day": "0", "location": "", "notes": "",
            "repeat": "", "repeat-count": "", "repeat-until": "", "alarm": ""}
    for i in range(0, len(argv) - 1, 2):
        if argv[i].startswith("--") and argv[i][2:] in opts:
            opts[argv[i][2:]] = argv[i + 1]
    title = opts["title"].strip()
    if not title:
        return out({"error": "the event needs a title"})
    try:
        start = dt.datetime.fromisoformat(opts["start"].replace("Z", "+00:00"))
        end = dt.datetime.fromisoformat(opts["end"].replace("Z", "+00:00")) if opts["end"] else None
    except ValueError:
        return out({"error": "the start or end time isn't valid"})
    all_day = opts["all-day"] == "1"
    try:
        rrule = repeat_rule(opts["repeat"], opts["repeat-count"], opts["repeat-until"], start, all_day)
        alarms = alarm_lines(opts["alarm"], title)
    except ValueError as e:
        return out({"error": str(e)})
    try:
        base, pw = bridge_creds()
        split = urllib.parse.urlsplit(base)
        href = opts["calendar"]
        if not href:
            cals = [c for c in bridge_calendars(base, pw) if c["writable"]]
            if not cals:
                return out({"error": "no Proton calendar can be written to"})
            href = cals[0]["href"]
        # Only paths inside the bridge's own tree: the app password goes nowhere else.
        if not href.startswith(split.path + "calendars/me/") or ".." in href or not href.endswith("/"):
            return out({"error": "that isn't one of the bridge's calendars"})
        uid = str(uuid.uuid4()) + "@cb-island"
        stamp = dt.datetime.now(UTC).strftime("%Y%m%dT%H%M%SZ")
        if all_day:
            d0 = start.date()
            d1 = end.date() if end and end.date() > d0 else d0 + dt.timedelta(days=1)
            when = [f"DTSTART;VALUE=DATE:{d0:%Y%m%d}", f"DTEND;VALUE=DATE:{d1:%Y%m%d}"]
        else:
            if start.tzinfo is None:
                start = start.astimezone()
            if end is not None and end.tzinfo is None:
                end = end.astimezone()
            if end is None or end <= start:
                end = start + dt.timedelta(hours=1)
            zone = local_zone()
            if zone:     # by zone name, so a repeating event keeps its time of day across daylight saving
                z = lambda d: d.astimezone(start.tzinfo).strftime("%Y%m%dT%H%M%S")
                when = [f"DTSTART;TZID={zone}:{z(start)}", f"DTEND;TZID={zone}:{z(end)}"]
            else:
                u = lambda d: d.astimezone(UTC).strftime("%Y%m%dT%H%M%SZ")
                when = [f"DTSTART:{u(start)}", f"DTEND:{u(end)}"]
        lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//CB Island//EN", "CALSCALE:GREGORIAN",
                 "BEGIN:VEVENT", f"UID:{uid}", f"DTSTAMP:{stamp}"] + when + [f"SUMMARY:{ics_text(title)}"]
        if opts["location"].strip():
            lines.append(f"LOCATION:{ics_text(opts['location'].strip())}")
        if opts["notes"].strip():
            lines.append(f"DESCRIPTION:{ics_text(opts['notes'].strip())}")
        if rrule:
            lines.append("RRULE:" + rrule)
        lines += alarms + ["END:VEVENT", "END:VCALENDAR"]
        ics = "\r\n".join(ics_fold(l) for l in lines) + "\r\n"
        url = f"{split.scheme}://{split.netloc}{href}{urllib.parse.quote(uid, safe="@")}.ics"
        dav("PUT", url, pw, ics.encode(), headers={"Content-Type": "text/calendar; charset=utf-8",
                                                     "If-None-Match": "*"})
    except BridgeError as e:
        return out({"error": str(e)})
    out({"ok": True, "uid": uid})


def local_zone():
    """This computer's time zone by IANA name (America/Los_Angeles), or "" if it can't tell."""
    tz = os.environ.get("TZ", "").lstrip(":")
    if tz and "/" in tz and not tz.startswith("/"):
        return tz
    try:
        target = os.path.realpath("/etc/localtime")
    except OSError:
        return ""
    m = re.search(r"zoneinfo/(?:posix/|right/)?([A-Za-z_]+(?:/[A-Za-z0-9_+\-]+)+)$", target)
    return m.group(1) if m else ""


WEEKDAYS = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]


def repeat_rule(kind, count, until, start, all_day):
    """An RRULE of the shapes Proton accepts (the bridge refuses others), or "" for none."""
    kind = (kind or "").strip()
    if kind in ("", "none"):
        return ""
    day = WEEKDAYS[start.weekday()]
    rules = {"daily": "FREQ=DAILY", "weekly": f"FREQ=WEEKLY;BYDAY={day}",
             "biweekly": f"FREQ=WEEKLY;INTERVAL=2;BYDAY={day}",
             "weekdays": "FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR", "monthly": f"FREQ=MONTHLY;BYMONTHDAY={start.day}",
             "yearly": "FREQ=YEARLY"}
    if kind == "monthly-nth":
        nth = (start.day - 1) // 7 + 1
        rule = f"FREQ=MONTHLY;BYDAY={day};BYSETPOS={-1 if nth == 5 else nth}"
    elif kind in rules:
        rule = rules[kind]
    else:
        raise ValueError("unknown repeat: " + kind)
    if kind == "weekdays" and start.weekday() > 4:
        raise ValueError("\"Every weekday\" has to start on a weekday")
    if count:
        n = int(count) if count.isdigit() else 0
        if not 1 <= n <= 49:
            raise ValueError("Proton repeats an event at most 49 times")
        rule += f";COUNT={n}"
    elif until:
        try:
            u = dt.date.fromisoformat(until)
        except ValueError:
            raise ValueError("the repeat end date isn't valid")
        if u < start.date():
            raise ValueError("the repeat ends before the event starts")
        if u > dt.date(2037, 12, 31):
            raise ValueError("Proton repeats events until 2037 at the latest")
        if all_day:
            rule += f";UNTIL={u:%Y%m%d}"
        else:   # the end of that day here, in UTC
            last = dt.datetime.combine(u, dt.time(23, 59, 59)).astimezone()
            rule += f";UNTIL={last.astimezone(UTC):%Y%m%dT%H%M%SZ}"
    return rule


def alarm_lines(spec, title):
    """VALARM lines for "15" (minutes before), "0" (at the start), "-540" (all day: 9:00 that day)…"""
    lines = []
    for part in [p.strip() for p in (spec or "").split(",") if p.strip()][:10]:
        if not re.fullmatch(r"-?\d+", part):
            raise ValueError("a reminder isn't a number of minutes")
        m = int(part)
        if m > 7000 * 24 * 60 or m < -(24 * 60 - 1):
            raise ValueError("a reminder is too far from the event")
        a = abs(m)
        d, rest = divmod(a, 24 * 60)
        h, mi = divmod(rest, 60)
        dur = "P" + (f"{d}D" if d else "") + ("T" + (f"{h}H" if h else "") + (f"{mi}M" if mi else "") if rest else "")
        if dur == "P":
            dur = "PT0S"
        lines += ["BEGIN:VALARM", "ACTION:DISPLAY", f"DESCRIPTION:{ics_text(title)}",
                  "TRIGGER:" + ("-" if m > 0 else "") + dur, "END:VALARM"]
    return lines


def bridge_login():
    """Opens a terminal running `pcb login`: the Proton password is typed into pcb, never into the island."""
    import shlex
    exe = find_exe("pcb")
    if not exe:
        return out({"error": "the bridge (pcb) isn't installed"})
    script = (f"{shlex.quote(exe)} login; echo; "
              "read -r -p 'Done. Press Enter to close this window. ' _")
    return terminal(["--folder", HOME], inner=["sh", "-c", script])


def bridge_logout():
    try:
        pcb("logout", timeout=40)
    except BridgeError as e:
        return out({"error": str(e)})
    out({"ok": True})


def bridge_start():
    """Starts the bridge's service, installing it first if it isn't."""
    try:
        try:
            pcb("service", "start")
        except BridgeError:
            pcb("install", timeout=60)
    except BridgeError as e:
        return out({"error": str(e)})
    out({"ok": True})


# ---- frame: blur shape for Plasma (same as island-panel/contents/code/frame.py) ----

def frame(r, t, rt, b, l):
    cw_l, cw_r, ch_t, ch_b = l + r, rt + r, t + r, b + r
    W, H = cw_l + 1 + cw_r, ch_t + 1 + ch_b          # 3x3 grid, 1px stretchable middle
    x2, y2 = cw_l + 1, ch_t + 1                      # where the right column / bottom row start
    clear = 'fill="#000" fill-opacity="0"'
    def piece(name, box, shape):
        bx, by, bw, bh = box
        return f'<g id="{name}"><rect x="{bx}" y="{by}" width="{bw}" height="{bh}" {clear}/>{shape}</g>'
    def arc(cx, cy, sx, sy, ex, ey):
        return f'<path d="M{sx},{sy} A{r},{r} 0 0 1 {ex},{ey} L{cx},{cy} Z" fill="#fff"/>'
    def rect(x, y, w, h):
        return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#fff"/>' if w > 0 and h > 0 else ''
    pieces = {
        "topleft":     ((0, 0, cw_l, ch_t), arc(cw_l, ch_t, l, ch_t, cw_l, t)),
        "top":         ((cw_l, 0, 1, ch_t), rect(cw_l, t, 1, r)),
        "topright":    ((x2, 0, cw_r, ch_t), arc(x2, ch_t, x2, t, x2 + r, ch_t)),
        "left":        ((0, ch_t, cw_l, 1), rect(l, ch_t, r, 1)),
        "center":      ((cw_l, ch_t, 1, 1), rect(cw_l, ch_t, 1, 1)),
        "right":       ((x2, ch_t, cw_r, 1), rect(x2, ch_t, r, 1)),
        "bottomleft":  ((0, y2, cw_l, ch_b), arc(cw_l, y2, cw_l, y2 + r, l, y2)),
        "bottom":      ((cw_l, y2, 1, ch_b), rect(cw_l, y2, 1, r)),
        "bottomright": ((x2, y2, cw_r, ch_b), arc(x2, y2, x2 + r, y2, x2, y2 + r)),
    }
    body = []
    for prefix in ("", "mask-"):
        for name, (box, shape) in pieces.items():
            body.append(piece(prefix + name, box, shape))
    # Zero margins: the window keeps exactly the size of what it shows (no frame padding added).
    for side in ("top", "bottom", "left", "right"):
        body.append(f'<rect id="hint-{side}-margin" x="0" y="0" width="0" height="0" {clear}/>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{"".join(body)}</svg>\n'

def plasma_script(js):
    """Run a Plasma desktop script in plasmashell; returns what it print()ed (or None)."""
    import subprocess
    try:
        p = subprocess.run(["dbus-send", "--session", "--print-reply", "--dest=org.kde.plasmashell", "/PlasmaShell",
                            "org.kde.PlasmaShell.evaluateScript", "string:" + js],
                           capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired):
        return None
    if p.returncode != 0:
        return None
    m = re.search(r'string "(.*)"\s*$', p.stdout, re.S)
    return m.group(1) if m else ""


def icons_filter(act):
    """Folder View's own file filter ("hide files matching *") on every desktop. act: status|show|hide.
    The filter you had before is kept in the desktop's settings and put back by show. -> (desktops, hidden)"""
    js = ("var act='%s',ds=desktops(),n=0,hid=0;"
          "function isHid(d){return Number(d.readConfig('filterMode',0))==2&&String(d.readConfig('filterPattern','*'))=='*'}"
          "for(var i=0;i<ds.length;i++){var d=ds[i];if(d.type!='org.kde.plasma.folder')continue;"
          "d.currentConfigGroup=['General'];n++;if(isHid(d))hid++}"
          "if(act!='status'){var want=act=='hide';for(var i=0;i<ds.length;i++){var d=ds[i];if(d.type!='org.kde.plasma.folder')continue;"
          "d.currentConfigGroup=['General'];var h=isHid(d);"
          "if(want&&!h){d.writeConfig('cbIslandFilterMode',Number(d.readConfig('filterMode',0)));"
          "d.writeConfig('cbIslandFilterPattern',String(d.readConfig('filterPattern','*')));"
          "d.writeConfig('filterMode',2);d.writeConfig('filterPattern','*');d.reloadConfig()}"
          "else if(!want&&h){var m=Number(d.readConfig('cbIslandFilterMode',0)),p=String(d.readConfig('cbIslandFilterPattern','*'));"
          "if(m==2&&p=='*')m=0;d.writeConfig('filterMode',m);d.writeConfig('filterPattern',p);d.reloadConfig()}}"
          "hid=want?n:0}"
          "print(n+','+hid)") % act
    raw = plasma_script(js)
    if raw is None or not re.fullmatch(r"\d+,\d+", raw.strip()):
        return None
    n, hid = (int(v) for v in raw.strip().split(","))
    return n, hid > 0


def desktop_icons(argv):
    """desktop-icons [status|show|hide|toggle] -> {"hidden": bool}.
    While the CB Monitor theme is on, it hides icons itself (cb-theme icons hide|show), so that is used;
    otherwise Folder View's file filter hides them. Show undoes both."""
    import shutil, subprocess
    act = argv[0] if argv else "status"
    if act not in ("status", "show", "hide", "toggle"):
        return out({"error": "usage: desktop-icons status|show|hide|toggle"})
    cbdir = os.path.expanduser("~/.config/cb-monitor")
    def read(name):
        try:
            with open(os.path.join(cbdir, name)) as f:
                return f.read().strip()
        except OSError:
            return ""
    cb = shutil.which("cb-theme") or (os.path.expanduser("~/.local/bin/cb-theme")
                                      if os.access(os.path.expanduser("~/.local/bin/cb-theme"), os.X_OK) else None)
    cb_on = bool(cb) and read("current") in ("day", "night")
    def cb_hidden():
        return read("icons") == "hidden"
    f = icons_filter("status")
    if f is None:
        return out({"error": "couldn't reach the Plasma desktop"})
    if f[0] == 0:
        return out({"error": "the desktop isn't a Folder View, so it has no icons to hide", "supported": False})
    hidden = f[1] or cb_hidden()
    if act == "toggle":
        act = "show" if hidden else "hide"
    if act == "hide" and not hidden:
        if cb_on:
            subprocess.run([cb, "icons", "hide"], capture_output=True, timeout=30)
        else:
            icons_filter("hide")
    elif act == "show" and hidden:
        if cb_hidden() and cb:
            subprocess.run([cb, "icons", "show"], capture_output=True, timeout=30)
        if f[1]:
            icons_filter("show")
    if act != "status":
        f = icons_filter("status")
        hidden = bool(f and f[1]) or cb_hidden()
    out({"hidden": hidden, "supported": True})


def screens():
    """screens: the screens as Plasma numbers them (0 = primary) -> {"screens": [{id, x, y, w, h}]}."""
    js = ("var o=[];for(var i=0;i<screenCount;i++){var g=screenGeometry(i);"
          "o.push([i,g.x,g.y,g.width,g.height].join(','))}print(o.join(';'))")
    raw = plasma_script(js)
    if raw is None:
        return out({"error": "couldn't ask Plasma for the screens"})
    # Plasma's screen 0 isn't always the primary monitor: find it from KDE's display settings by position.
    prim = None
    try:
        import subprocess
        outs = json.loads(subprocess.run(["kscreen-doctor", "-j"], capture_output=True, text=True, timeout=5).stdout)["outputs"]
        p = min((o for o in outs if o.get("enabled")), key=lambda o: o.get("priority") or 99)["pos"]
        prim = (p["x"], p["y"])
    except Exception:
        pass
    lst = []
    for part in filter(None, raw.strip().split(";")):
        i, x, y, w, hh = (int(v) for v in part.split(","))
        lst.append({"id": i, "x": x, "y": y, "w": w, "h": hh, "primary": (x, y) == prim if prim else i == 0})
    out({"screens": lst})


def move_screen(argv):
    """move-screen PANEL_ID SCREEN: move the island's panel to a screen, and remember it for cb-theme."""
    if len(argv) < 2 or not argv[0].isdigit() or not argv[1].isdigit():
        return out({"error": "usage: move-screen PANEL_ID SCREEN"})
    pid, sc = int(argv[0]), int(argv[1])
    raw = plasma_script(f"var c=panelById({pid});if(c&&{sc}<screenCount){{c.screen={sc};print('ok')}}else print('no')")
    if raw is None or raw.strip() != "ok":
        return out({"error": "Plasma couldn't move the island (is that screen connected?)"})
    try:
        d = os.path.expanduser("~/.config/cb-monitor")
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, "island-screen"), "w") as f:
            f.write(f"{sc}\n")
    except OSError:
        pass
    out({"ok": True, "screen": sc})


def panel_height(argv):
    """panel-height PANEL_ID PX: set the island panel's thickness (so a taller pill fits). No-op if already that."""
    if len(argv) < 2 or not argv[0].isdigit() or not argv[1].isdigit():
        return out({"error": "usage: panel-height PANEL_ID PX"})
    pid, px = int(argv[0]), max(24, min(96, int(argv[1])))
    raw = plasma_script(f"var c=panelById({pid});if(c){{if(c.height!={px})c.height={px};print('ok')}}else print('no')")
    out({"ok": raw is not None and raw.strip() == "ok", "height": px})


def panel_align(argv):
    """panel-align PANEL_ID left|center|right: line the island's panel up along the top edge. No-op if already so."""
    if len(argv) < 2 or not argv[0].isdigit() or argv[1] not in ("left", "center", "right"):
        return out({"error": "usage: panel-align PANEL_ID left|center|right"})
    pid, al = int(argv[0]), argv[1]
    raw = plasma_script(f"var c=panelById({pid});if(c){{if(c.alignment!='{al}')c.alignment='{al}';print('ok')}}else print('no')")
    out({"ok": raw is not None and raw.strip() == "ok", "alignment": al})


def panel_hiding(argv):
    """panel-hiding PANEL_ID none|windowsgobelow: whether maximised windows stop below the island or go under it."""
    if len(argv) < 2 or not argv[0].isdigit() or argv[1] not in ("none", "windowsgobelow"):
        return out({"error": "usage: panel-hiding PANEL_ID none|windowsgobelow"})
    pid, mode = int(argv[0]), argv[1]
    # Set it every time: Plasma 6.8 reads "windowsgobelow" back as "none", so the current value can't be trusted.
    raw = plasma_script(f"var c=panelById({pid});if(c){{c.hiding='{mode}';print('ok')}}else print('no')")
    out({"ok": raw is not None and raw.strip() == "ok", "hiding": mode})


# ---------------------------------------------------------------- equalizer
# A 10-band equalizer as a PipeWire filter-chain "smart filter": WirePlumber puts it in front of the
# current output device, so every app goes through it and it follows you when you switch outputs.
# Runs in PipeWire's own filter-chain service; the file below is its only setting (gains included).
EQ_FREQS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
EQ_NODE = "effect_input.cb_island_eq"
EQ_CONF = os.path.expanduser("~/.config/pipewire/filter-chain.conf.d/cb-island-eq.conf")


def eq_conf_text(gains):
    nodes, links = [], []
    for i, (f, g) in enumerate(zip(EQ_FREQS, gains), 1):
        label = "bq_lowshelf" if i == 1 else "bq_highshelf" if i == len(EQ_FREQS) else "bq_peaking"
        nodes.append(f'          {{ type = builtin name = eq_band_{i} label = {label} '
                     f'control = {{ "Freq" = {float(f)} "Q" = 1.41 "Gain" = {float(g):.1f} }} }}')
        if i > 1:
            links.append(f'          {{ output = "eq_band_{i-1}:Out" input = "eq_band_{i}:In" }}')
    return ("# CB Island equalizer (written by the island; Controls tab → Equalizer). Remove it there.\n"
            "context.modules = [\n  { name = libpipewire-module-filter-chain\n    args = {\n"
            '      node.description = "CB Island Equalizer"\n      media.name = "CB Island Equalizer"\n'
            "      filter.graph = {\n        nodes = [\n" + "\n".join(nodes) + "\n        ]\n"
            "        links = [\n" + "\n".join(links) + "\n        ]\n      }\n"
            "      audio.channels = 2\n      audio.position = [ FL FR ]\n"
            f'      capture.props = {{ node.name = "{EQ_NODE}" media.class = Audio/Sink '
            'filter.smart = true filter.smart.name = "cb-island-eq" }\n'
            '      playback.props = { node.name = "effect_output.cb_island_eq" node.passive = true '
            'filter.smart = true filter.smart.name = "cb-island-eq" }\n'
            "    }\n  }\n]\n")


def eq_conf_gains():
    try:
        with open(EQ_CONF) as f:
            txt = f.read()
    except OSError:
        return None
    g = [float(x) for x in re.findall(r'"Gain"\s*=\s*(-?[\d.]+)', txt)]
    return g if len(g) == len(EQ_FREQS) else None


def eq_node_id():
    import subprocess
    try:
        dump = json.loads(subprocess.run(["pw-dump"], capture_output=True, text=True, timeout=10).stdout or "[]")
    except Exception:
        return None
    for o in dump:
        props = ((o.get("info") or {}).get("props") or {})
        if o.get("type") == "PipeWire:Interface:Node" and props.get("node.name") == EQ_NODE:
            return o.get("id")
    return None


def eq_systemctl(*args):
    import subprocess
    return subprocess.run(["systemctl", "--user", *args], capture_output=True, text=True, timeout=20)


def eq(argv):
    """eq status | setup | set G1,...,G10 | remove  -> {"installed", "running", "gains", "freqs"}"""
    import subprocess, time
    act = argv[0] if argv else "status"
    if act == "setup":
        if eq_conf_gains() is None:
            writePrivate_text(EQ_CONF, eq_conf_text([0.0] * len(EQ_FREQS)))
        r = eq_systemctl("enable", "--now", "filter-chain.service")
        if r.returncode != 0:
            return out({"error": "couldn't start PipeWire's filter-chain service: " + (r.stderr or "").strip()[:200]})
        eq_systemctl("restart", "filter-chain.service")
        for _ in range(20):
            if eq_node_id() is not None:
                break
            time.sleep(0.25)
    elif act == "set":
        try:
            gains = [max(-12.0, min(12.0, float(x))) for x in (argv[1] if len(argv) > 1 else "").split(",")]
        except ValueError:
            gains = []
        if len(gains) != len(EQ_FREQS):
            return out({"error": "usage: eq set G1,...,G10 (dB, -12..12)"})
        if eq_conf_gains() is None:
            return out({"error": "the equalizer isn't set up"})
        nid = eq_node_id()
        if nid is not None:
            params = " ".join(f'"eq_band_{i}:Gain" {g:.1f}' for i, g in enumerate(gains, 1))
            subprocess.run(["pw-cli", "set-param", str(nid), "Props", "{ params = [ " + params + " ] }"],
                           capture_output=True, text=True, timeout=10)
        writePrivate_text(EQ_CONF, eq_conf_text(gains))     # so it comes back the same after a restart
    elif act == "remove":
        try:
            os.remove(EQ_CONF)
        except OSError:
            pass
        d = os.path.dirname(EQ_CONF)
        others = [f for f in (os.listdir(d) if os.path.isdir(d) else []) if f.endswith(".conf")]
        if others:
            eq_systemctl("restart", "filter-chain.service")
        else:
            eq_systemctl("disable", "--now", "filter-chain.service")
    elif act != "status":
        return out({"error": "usage: eq status|setup|set G1,...,G10|remove"})
    gains = eq_conf_gains()
    out({"installed": gains is not None, "running": eq_node_id() is not None,
         "gains": gains or [0.0] * len(EQ_FREQS), "freqs": EQ_FREQS})


def writePrivate_text(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    os.replace(tmp, path)


def frame_cmd(argv):
    """frame RADIUS TOP RIGHT BOTTOM LEFT: write a Plasma frame SVG for a rounded rect (blur shape)."""
    try:
        r, t, rt, b, l = (max(0, int(round(float(v)))) for v in argv[:5])
    except Exception:
        print(json.dumps({"error": "usage: frame.py RADIUS TOP RIGHT BOTTOM LEFT"})); return
    d = os.path.join(os.path.expanduser("~"), ".cache", "cb-island")
    os.makedirs(d, exist_ok=True)
    p = os.path.join(d, f"frame2-{r}-{t}-{rt}-{b}-{l}.svg")
    if not os.path.exists(p):
        tmp = p + ".tmp"
        with open(tmp, "w") as f:
            f.write(frame(r, t, rt, b, l))
        os.replace(tmp, p)
    print(json.dumps({"path": p}))


# ---- spectrum: start (or find) the little server behind the music tab's live spectrum ----
def spectrum():
    import subprocess, time as _t
    run = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "cb-island-spectrum.port")

    def alive():
        try:
            port = int(open(run).read().strip())
            urllib.request.urlopen(f"http://127.0.0.1:{port}/bands", timeout=0.5).read()
            return port
        except Exception:
            return 0
    port = alive()
    if not port:
        try:
            os.remove(run)
        except OSError:
            pass
        here = os.path.dirname(os.path.abspath(__file__))
        subprocess.Popen(["python3", "-I", os.path.join(here, "spectrum.py")], start_new_session=True,
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(30):
            _t.sleep(0.1)
            port = alive()
            if port:
                break
    out({"port": port} if port else {"error": "couldn't start the spectrum (needs parec)"})


# ---- weather: Open-Meteo (free, no key). Only the place name you typed and its coordinates are sent. ----
def weather(argv):
    import time as _t
    import urllib.parse
    place = (argv[0] if argv else "").strip()
    unit = argv[1] if len(argv) > 1 and argv[1] in ("c", "f") else "c"
    if not place:
        out({"error": "no place", "needsPlace": True})
        return
    os.makedirs(CACHE, exist_ok=True)
    cfile = os.path.join(CACHE, "weather.json")
    try:
        cache = json.load(open(cfile))
    except Exception:
        cache = {}
    key = place.lower() + "|" + unit
    hit = cache.get("forecast", {})
    if hit.get("key") == key and _t.time() - hit.get("at", 0) < 900:
        out(hit["data"])
        return

    def get(url):
        req = urllib.request.Request(url, headers={"User-Agent": "cb-island/1.0"})
        with urllib.request.urlopen(req, timeout=12) as r:
            return json.loads(r.read().decode())
    geo = cache.get("geo", {})
    if geo.get("place") != place.lower():
        m = re.match(r"^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$", place)
        if m:
            geo = {"place": place.lower(), "lat": float(m.group(1)), "lon": float(m.group(2)), "name": place}
        else:
            name = place.split(",")[0].strip()
            g = get("https://geocoding-api.open-meteo.com/v1/search?count=5&format=json&name=" + urllib.parse.quote(name))
            res = g.get("results") or []
            rest = [x.strip().lower() for x in place.split(",")[1:] if x.strip()]
            pick = None
            for r in res:   # "Portland, OR" / "Paris, France": match the rest against region or country
                hay = " ".join(str(r.get(k, "")) for k in ("admin1", "country", "country_code")).lower()
                if all(w in hay or w.upper() == str(r.get("country_code", "")) for w in rest):
                    pick = r
                    break
            pick = pick or (res[0] if res else None)
            if not pick:
                out({"error": f"couldn't find \"{place}\"", "needsPlace": True})
                return
            geo = {"place": place.lower(), "lat": pick["latitude"], "lon": pick["longitude"],
                   "name": ", ".join(x for x in (pick.get("name"), pick.get("admin1") or pick.get("country")) if x)}
        cache["geo"] = geo
    q = ("https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s&timezone=auto&forecast_days=7"
         "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day"
         "&hourly=temperature_2m,weather_code,precipitation_probability,is_day"
         "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max"
         % (geo["lat"], geo["lon"]))
    if unit == "f":
        q += "&temperature_unit=fahrenheit&wind_speed_unit=mph"
    w = get(q)
    cur, hr, dy = w.get("current", {}), w.get("hourly", {}), w.get("daily", {})
    now = cur.get("time", "")
    start = 0
    for i, t in enumerate(hr.get("time", [])):
        if t[:13] >= now[:13]:
            start = i
            break
    hours = [{"t": hr["time"][i][11:16], "temp": round(hr["temperature_2m"][i]), "code": hr["weather_code"][i],
              "pop": hr["precipitation_probability"][i] or 0, "day": hr["is_day"][i]}
             for i in range(start, min(start + 12, len(hr.get("time", []))))]
    days = [{"date": dy["time"][i], "code": dy["weather_code"][i], "max": round(dy["temperature_2m_max"][i]),
             "min": round(dy["temperature_2m_min"][i]), "pop": dy["precipitation_probability_max"][i] or 0}
            for i in range(len(dy.get("time", [])))]
    data = {"place": geo["name"], "unit": unit,
            "temp": round(cur.get("temperature_2m", 0)), "feels": round(cur.get("apparent_temperature", 0)),
            "humidity": cur.get("relative_humidity_2m", 0), "wind": round(cur.get("wind_speed_10m", 0)),
            "windUnit": "mph" if unit == "f" else "km/h", "code": cur.get("weather_code", 0), "day": cur.get("is_day", 1),
            "sunrise": (dy.get("sunrise") or [""])[0][11:16], "sunset": (dy.get("sunset") or [""])[0][11:16],
            "hours": hours, "days": days}
    cache["forecast"] = {"key": key, "at": _t.time(), "data": data}
    try:
        tmp = cfile + ".tmp"
        with open(tmp, "w") as f:
            json.dump(cache, f)
        os.replace(tmp, cfile)
    except OSError:
        pass
    out(data)


# ---- claude-hook: answer Claude Code's permission prompts from the island (a PermissionRequest hook) ----
def claude_hook(argv):
    act = argv[0] if argv else "status"
    wait = argv[1] if len(argv) > 1 and argv[1].isdigit() else "60"
    path = os.path.join(HOME, ".claude", "settings.json")
    script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "claude-approve.py")
    try:
        with open(path) as f:
            cfg = json.load(f)
    except FileNotFoundError:
        cfg = {}
    except Exception as e:
        out({"error": f"couldn't read {path}: {e}"})
        return
    hooks = cfg.get("hooks") if isinstance(cfg.get("hooks"), dict) else {}
    groups = hooks.get("PermissionRequest") if isinstance(hooks.get("PermissionRequest"), list) else []

    def ours(g):
        return any("claude-approve.py" in str(h.get("command", "")) for h in (g.get("hooks") or []) if isinstance(h, dict))
    on = any(ours(g) for g in groups if isinstance(g, dict))
    if act == "status":
        out({"on": on})
        return
    if act not in ("on", "off"):
        out({"error": "usage: claude-hook status|on|off [WAIT]"})
        return
    keep = [g for g in groups if not (isinstance(g, dict) and ours(g))]
    if act == "on":
        keep.append({"hooks": [{"type": "command", "timeout": int(wait) + 30,
                                "command": "python3 -I '%s' %s" % (script.replace("'", "'\\''"), wait)}]})
    if keep:
        hooks["PermissionRequest"] = keep
    else:
        hooks.pop("PermissionRequest", None)
    if hooks:
        cfg["hooks"] = hooks
    else:
        cfg.pop("hooks", None)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bak = path + ".before-cb-island"
    if os.path.exists(path) and not os.path.exists(bak):
        import shutil
        shutil.copy2(path, bak)      # one-time backup of your settings, before the island first touched them
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(cfg, f, indent=2)
        f.write("\n")
    os.replace(tmp, path)
    out({"on": act == "on"})



# ---------------------------------------------------------------- the parts outside the widget
# A .plasmoid file carries the panel layout (contents/panel), panel.sh and diagnose.sh (contents/code).
# `refresh` runs each time the island starts, so upgrading from a file also updates the panel layout and the
# cb-island-panel command. Installed with install.sh there's nothing bundled, and this changes nothing.
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = "pixelurbia/cb-island"


def pkg_version(meta):
    try:
        with open(meta) as f:
            return json.load(f)["KPlugin"].get("Version", "")
    except (OSError, ValueError, KeyError):
        return None


def refresh_parts():
    """Installs/upgrades the bundled panel layout and ~/.local/bin/cb-island-panel when they differ.
    Returns the panel.sh to use, or None."""
    import subprocess
    panel_pkg = os.path.join(HERE, "..", "panel")
    if os.path.isfile(os.path.join(panel_pkg, "metadata.json")):
        have = pkg_version(os.path.join(HOME, ".local/share/plasma/plasmoids/org.cbmonitor.islandpanel/metadata.json"))
        want = pkg_version(os.path.join(panel_pkg, "metadata.json"))
        if have != want:
            mode = "--install" if have is None else "--upgrade"
            try:
                subprocess.run(["kpackagetool6", "--type", "Plasma/Applet", mode, panel_pkg],
                               capture_output=True, timeout=30)
            except (OSError, subprocess.TimeoutExpired):
                pass
    cmd = os.path.join(HOME, ".local/bin/cb-island-panel")
    bundled = os.path.join(HERE, "panel.sh")
    if os.path.isfile(bundled):
        try:
            with open(bundled) as a:
                text = a.read()
            try:
                with open(cmd) as b:
                    same = b.read() == text
            except OSError:
                same = False
            if not same:
                os.makedirs(os.path.dirname(cmd), exist_ok=True)
                with open(cmd + ".tmp", "w") as b:
                    b.write(text)
                os.chmod(cmd + ".tmp", 0o755)
                os.replace(cmd + ".tmp", cmd)
        except OSError:
            pass
        return bundled
    return cmd if os.path.isfile(cmd) else None


def refresh():
    refresh_parts()
    out({"ok": True})


def extras_status():
    """What's installed besides the widget: the bridge, the cb-island-panel command, diagnose.sh."""
    pcb_exe = find_exe("pcb")
    ver = ""
    if pcb_exe:
        try:
            ver = (pcb("version", timeout=10) or {}).get("version", "")
        except BridgeError:
            pass
    out({"pcb": bool(pcb_exe), "pcbPath": pcb_exe or "", "pcbVersion": ver,
         "panelCmd": os.path.isfile(os.path.join(HOME, ".local/bin/cb-island-panel")),
         "diagnose": os.path.isfile(os.path.join(HERE, "diagnose.sh")) or bool(find_exe("cb-island-diagnose")),
         "version": pkg_version(os.path.join(HERE, "..", "..", "metadata.json")) or ""})


def diagnose():
    """Opens a terminal running diagnose.sh (bundled in the .plasmoid file)."""
    import shlex
    script = os.path.join(HERE, "diagnose.sh")
    if not os.path.isfile(script):
        return out({"error": "diagnose.sh isn't in this package: run it from the cb-island folder"})
    run = (f"bash {shlex.quote(script)}; echo; "
           "read -r -p 'Done. Copy anything useful from above, then press Enter to close. ' _")
    return terminal(["--folder", HOME], inner=["sh", "-c", run])


def bridge_install():
    """Downloads the Proton bridge (pcb) built for this version from the GitHub release, checks it against the
    release's SHA256SUMS, installs it to ~/.local/bin/pcb and starts its service. Never asks for a password."""
    import hashlib
    import platform
    import subprocess
    arch = {"x86_64": "amd64", "amd64": "amd64", "aarch64": "arm64", "arm64": "arm64"}.get(platform.machine().lower())
    if not arch:
        return out({"error": f"no bridge build for {platform.machine()}: build it from the cb-island folder (make install in bridge/)"})
    name = f"pcb-linux-{arch}"
    ver = pkg_version(os.path.join(HERE, "..", "..", "metadata.json")) or ""
    bases = ([f"https://github.com/{REPO}/releases/download/v{ver}/"] if ver else []) + \
            [f"https://github.com/{REPO}/releases/latest/download/"]

    def get(url, limit):
        req = urllib.request.Request(url, headers={"User-Agent": "cb-island"})
        with urllib.request.urlopen(req, timeout=60) as r:
            data = r.read(limit + 1)
        if len(data) > limit:
            raise ValueError("download too big")
        return data

    last = "no release found"
    for base in bases:
        try:
            sums = get(base + "SHA256SUMS", 64 * 1024).decode("utf-8", "replace")
        except (urllib.error.URLError, OSError, ValueError) as e:
            last = f"couldn't fetch the checksums ({e})"
            continue
        want = None
        for line in sums.splitlines():
            parts = line.split()
            if len(parts) == 2 and parts[1].lstrip("*") == name and re.fullmatch(r"[0-9a-f]{64}", parts[0]):
                want = parts[0]
        if not want:
            last = f"this release has no {name}"
            continue
        try:
            data = get(base + name, 200 * 1024 * 1024)
        except (urllib.error.URLError, OSError, ValueError) as e:
            last = f"download failed ({e})"
            continue
        if hashlib.sha256(data).hexdigest() != want:
            return out({"error": "the download didn't match its checksum; nothing was installed"})
        dest = os.path.join(HOME, ".local/bin/pcb")
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        with open(dest + ".tmp", "wb") as f:
            f.write(data)
        os.chmod(dest + ".tmp", 0o755)
        os.replace(dest + ".tmp", dest)
        try:
            pcb("install", timeout=60)       # its systemd user service (pcb serve)
        except BridgeError as e:
            return out({"ok": True, "path": dest, "note": f"installed, but the service didn't start: {e}"})
        return out({"ok": True, "path": dest, "from": base})
    out({"error": last})


# ---------------------------------------------------------------- system details (System tab)
# sysinfo cpu|ram|gpu|net: two snapshots half a second apart, so the numbers are "right now".
def _read(path, default=""):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return default


def _procs():
    """{pid: (name, cpu_ticks, rss_bytes)} for every process we can see."""
    page = os.sysconf("SC_PAGE_SIZE")
    res = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        st = _read(f"/proc/{d}/stat")
        if not st:
            continue
        r = st.rfind(")")
        name = st[st.find("(") + 1:r]
        f = st[r + 2:].split()
        try:
            ticks = int(f[11]) + int(f[12])
            rss = int(f[21]) * page
        except (IndexError, ValueError):
            continue
        res[int(d)] = (name, ticks, rss)
    return res


_INTERP = {"python", "python3", "bash", "sh", "node", "java", "perl", "ruby", "env", "wine", "wine64",
           "wine64-preloader", "wine-preloader", "bwrap", "flatpak", "electron", "zypak-helper"}


def _app_name(pid, comm):
    """A friendlier name than the 15-character comm: the program from the command line (Firefox's
    "Isolated Web Co" helpers count as firefox, Windows games under Proton by their .exe)."""
    cmd = _read(f"/proc/{pid}/cmdline").split("\0")[0].strip()
    if not cmd:
        return comm
    if "\\" in cmd or re.match(r"^[A-Za-z]:", cmd):
        base = re.split(r"[\\/]", cmd)[-1]
    else:
        if " " in cmd and not os.path.exists(cmd):
            cmd = cmd.split(" ")[0]
        base = os.path.basename(cmd)
    if base.lower().endswith(".exe"):
        base = base[:-4]
    if base.endswith("-bin"):
        base = base[:-4]
    if not base or base in _INTERP or base == "exe" or re.fullmatch(r"python3?(\.\d+)?", base):
        return comm
    return base


def _group(rows, key, top=8):
    """Sum rows by app name; [{name, count, value}] largest first."""
    g = {}
    for name, v in rows:
        e = g.setdefault(name, [0, 0])
        e[0] += 1
        e[1] += v
    out_ = [{"name": n, "count": c, key: v} for n, (c, v) in g.items()]
    out_.sort(key=lambda e: -e[key])
    return out_[:top]


def _cpu_times():
    res = []
    for line in _read("/proc/stat").splitlines():
        if not line.startswith("cpu"):
            break
        v = [int(x) for x in line.split()[1:]]
        idle = v[3] + (v[4] if len(v) > 4 else 0)
        res.append((sum(v[:8]), idle))
    return res


def _hwmon(names):
    for h in glob.glob("/sys/class/hwmon/hwmon*"):
        if _read(h + "/name").strip() in names:
            return h
    return None


def sys_cpu():
    import time
    ncpu = os.cpu_count() or 1
    hz = os.sysconf("SC_CLK_TCK")
    a, ta, t0 = _procs(), _cpu_times(), time.monotonic()
    time.sleep(0.5)
    b, tb, t1 = _procs(), _cpu_times(), time.monotonic()
    dt_ = max(0.05, t1 - t0)
    cores = []
    for (s0, i0), (s1, i1) in zip(ta, tb):
        d = s1 - s0
        cores.append(round(100 * (d - (i1 - i0)) / d, 1) if d > 0 else 0)
    rows = []
    for pid, (name, ticks, _) in b.items():
        if pid in a:
            pct = 100 * (ticks - a[pid][1]) / hz / dt_ / ncpu
            if pct > 0.05:
                rows.append((_app_name(pid, name), pct))
    model = ""
    mhz = []
    for line in _read("/proc/cpuinfo").splitlines():
        if line.startswith("model name") and not model:
            model = line.split(":", 1)[1].strip()
        elif line.startswith("cpu MHz"):
            try:
                mhz.append(float(line.split(":", 1)[1]))
            except ValueError:
                pass
    temp = None
    h = _hwmon(("k10temp", "coretemp", "zenpower", "cpu_thermal"))
    if h:
        t = _read(h + "/temp1_input").strip()
        temp = round(int(t) / 1000) if t.isdigit() else None
    load = _read("/proc/loadavg").split()[:3]
    out({"total": cores[0] if cores else 0, "cores": cores[1:], "model": model,
         "mhz": round(sum(mhz) / len(mhz)) if mhz else None, "maxMhz": round(max(mhz)) if mhz else None,
         "temp": temp, "load": load, "procs": len(b),
         "top": [dict(e, value=round(e["value"], 1)) for e in _group(rows, "value")]})


def sys_ram():
    mi = {}
    for line in _read("/proc/meminfo").splitlines():
        k, _, v = line.partition(":")
        try:
            mi[k] = int(v.split()[0]) * 1024
        except (IndexError, ValueError):
            pass
    total, avail = mi.get("MemTotal", 0), mi.get("MemAvailable", 0)
    cache = mi.get("Cached", 0) + mi.get("Buffers", 0) + mi.get("SReclaimable", 0) - mi.get("Shmem", 0)
    rows = [(_app_name(pid, name), rss) for pid, (name, _, rss) in _procs().items() if rss > 0]
    out({"total": total, "used": total - avail, "available": avail, "cache": max(0, cache),
         "swapTotal": mi.get("SwapTotal", 0), "swapUsed": mi.get("SwapTotal", 0) - mi.get("SwapFree", 0),
         "zram": os.path.exists("/sys/block/zram0"),
         "top": _group(rows, "value")})


def _drm_clients():
    """{(pdev, client_id): (pid, name, engine_ns, vram_bytes)} from /proc/PID/fdinfo (processes we can see)."""
    res = {}
    unit = {"KiB": 1024, "MiB": 1024 ** 2, "GiB": 1024 ** 3, "B": 1}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            fds = os.listdir(f"/proc/{d}/fd")
        except OSError:
            continue
        name = None
        for fd in fds:
            try:
                if not os.readlink(f"/proc/{d}/fd/{fd}").startswith("/dev/dri/"):
                    continue
            except OSError:
                continue
            info = {}
            for line in _read(f"/proc/{d}/fdinfo/{fd}").splitlines():
                k, _, v = line.partition(":")
                info[k] = v.strip()
            cid = info.get("drm-client-id")
            if not cid:
                continue
            key = (info.get("drm-pdev", ""), cid)
            if key in res:
                continue
            ns = 0
            vram = shared = 0
            for k, v in info.items():
                if k.startswith("drm-engine-") and not k.startswith("drm-engine-capacity"):
                    try:
                        ns += int(v.split()[0])
                    except (IndexError, ValueError):
                        pass
                elif k in ("drm-total-vram", "drm-memory-vram", "drm-shared-vram"):
                    p = v.split()
                    try:
                        n = int(p[0]) * unit.get(p[1] if len(p) > 1 else "B", 1)
                    except (IndexError, ValueError):
                        continue
                    if k == "drm-shared-vram":
                        shared = n
                    elif k == "drm-total-vram" or "drm-total-vram" not in info:
                        vram = n             # drm-memory-vram is the old, much larger count: only a fallback
            vram = max(0, vram - shared)     # only its own memory: shared buffers (windows, video) count once
            if name is None:
                name = _app_name(int(d), _read(f"/proc/{d}/comm").strip())
            res[key] = (int(d), name, ns, vram)
    return res


def sys_gpu():
    import subprocess
    import time
    cards = []
    nv = find_exe("nvidia-smi")
    if nv:
        try:
            p = subprocess.run([nv, "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw",
                                "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=10)
            for line in p.stdout.strip().splitlines():
                f = [x.strip() for x in line.split(",")]
                def num(x):
                    try:
                        return float(x)
                    except ValueError:
                        return None
                cards.append({"name": f[0], "busy": num(f[1]), "vramUsed": (num(f[2]) or 0) * 1024 ** 2,
                              "vramTotal": (num(f[3]) or 0) * 1024 ** 2, "temp": num(f[4]), "watts": num(f[5]),
                              "pdev": ""})
        except (OSError, subprocess.TimeoutExpired, IndexError):
            pass
    for c in sorted(glob.glob("/sys/class/drm/card[0-9]*")):
        if "-" in os.path.basename(c):
            continue
        dev = c + "/device"
        busy = _read(dev + "/gpu_busy_percent").strip()
        if not busy.isdigit():
            continue
        pdev = os.path.basename(os.path.realpath(dev))
        name = _read(dev + "/product_name").strip()
        if not name:
            try:
                p = subprocess.run(["lspci", "-mm", "-s", pdev], capture_output=True, text=True, timeout=5)
                q = re.findall(r'"([^"]*)"', p.stdout)
                name = q[2] if len(q) > 2 else ""
                m = re.search(r"\[([^\]]+)\]", name)
                name = m.group(1) if m else name
            except (OSError, subprocess.TimeoutExpired):
                pass
        temp = watts = None
        hw = glob.glob(dev + "/hwmon/hwmon*")
        if hw:
            t = _read(hw[0] + "/temp1_input").strip()
            temp = round(int(t) / 1000) if t.isdigit() else None
            w = (_read(hw[0] + "/power1_average").strip() or _read(hw[0] + "/power1_input").strip())
            watts = round(int(w) / 1e6) if w.isdigit() else None
        vu, vt = _read(dev + "/mem_info_vram_used").strip(), _read(dev + "/mem_info_vram_total").strip()
        cards.append({"name": name or "GPU " + os.path.basename(c)[4:], "busy": int(busy),
                      "vramUsed": int(vu) if vu.isdigit() else 0, "vramTotal": int(vt) if vt.isdigit() else 0,
                      "temp": temp, "watts": watts, "pdev": pdev})
    a, t0 = _drm_clients(), time.monotonic()
    time.sleep(0.5)
    b, t1 = _drm_clients(), time.monotonic()
    dt_ = max(0.05, t1 - t0)
    for card in cards:
        busy_rows, vram_rows = [], []
        for key, (pid, name, ns, vram) in b.items():
            if card["pdev"] and key[0] != card["pdev"]:
                continue
            if vram >= 1 << 20:
                vram_rows.append((name, vram))
            if key in a:
                pct = 100 * (ns - a[key][2]) / 1e9 / dt_
                if pct > 0.05:
                    busy_rows.append((name, min(100.0, pct)))
        card["top"] = [dict(e, value=round(e["value"], 1)) for e in _group(busy_rows, "value", 6)]
        card["vramTop"] = _group(vram_rows, "value", 6)
    # The busiest card first (the one games run on).
    cards.sort(key=lambda c: -(c["vramUsed"] or 0))
    out({"cards": cards})


def sys_net():
    import time
    import subprocess

    def counters():
        res = {}
        for n in os.listdir("/sys/class/net"):
            if n == "lo":
                continue
            rx = _read(f"/sys/class/net/{n}/statistics/rx_bytes").strip()
            tx = _read(f"/sys/class/net/{n}/statistics/tx_bytes").strip()
            if rx.isdigit() and tx.isdigit():
                res[n] = (int(rx), int(tx))
        return res
    a, t0 = counters(), time.monotonic()
    time.sleep(0.5)
    b, t1 = counters(), time.monotonic()
    dt_ = max(0.05, t1 - t0)
    addrs = {}
    try:
        p = subprocess.run(["ip", "-j", "addr"], capture_output=True, text=True, timeout=5)
        for i in json.loads(p.stdout or "[]"):
            addrs[i.get("ifname")] = [x.get("local") for x in i.get("addr_info", [])
                                      if x.get("scope") == "global" and x.get("local")]
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    ifaces = []
    for n, (rx, tx) in b.items():
        state = _read(f"/sys/class/net/{n}/operstate").strip()
        if state != "up" and not addrs.get(n):
            continue
        ra, ta_ = a.get(n, (rx, tx))
        kind = "wifi" if os.path.isdir(f"/sys/class/net/{n}/wireless") else \
               "virtual" if not os.path.exists(f"/sys/class/net/{n}/device") else "wired"
        ifaces.append({"name": n, "kind": kind, "down": (rx - ra) / dt_, "up": (tx - ta_) / dt_,
                       "rxTotal": rx, "txTotal": tx, "addrs": addrs.get(n, [])})
    ifaces.sort(key=lambda i: (i["kind"] == "virtual", -(i["rxTotal"] + i["txTotal"])))
    # Apps with open internet connections (sockets we can see; established TCP and connected UDP).
    inodes = set()
    for f in ("tcp", "tcp6", "udp", "udp6"):
        for line in _read(f"/proc/net/{f}").splitlines()[1:]:
            p = line.split()
            if len(p) > 9 and p[3] == "01" and not p[2].startswith(("0100007F", "00000000000000000000000001000000")):
                inodes.add(p[9])
    rows = []
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            fds = os.listdir(f"/proc/{d}/fd")
        except OSError:
            continue
        n = 0
        for fd in fds:
            try:
                l = os.readlink(f"/proc/{d}/fd/{fd}")
            except OSError:
                continue
            if l.startswith("socket:[") and l[8:-1] in inodes:
                n += 1
        if n:
            rows.append((_app_name(int(d), _read(f"/proc/{d}/comm").strip()), n))
    out({"ifaces": ifaces, "apps": _group(rows, "value", 8)})


def sysinfo(argv):
    kind = argv[0] if argv else ""
    fn = {"cpu": sys_cpu, "ram": sys_ram, "gpu": sys_gpu, "net": sys_net}.get(kind)
    if not fn:
        return out({"error": "usage: sysinfo cpu|ram|gpu|net"})
    fn()


# ---------------------------------------------------------------- first run
# Installed from a .plasmoid file (Add Widgets → Install from file, or the KDE Store), the island lands
# wherever it was dropped. `setup APPLET_ID` installs the bundled panel layout, puts the island in its own
# panel at the top (panel.sh on), and removes the copy that was dropped.
def setup(argv):
    import subprocess
    if not argv or not argv[0].isdigit():
        return out({"error": "usage: setup APPLET_ID"})
    me = argv[0]
    # Where is this copy really? Already in a panel at the top: nothing to do (never move or remove it).
    where = plasma_script(f"var c=desktops().concat(panels()),r='none';for(var i=0;i<c.length;i++)"
                          f"if(c[i].widgetById({me}))r=(c[i].location||'')+'|'+c[i].type;print(r)")
    if where is None:
        return out({"error": "Plasma didn't answer"})
    if where.strip().startswith("top|"):
        return out({"ok": True, "already": True, "where": where.strip()})
    panel_sh = refresh_parts()
    if not panel_sh:
        return out({"error": "panel.sh is missing from this package"})

    env = dict(os.environ, CB_ISLAND_IGNORE=me)
    p = subprocess.run(["bash", panel_sh, "on"], capture_output=True, text=True, timeout=60, env=env)
    said = (p.stdout + p.stderr).strip()
    if p.returncode != 0:
        return out({"error": said[-300:] or "panel.sh failed"})
    already = "already" in said
    # Only take the dropped copy away once another island really sits in a top panel; mark that one as set up
    # so it never runs this again.
    found = plasma_script(f"var p=panels(),n=0;for(var i=0;i<p.length;i++){{if(p[i].location!='top')continue;"
                          f"var ws=p[i].widgets('org.cbmonitor.island');for(var j=0;j<ws.length;j++)if(ws[j].id!={me})"
                          f"{{ws[j].currentConfigGroup=['General'];ws[j].writeConfig('setupDone',true);n++}}}}print(n)")
    def note(title, body):
        subprocess.run(["notify-send", "-a", "CB Island", "-i", "user-desktop", title, body], capture_output=True, timeout=10)
    if not (found or "").strip().isdigit() or int(found.strip()) < 1:
        note("CB Island couldn't add its top panel",
             "It stays where you put it. Try 'cb-island-panel on' in a terminal, or log out and back in and add it again.")
        return out({"error": "no island in a top panel after panel.sh: " + said[-200:]})
    plasma_script(f"var c=desktops().concat(panels());for(var i=0;i<c.length;i++){{var w=c[i].widgetById({me});if(w)w.remove();}}")
    note("CB Island is already at the top of your screen" if already else "CB Island is at the top of your screen",
         "Right-click it → Configure CB Island… for themes, the notch and more.")
    out({"ok": True, "already": already})


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        if cmd == "wallpaper":
            wallpaper()
        elif cmd == "usage":
            usage(sys.argv[2:])
        elif cmd == "ask":
            ask(sys.argv[2:])
        elif cmd == "calendar":
            calendar(sys.argv[2:])
        elif cmd == "bridge-status":
            bridge_status()
        elif cmd == "bridge-login":
            bridge_login()
        elif cmd == "bridge-logout":
            bridge_logout()
        elif cmd == "bridge-start":
            bridge_start()
        elif cmd == "bridge-add":
            bridge_add(sys.argv[2:])
        elif cmd == "term":
            terminal(sys.argv[2:])
        elif cmd == "open":
            open_session(sys.argv[2:])
        elif cmd == "screens":
            screens()
        elif cmd == "panel-height":
            panel_height(sys.argv[2:])
        elif cmd == "eq":
            eq(sys.argv[2:])
        elif cmd == "panel-hiding":
            panel_hiding(sys.argv[2:])
        elif cmd == "panel-align":
            panel_align(sys.argv[2:])
        elif cmd == "move-screen":
            move_screen(sys.argv[2:])
        elif cmd == "claude-hook":
            claude_hook(sys.argv[2:])
        elif cmd == "weather":
            weather(sys.argv[2:])
        elif cmd == "spectrum":
            spectrum()
        elif cmd == "desktop-icons":
            desktop_icons(sys.argv[2:])
        elif cmd == "setup":
            setup(sys.argv[2:])
        elif cmd == "refresh":
            refresh()
        elif cmd == "extras-status":
            extras_status()
        elif cmd == "bridge-install":
            bridge_install()
        elif cmd == "diagnose":
            diagnose()
        elif cmd == "sysinfo":
            sysinfo(sys.argv[2:])
        elif cmd == "frame":
            frame_cmd(sys.argv[2:])
        else:
            out({"error": "usage: island-helper.py wallpaper|usage|ask|calendar URL...|frame R T R B L"})
    except Exception as e:
        out({"error": f"{e.__class__.__name__}: {e}"})
