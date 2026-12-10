# CB Island

A "dynamic island" for KDE Plasma 6: a small glass pill at the top centre of the screen that shows the
time and what's playing, pops up short alerts, and opens into a panel with tabs for music, notifications,
a focus timer, reminders, your calendar, system stats, AI usage and an Ask box for Claude or another AI.

The look follows [Isle](https://github.com/zickrian/isle) (a GNOME island), in light mode with a
frosted-glass option.

![Calendar tab](../docs/island-calendar.png)

## Install

Needs KDE Plasma 6 and `python3` (standard on Plasma distros; used for the calendar, AI usage, the Ask
tab and the glass look).

```bash
cd island
./install.sh              # install or update the widget and its panel layout
./install.sh --remove     # remove both (run `cb-theme island off` first if you use the theme)
```

Then add it to the top of the screen, either way:

- **With the CB Monitor theme:** `cb-theme island on`
- **On its own:** create a new panel at the top, set it to *not floating* and *fit content*, and add the
  **CB Island** widget to it. For the clean look (no panel background behind the pill), use the
  **CB Island Panel** layout this installs: see *The panel* below.

Try it in a window without touching your desktop: `plasmawindowed org.cbmonitor.island`.
After updating, reload Plasma once: `systemctl --user restart plasma-plasmashell`.

## Using it

- **Click** the pill to open the island; click it again, press **Esc**, or click elsewhere to close.
- **Scroll** anywhere on the island to move between tabs (one tab per notch). **←/→**,
  **Ctrl+Tab** and **Ctrl+1…9** work too.
- **Middle-click** the pill to play or pause.
- **Alerts ("peeks")** slide out under the pill for a few seconds. Click one to open its tab;
  right-click to dismiss it. Alerts never take keyboard focus.

### The pill

Clock in the middle, with one live sign on each side: album art (or a timer ring, or a dot for unseen
notifications) on the left; animated music bars (or a moon for Do Not Disturb) on the right.

### Tabs

| Tab | What it does |
|---|---|
| **Music** | Cover art, title and artist, a scrubber you can drag, previous / play-pause / next, and a volume slider. Works with any MPRIS player (Spotify, browsers, mpv, …). |
| **Lyrics** | Synced lyrics that follow the song (optional; off by default, see Privacy). Click a line to jump there. |
| **Notifications** | Your recent notifications as cards, with Clear All and a Do Not Disturb switch. |
| **Focus** | A Pomodoro-style timer: work and break lengths, quick 1/5/10/15-minute timers. Alerts when a phase ends. |
| **Reminders** | A checklist. Type `14:30 Call the bank` to get an alert at that time; anything else becomes a to-do. |
| **Calendar** | A compact month on the left (dots on days with events); the selected day's events on the right with a **Join** button for video meetings. Alerts a few minutes before events. |
| **System** | CPU (with a mini graph), memory, GPU and network. |
| **Ask** | Prompt Claude Code, another command-line AI, or a local model, and read the answer in the island. Enter sends, Shift+Enter adds a line. |
| **AI Usage** | Claude Code tokens in the current 5-hour window and the last 7 days, OpenCode replies, and which model your local LM Studio / Ollama server has loaded. |

### Alerts

New notifications · track changes · focus/break finished · timed reminders · upcoming calendar events
(click to join) · volume changes · Caps Lock · AI usage passing 80 % / 95 % of your budget.
Alerts are held back while a full-screen app is in front.

## Settings

Right-click the pill → *Configure CB Island…*

**General:** which alerts to show and for how long, apps to ignore, the first tab, synced lyrics,
**Show notifications only on the island** (on by default: turns off Plasma's own popups; see below),
moving Plasma's popups to the top centre.

**Appearance:**

| Setting | Default | |
|---|---|---|
| Island look | Frosted glass | Solid white, frosted glass or clear glass |
| Album tint | on | Tints the island with the album art's colour while music plays |
| Colourful tabs | on | Each tab gets its own accent colour |

**Connections:**

| Setting | |
|---|---|
| Calendar links | ICS links, one per line. **Proton Calendar:** calendar.proton.me → Settings → Calendars → pick a calendar → Share → "Share with anyone" → copy the link. Google, iCloud, Outlook and Nextcloud ICS links work too. |
| Alert before events | Minutes before a timed event to alert (0 = off) |
| Ask tab: AI client | **Command-line client** (default `claude -p`; also `opencode run`, `gemini -p`, `ollama run <model>` …) or an **OpenAI-compatible server** (URL, model, API token), e.g. LM Studio on `http://localhost:1234/v1` |
| AI usage | Show Claude Code / OpenCode / local servers; folders (blank = find automatically); local server addresses and API token; your own 5-hour and weekly token budgets for bars and alerts |

Each section has a **Test** button.

### Notifications only on the island

When on, the island keeps Plasma in Do Not Disturb, which hides Plasma's popups and their sounds.
Notifications still arrive in Plasma's history and on the island. The bell on the island's Notifications
tab then switches the *island's* own Do Not Disturb. Untick the setting to get Plasma's popups back.

## The glass look

There are two kinds of glass:

- **Live blur (recommended):** KWin blurs whatever is really behind the island and the pill (windows,
  video, the desktop), the same way Plasma's own panels do. Widgets can't ask for this from QML, so it
  comes from a tiny plugin in `blur/` that you build once:

  ```bash
  cd island/blur
  # On Bazzite / Kinoite / other image-based Fedora: build in a matching distrobox
  distrobox create --name cb-build --image registry.fedoraproject.org/fedora-toolbox:$(rpm -E %fedora)
  distrobox enter cb-build -- sudo dnf install -y cmake gcc-c++ ninja-build \
      qt6-qtbase-devel qt6-qtdeclarative-devel kf6-kwindowsystem-devel extra-cmake-modules
  distrobox enter cb-build -- ./build.sh build
  ./build.sh install      # copies it to ~/.local/lib64/qt6/qml and restarts Plasma
  ```

  On a regular distro, install the same development packages and run `./build.sh build && ./build.sh install`.
  KWin's *Blur* desktop effect must be on (it is by default). `./build.sh remove` undoes it.

- **Wallpaper glass (fallback):** without the plugin, the island shows your wallpaper, blurred and lined up
  with where the island sits. It looks similar on an empty desktop but doesn't show windows behind it.

The island picks live blur automatically when the plugin is installed.

## The panel

`install.sh` also installs **CB Island Panel** (`org.cbmonitor.islandpanel`), a panel layout that draws no
background, so the pill floats on the wallpaper. `cb-theme island on` uses it automatically. The island
panel must be **non-floating**: a floating panel only takes clicks where its background is drawn.

## Privacy

- **Calendar** links are secret (anyone with one can read that calendar). They're stored in Plasma's widget
  settings in your home folder and only sent to the calendar's own host. The last copy is cached in
  `~/.cache/cb-island/`.
- **AI usage** is read from the tools' own log files on your computer (`~/.claude/projects`,
  OpenCode's database, read-only). Local servers are only asked which model is loaded, and only at local
  addresses. Nothing is sent anywhere.
- **Ask** sends your prompt to the client you picked. `claude -p` runs Claude Code in your home folder with
  its normal permissions and uses your Claude plan. Prompts are passed as one argument, never through a shell.
- **Lyrics** are off by default. When on, the song title, artist, album and length are sent to lrclib.net.
- API tokens you enter are stored in Plasma's widget settings.

## Files

```
widgets/island/
├── metadata.json
└── contents/
    ├── code/island-helper.py      # wallpaper path, AI usage, ICS calendars, Ask (stdlib Python, JSON out)
    ├── config/main.xml, config.qml
    └── ui/
        ├── main.qml               # adapters, alert queue, island state
        ├── CompactIsland.qml      # the pill
        ├── IslandWindow.qml       # the island window (one for alerts, one for the open island)
        ├── IslandShape.qml        # spring-animated body, glass, shadow
        ├── PeekQueue.qml          # alert priority queue
        ├── configGeneral/Appearance/Connections.qml
        ├── adapters/              # Media, Notify, Volume, KeyState, SystemStats, TimerState, TodoList,
        │                          # Lyrics, CalendarFeed, UsageFeed, Assistant, Helper, FullscreenWatcher,
        │                          # PopupPosition
        ├── pages/                 # Media, Lyrics, Notifications, Timer, Todo, Calendar, System, Ask, Usage
        ├── parts/                 # TabBar, IconButton, PillButton, LevelBar, Ring, MusicBars, GlassFill
        ├── theme/Look.qml         # colours, radii, timings
        └── js/                    # time formatting, LRC parser
widgets/island-panel/              # background-free panel layout
```

## Troubleshooting

- **Nothing happens when I click the middle of the pill:** the island's panel is floating. Right-click
  the panel → *Enter Edit Mode* → turn *Floating* off (or `cb-theme island off && cb-theme island on`).
- **Calendar shows "Couldn't load":** use *Test links* in Connections; the link must start with
  `https://` or `webcal://`.
- **Ask says the command wasn't found:** put the full path in the Command field
  (e.g. `/home/you/.local/bin/claude -p`).
- **LM Studio "needs API token":** create one in LM Studio → Developer → API tokens and paste it in
  Connections.
- **Errors:** `journalctl --user -f | grep -i island` while reproducing.
