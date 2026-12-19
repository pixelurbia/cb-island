# CB Island

A "dynamic island" for KDE Plasma 6: a small glass pill at the top centre of the screen that shows the
time and what's playing, pops up short alerts, and opens into a panel with tabs for search, music,
notifications, a focus timer, reminders, your calendar, system stats, quick controls, clipboard history, a
file shelf, AI usage and an Ask box for Claude or another AI.

The layout follows [Isle](https://github.com/zickrian/isle) (a GNOME island). By default it's a notch joined to
the top edge with the dark **Prism Glass** theme; **Halo Glass**, light **Pearl Frost**, dark **Dusk Prism**, a
floating pill and your own colours are a setting away, and sizes, corners, padding and text size are all adjustable.

It started as part of the [CB Monitor](https://github.com/pixelurbia/cb-monitor) Plasma theme and works
best alongside it, but it's a standalone widget: any Plasma 6 desktop will do.

<p align="center"><img src="docs/notch-pill.png" alt="The notch at the top of the screen" width="230"></p>

**Prism Glass** (each tab has its own accent colour):

| | |
|---|---|
| ![Music](docs/prism-music.png) | ![Weather](docs/prism-weather.png) |
| ![Calendar](docs/prism-calendar.png) | ![Notifications](docs/prism-notifications.png) |
| ![Focus timer](docs/prism-focus.png) | ![System](docs/prism-system.png) |

**Halo Glass** (recessed well, lit lower edge):

| | |
|---|---|
| ![Music in Halo Glass](docs/halo-music.png) | ![Weather in Halo Glass](docs/halo-weather.png) |

## Install

Needs KDE Plasma 6 (Wayland or X11) and `python3` (standard on Plasma distros; used for the calendar, AI
usage, the Ask tab, the weather and the glass look). The live spectrum uses `parec` and alert buttons use
`notify-send`; both come with most Plasma desktops.

### From a file (easiest)

1. Download `cb-island-VERSION.plasmoid` from the [latest release](https://github.com/pixelurbia/cb-island/releases/latest).
2. Right-click the desktop → **Add or Manage Widgets…** → **Get New Widgets…** → **Install Widget From Local
   File…**, and pick the file (or run `kpackagetool6 -t Plasma/Applet -i cb-island-VERSION.plasmoid`).
3. Search the widget list for **CB Island** and drag it onto the desktop.

On that first run the island moves itself into its own panel at the top of your primary monitor and tells you
when it's there. It also adds the `cb-island-panel` command (`on`, `off`, `screen`; see below).

To update, install the newer file the same way, then log out and back in (or run
`systemctl --user restart plasma-plasmashell`) so Plasma loads it. On its next start the island also updates
its panel layout and the `cb-island-panel` command.

The file leaves out the optional extras; **Settings → General → Extras** installs them with one click: the
Proton calendar bridge (downloaded from the matching GitHub release and checked against its checksums) and a
**Run a system check** button. See [Installed from a file](#installed-from-a-file-whats-different) for the
other differences from installing from the source.

### From the source

```bash
git clone https://github.com/pixelurbia/cb-island.git
cd cb-island
./install.sh              # install or update (reloads Plasma so the new version and settings take effect)
./panel.sh on             # put the island at the top centre of your primary monitor
```

- `./panel.sh off` removes it (its settings are kept for the next `on`), `./panel.sh screen` lists
  monitors and `./panel.sh screen N` / `screen auto` moves it. The installer also adds this as the
  `cb-island-panel` command.
- **With the CB Monitor theme:** `cb-theme island on|off|screen` does the same and fits it around the CB dock.
- `./install.sh --remove` uninstalls (run `./panel.sh off` first). `./install.sh --no-restart` installs
  without reloading Plasma.
- Try it in a window without touching your desktop: `plasmawindowed org.cbmonitor.island`.
- `./build-plasmoid.sh` builds the release file into `dist/` (the island with its panel layout and
  `panel.sh` inside, for the first-run setup).

**Updating:** `git pull && ./install.sh`.

## Using it

- **Hover to open (optional):** Settings → General → *Pointing at the pill* can **open the island** or
  **show the tab dock** (the pill grows into a row of tabs; pick one to open it) when you rest the pointer on
  the pill. It closes again when the pointer leaves, unless you click inside. Opens the island by default; the
  open and close delays are adjustable (250 ms / 400 ms).
- **Click** the pill to open the island; click it again, press **Esc**, or click elsewhere to close.
- **Change tabs** with **←/→**, **Ctrl+Tab** or **Ctrl+1…9**. Scrolling the mouse wheel over the island can
  change tabs too (one tab per notch): turn on Settings → General → *Mouse wheel changes tabs* (off by default).
- **Middle-click** the pill to play or pause.
- **Alerts ("peeks")** slide out under the pill for a few seconds. Click one to open its tab;
  right-click to dismiss it. Alerts never take keyboard focus.

### The pill

Clock in the middle, with one live sign on each side: album art (or a timer ring, or a dot for unseen
notifications) on the left; animated music bars (or a moon for Do Not Disturb) on the right.

### Tabs

| Tab | What it does |
|---|---|
| **Music** | Cover art (with a soft glow from the art behind it), title and artist, a live spectrum of what's playing, a progress bar you can drag (line, wave, bars, dots or glowing capsule), previous / play-pause / next, and a volume slider. Works with any MPRIS player (Spotify, browsers, mpv, …). |
| **Lyrics** | Synced lyrics that follow the song (optional; off by default, see Privacy). Click a line to jump there. |
| **Notifications** | Your recent notifications as cards, with Clear All and a Do Not Disturb switch. |
| **Focus** | A Pomodoro-style timer: work and break lengths, quick 1/5/10/15-minute timers. Alerts when a phase ends. |
| **Reminders** | A checklist. Type `14:30 Call the bank` to get an alert at that time; anything else becomes a to-do. |
| **Calendar** | A compact month on the left (dots on days with events); the selected day's events on the right, in their calendar's colour, with a **Join** button for video meetings. The globe button opens the full calendar in your browser (Proton Calendar, or the site of your first calendar link; Settings → Connections → Open in browser to set your own). **+** adds an event to a Proton calendar (with the bridge); the slider icon next to it opens the full form: times (an end before the start runs past midnight) or all day over several days, repeat (daily, weekdays, weekly, every 2 weeks, monthly by date or weekday, yearly; for ever or a number of times, up to Proton's 49), a reminder, and notes. Alerts a few minutes before events. |
| **Weather** | Now (temperature, conditions, high/low, feels-like, humidity, wind), the next 8 hours and the next 6 days. From Open-Meteo (free, no account); set your town in Settings → Connections. |
| **System** | CPU (with a mini graph), memory, GPU and network. Click a card for its details and the apps using it most: every core, the processor's speed and temperature; memory, cache and swap; each graphics card's load, temperature, power and video memory by app; each connection's speed and address, and the apps with connections open. |
| **Ask** | Prompt Claude Code, another command-line AI, or a local model, and read the answer in the island. Enter sends, Shift+Enter adds a line. With Claude Code the chat is a real session: **Terminal** or **Claude app** continues it there (`claude --resume`). Drag the handle at the bottom to make the tab taller. The terminal button opens a shell (new Konsole tab) in the Ask working folder. |
| **AI Usage** | Claude Code tokens in the current 5-hour window and the last 7 days, OpenCode replies, and which model your local LM Studio / Ollama server has loaded. |

### Alerts

New notifications · track changes · focus/break finished · timed reminders · upcoming calendar events
(click to join) · volume changes · Caps Lock · AI usage passing 80 % / 95 % of your budget.
Alerts are held back while a full-screen app is in front.

Apps' notification buttons (Mark read, Reply…) are off by default: turn on Settings → General → **Show buttons
on notifications** to get them on the alert and in the Notifications tab; such an alert then stays until you
pick one. **Claude Code approvals** always show their buttons: turn on Settings → Connections → Claude Code approvals, and when
Claude is about to ask "may I use this tool?", the island pops up with **Allow**, **Deny** and **Ask in
terminal**. Allow is for that one request. No answer within the wait time (60 s by default), or no desktop
(ssh), and the terminal asks as usual. It's a `PermissionRequest` hook in `~/.claude/settings.json`; the
island adds it, and removes it when you turn the setting off (your settings are backed up once, to
`settings.json.before-cb-island`).

## Settings

Right-click the pill → *Configure CB Island…*

**General:** which alerts to show and for how long, apps to ignore, the first tab, synced lyrics,
**Show notifications only on the island** (off by default; when on it turns off Plasma's own popups; see below),
moving Plasma's popups to the top centre, and what pointing at the pill does (default: **opens the island**;
also click only, or a tab dock).

**Appearance:**

| Setting | Default | |
|---|---|---|
| Theme | Prism Glass | **Pearl Frost** (light), **Dusk Prism** (dark), Pearl Frost by day and Dusk Prism by night, **Prism Glass** or **Halo Glass** (dark liquid glass) |
| Island width | 760 px | How wide the opened island is. It still grows if the tabs and the clock need more room |
| Pill style | Notch | **Floating pill**, or **Notch**: joined to the top of the screen, square on top and round below (as tall as the pill height). The island and its alerts then hang straight from it, square on top, as if they grow out of the notch |
| Pill size | 200 × 35 px | Width and height of the pill (it widens for a playing track or a timer) |
| Maximised windows | Go under the island | **Go under the island**: maximised windows fill the whole screen and the notch floats over the middle of their title bar. **Stop below the island**: the top strip is kept for the island and maximised windows start under it |
| Pill text padding | 13 / 13 / 0 / 10 px, 8 px between | Left, right, top and bottom padding for the pill's clock and icons. The text sits in the middle of the room left inside the padding, so more left moves it right and more top moves it down; the pill widens if it must. **Space between items** sets the gap between the clock and its icons |
| Pill position | Top centre | Top left, centre or right, plus a distance from the edge. The island and its alerts open under the pill; with "Show Plasma notification popups at the top" on, Plasma's popups go to the same side |
| Island look | Solid white | Solid white, frosted glass or clear glass (the liquid-glass themes always use frosted glass) |
| Album tint | on | Tints the island with the album art's colour while music plays |
| Music progress | Wave | Line, wave (moves while playing), bars, dots or glowing capsule |
| Music tab | glow and spectrum on | A soft glow from the album art behind the cover; a live spectrum of what's playing |
| Colourful tabs | on | Each tab gets its own accent colour |

**Connections:**

| Setting | |
|---|---|
| Proton account | **Show my Proton calendars** reads every Proton calendar through the [bridge](bridge/README.md): **Install the bridge** downloads it (or `make install` in `bridge/`, then `pcb install`). **Sign in…** opens a terminal where you type your Proton password into the bridge; the island never sees it. If Proton ends the session, the island asks you to sign in again. |
| Calendar links | ICS links, one per line. Google, iCloud, Outlook and Nextcloud ICS links work. A Proton share link works without the bridge but leaves some events out (calendar.proton.me → Settings → Calendars → Share → "Share with anyone"). |
| Alert before events | Minutes before a timed event to alert (0 = off) |
| Weather | Your town (or `lat, lon`) and units (from your region, °C or °F) |
| Claude Code approvals | Answer Claude Code's permission prompts from the island, and how long to wait before the terminal asks (see Alerts) |
| Ask tab: AI client | **Command-line client** (default `claude -p`; also `opencode run`, `gemini -p`, `ollama run <model>` …) or an **OpenAI-compatible server** (URL, model, API token), e.g. LM Studio on `http://localhost:1234/v1` |
| Ask: Claude may | *Only answer* (default), *Edit files*, or *Act with Claude Code's safety checks* (`--permission-mode auto`). With *Only answer* nothing can change. (With Claude Code approvals on, a tool Claude asks for in the Ask tab pops up for your OK too.) |
| Ask: Claude model | Claude Code's default, Fable, Opus, Sonnet or Haiku (`--model`). |
| Ask: working folder | Where Claude runs (default: home). The Terminal and Claude app buttons resume the chat there. |
| AI usage | Show Claude Code / OpenCode / local servers; folders (blank = find automatically); local server addresses and API token; your own 5-hour and weekly token budgets for bars and alerts |

Each section has a **Test** button.

### Notifications only on the island

When on, the island keeps Plasma in Do Not Disturb, which hides Plasma's popups and their sounds.
Notifications still arrive in Plasma's history and on the island. The bell on the island's Notifications
tab then switches the *island's* own Do Not Disturb. Untick the setting to get Plasma's popups back.

It's off by default: out of the box the island leaves your notification settings as they are and simply
shows alerts alongside Plasma's.

**Stuck in Do Not Disturb?** See [Troubleshooting](#notifications-stopped-stuck-in-do-not-disturb).

## The glass look

- **The pill** uses Plasma's own live blur: whatever is behind it (windows, video, the desktop) is blurred
  by KWin, under a see-through veil. The island panel hands Plasma a shape matching the pill, so the blur
  sits exactly behind it. Needs KWin's *Blur* desktop effect (on by default) and a Plasma style with blur
  enabled (Breeze and CB Monitor both are).
- **The island** shows your wallpaper, blurred and lined up with where the island sits, under a
  see-through veil. Plasma only blurs popups as plain rectangles, which would leave frosted square corners
  around the island's rounded shape, so the island uses the wallpaper instead.

## The panel

`install.sh` also installs **CB Island Panel** (`org.cbmonitor.islandpanel`), a panel layout that draws no
background, so the pill floats on the wallpaper. `./panel.sh on` (and `cb-theme island on`) use it automatically. The island
panel must be **non-floating**: a floating panel only takes clicks where its background is drawn.

## Privacy

- **Calendar** links are secret (anyone with one can read that calendar). They're stored in Plasma's widget
  settings in your home folder and only sent to the calendar's own host. The last copy is cached in
  `~/.cache/cb-island/`.
- **Proton Calendar** goes through the bridge on `127.0.0.1`; see [its README](bridge/README.md) for what it
  keeps: your session and the event cache are encrypted with a key held in your desktop keyring. The island
  talks to it with its own app password (`pcb client show cb-island`), which it asks the bridge for each
  time and never stores, and it never writes Proton events to its own cache (only share-link events).
- **AI usage** is read from the tools' own log files on your computer (`~/.claude/projects`,
  OpenCode's database, read-only). Local servers are only asked which model is loaded, and only at local
  addresses. Nothing is sent anywhere.
- **Ask** sends your prompt to the client you picked. `claude -p` runs Claude Code in your home folder with
  its normal permissions and uses your Claude plan. Prompts are passed as one argument, never through a shell.
- **Weather** sends only the town you typed (or its coordinates) to Open-Meteo. The last forecast is cached
  for 15 minutes in `~/.cache/cb-island/`.
- **Music spectrum** listens to your speakers' output (never the microphone) through `parec`, only while the
  Music tab is open and playing. The levels stay on your computer (`127.0.0.1`); the little helper quits a few
  seconds after the tab closes. It may show up as a recording stream in your volume mixer while it runs.
- **Claude Code approvals** show the tool and its command or file in a desktop notification.
- **Lyrics** are off by default. When on, the song title, artist, album and length are sent to lrclib.net.
- API tokens you enter are stored in Plasma's widget settings.

## Files

```
install.sh                         # install / update / remove (reloads Plasma)
panel.sh                           # put the island on screen, move it, take it off
diagnose.sh                        # read-only report for troubleshooting
widgets/island/
├── metadata.json
└── contents/
    ├── code/island-helper.py      # wallpaper path, AI usage, ICS + Proton bridge calendars, Ask (stdlib Python, JSON out)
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

## Controls tab

Quick switches for **Wi-Fi**, **Bluetooth**, **Microphone** (lit = muted), **Minimize all** (minimizes every window on
this desktop; press again to bring the same ones back), **Desktop icons** (hide or show them; your ~/Desktop folder is
untouched, and while the CB Monitor theme is on it uses `cb-theme icons hide|show`) and **Dark mode** (swaps to your
other colour scheme), then a **brightness** slider per monitor
(laptop screens and monitors with DDC/CI), the **output device** and its volume, and a **volume slider per app**
(click an app's icon to mute it). Below that, a 10-band **equalizer** (31 Hz – 16 kHz, ±12 dB) with Flat / Bass / Vocal /
Treble / Loudness presets: drag a band, scroll on it, or double-click to reset it. **Turn on** adds a PipeWire
filter-chain "smart filter" (`~/.config/pipewire/filter-chain.conf.d/cb-island-eq.conf`, run by PipeWire's own
`filter-chain` service) that WirePlumber places in front of whatever output you use; **Off** makes it flat and keeps
your curve; the bin button removes it again. It uses Plasma's own network, Bluetooth, brightness and sound parts; anything your
PC doesn't have is left out.

## Search (Meta+Space)

Press **Meta+Space** anywhere to open the island on **Search**. It's Plasma's own search (KRunner): apps,
files, open windows, settings, Steam games, a calculator (type `12*7`), unit conversion and any KRunner
plugins you have. Type, then **Enter** for the highlighted result; **Up/Down** to pick another; **Esc** clears,
then closes. Press Meta+Space again to close it. Change the shortcut in the widget's settings →
**Keyboard Shortcuts**.

## Clipboard and Shelf tabs

**Clipboard** shows Plasma's clipboard history (text, images and files): search it, click an entry to copy it
again, star the ones you want to keep, drag one out into another app, or clear the history (click twice).

**Shelf** holds files for later: drop files on the pill (you get a short "Added to the Shelf" popup) or on the
open island, then drag them out (one at a time, or **Drag all**) into any app or folder, or click to open. The
shelf only remembers where the files are; nothing is copied, and removing an item leaves the file alone.

## Tabs, height and corners

Changes on the **Appearance** and **Tabs** settings pages show on the island as you make them; **Apply**/**OK**
keeps them and **Cancel** puts things back.

Settings → **Tabs**: untick a tab to hide it and use the arrows to reorder. Every tab has its own height: drag the
handle at the bottom of the open island, and it stays that height (double-click the handle, or use the reset button
in Settings → Tabs, to go back). Settings → Appearance → **Island corners** / **Pill corners** set the roundness;
the blur behind the pill follows. **Pill width** and **Pill height** set the pill's size (it still widens for a
playing track or timer; the top panel grows to fit a taller pill), and **Island text size** / **Pill text size**
scale the text (70–160%).

## Themes

Settings → Appearance → **Theme**:

- **Pearl Frost** (light): pearl-white island, ink text, a rose → ice-blue glow around the edge.
- **Dusk Prism** (dark): deep blue-grey island, a glacial-teal → iris-violet glow.
- **Pearl Frost by day, Dusk Prism by night**: follows your system colours, so it switches with CB Monitor's
  day/night theme.

- **Prism Glass** (dark, liquid glass): smoked glass over your blurred wallpaper with slow spectral ribbons
  folding through it. Each tab has its own accent (Music rose, Calendar lilac, Reminders amber, Controls
  glacier…): the open tab, buttons, bars and the glow around the edge all ease to it as you switch tabs.
- **Halo Glass** (dark, liquid glass): smoked navy glass; pages sit in a recessed well, the open tab is a white
  chip, and the lower edge catches a brighter ice → iris → champagne light that drifts slowly along it.

The two glass themes always use the frosted wallpaper behind the island (whatever "Island look" says).

Pearl Frost and Dusk Prism use single-colour tabs and accents, frosted cards and a hairline under the tabs. The colour lives at the
perimeter (on the island and on the pill): a thin rim and a soft glow whose two colours slowly drift across and back, and gently breathe. It stops
animating when the island is closed, and stays still if animations are turned off in System Settings. The colour
settings below are kept and used again when you go back to **Your own colours**.

## Colours

Settings → Appearance → **Colours**: pick a preset (Default light, Dark, CB Monitor day, CB Monitor night) or set
your own **Background**, **Text** and **Accent**. Cards, lines, hints and the glass veil are worked out from those
three, so any combination stays readable. Accent colours the play/start buttons and single-colour tabs.

## More than one monitor

Pick the monitor in the widget's settings → General → **Show on monitor** (only shown with two or more screens),
or with `./panel.sh screen N` (`./panel.sh screen` lists them and marks the primary; `cb-theme island screen`
does the same with the theme). By default the island goes on your **primary** monitor (System Settings →
Display); `./panel.sh screen auto` goes back to that. Plasma's screen numbers don't always start at the primary. Both remember the
choice, so switching themes puts the island back on the same monitor.

## Troubleshooting

### What it needs

Everything installs into your home folder, so it works the same on image-based systems (Bazzite, Kinoite,
Aurora, Silverblue with KDE): no `rpm-ostree` layering needed.

| Needed for | Program | Usually from (Fedora package) |
|---|---|---|
| Everything | KDE **Plasma 6** | — |
| The pill's setup, calendar, weather, Ask, usage, glass look | `python3` | `python3` (built in on Fedora-based systems) |
| Installing and first-run setup | `kpackagetool6`, `dbus-send` | `kf6-kpackage`, `dbus-tools` |
| Putting the island on your primary monitor | `kscreen-doctor` (optional: without it, Plasma's screen 0) | `kscreen` |
| Live music spectrum (optional) | `parec` | `pulseaudio-utils` |
| Buttons on alerts, Claude Code approvals (optional) | `notify-send` | `libnotify` |
| Blur behind the pill (optional) | KWin's *Blur* effect, a Plasma style with blur | on by default |

Check them all at once:
```bash
for c in plasmashell python3 kpackagetool6 dbus-send kscreen-doctor parec notify-send; do
  command -v $c >/dev/null && echo "ok      $c" || echo "MISSING $c"; done
```

### The pill doesn't show up

Work down the list; most stop at step 2 or 3.

1. **Is it installed?** `kpackagetool6 -t Plasma/Applet -s org.cbmonitor.island` should print its details.
   If not, install the `.plasmoid` again (see Install).
2. **Reload Plasma**, so it loads the newly installed widget and its settings:
   `systemctl --user restart plasma-plasmashell` (or log out and back in). Then drag **CB Island** onto the
   desktop again; after a few seconds it moves to the top of the screen and a notification says so.
3. **Add the top panel by hand:** run `cb-island-panel on` in a terminal (the first run installs this
   command; it's the same as `./panel.sh on` from the source). It prints what happened: *Island added*,
   *already on screen*, or why Plasma refused. If it says *already on screen* but you can't see it, run
   `cb-island-panel screen` to see which monitor it's on and `cb-island-panel screen N` to move it.
4. **No `cb-island-panel` command?** Use the source instead, which also installs the panel layout the island
   sits in:
   ```bash
   git clone https://github.com/pixelurbia/cb-island.git && cd cb-island
   ./install.sh        # installs both widgets and the cb-island-panel command, reloads Plasma
   ./panel.sh on       # adds the island at the top centre
   ```
5. **Still nothing?** Run `./diagnose.sh` from the source folder and share `cb-island-report.txt` (check it
   first: it lists your panels and recent Plasma log lines) with a screenshot.

The island's own panel has no background, so a pill only shows once the widget inside it has loaded. A
panel that appears with a normal Plasma background around the pill means Plasma used its standard panel
because it hadn't picked up the island's panel layout yet; log out and back in, then
`cb-island-panel off && cb-island-panel on`.

### Installed from a file: what's different

Installing the `.plasmoid` file (or from the KDE Store) gives the same island as `install.sh`, with a few
differences:

- **The first time, the pill may sit in a standard Plasma panel** (with a background). Plasma only learns about
  the island's own background-free panel after you log out and back in (`cb-island-panel on` says so). After
  logging back in, run `cb-island-panel off && cb-island-panel on`.
- **Updates need a Plasma reload.** Installing a newer file doesn't restart Plasma (install.sh does), so the old
  version keeps running until you log out and back in or run `systemctl --user restart plasma-plasmashell`.
- **Where you drop it matters.** Dropped on the desktop or in a bottom or side panel, it moves itself into its
  own panel at the top. Dropped into a panel that's already at the top, it stays there, inside that panel.
- **Optional extras are separate:** the Proton calendar bridge installs from **Settings → General → Extras**
  (or Connections → Proton Calendar → **Install the bridge**). ICS calendar links work without it.
- **Removing the widget leaves a few things behind.** Plasma's *Remove* takes away the widget only. Also run
  `cb-island-panel off` (removes the now-empty top panel), and if you like
  `kpackagetool6 -t Plasma/Applet -r org.cbmonitor.islandpanel`, `rm ~/.local/bin/cb-island-panel` and
  `rm -r ~/.config/cb-monitor`. If you'd turned on *Notifications only on the island*, turn it off before
  removing the widget, or see the next section.

### Notifications stopped (stuck in Do Not Disturb)

With **Show notifications only on the island** on (Settings → General; off by default since 0.3.1), the
island keeps Plasma in Do Not Disturb so only the island shows alerts. If the island is removed or never
appears while that's on, Plasma stays in Do Not Disturb. To get notifications back:

- click the bell in the system tray and turn **Do Not Disturb** off, or
- run:
  ```bash
  kwriteconfig6 --file plasmanotifyrc --group DoNotDisturb --key Until --delete
  kwriteconfig6 --file plasmanotifyrc --group Notifications --key CriticalInDndMode --delete
  systemctl --user restart plasma-plasmashell
  ```

Versions 0.3.0 and older had this setting on by default, so installing those turned Do Not Disturb on.

### The scripts

You only need these when installing from the source, or when something needs fixing. All of them only
touch your own account.

| Script | What it does | What it changes |
|---|---|---|
| `install.sh` | Installs or updates the island **and** its panel layout (`org.cbmonitor.islandpanel`, the background-free panel the pill floats in) with `kpackagetool6`, installs `panel.sh` as the `cb-island-panel` command, records the installed version, then reloads Plasma so the new version and its settings load. `--no-restart` skips the reload; `--remove` uninstalls both widgets and the command. | `~/.local/share/plasma/plasmoids/`, `~/.local/bin/cb-island-panel`, `~/.config/cb-monitor/` |
| `panel.sh` (`cb-island-panel`) | Puts the island on screen or takes it away, through Plasma's own scripting. `on` adds a top-centre panel (the island's layout, or Plasma's standard panel if that isn't available) with the island in it, on your primary monitor or the one you picked, and restores the settings saved by `off`. `off` saves the island's settings, then removes its panel. `screen` lists monitors; `screen N` / `screen auto` moves it. Needs `python3`, `dbus-send`, and `kscreen-doctor` to find the primary monitor. | Your Plasma panels; `~/.config/cb-monitor/` (saved settings, chosen screen) |
| `diagnose.sh` | Also inside the `.plasmoid` file: **Settings → General → Extras → Run a system check** runs it in a terminal. Read-only report: OS, Plasma and Qt versions, session type, screens, installed widget versions, whether Plasma is running an older copy (**STALE**), the island's look settings and recent island errors. | Nothing (writes `cb-island-report.txt` in the current folder) |
| `build-plasmoid.sh` | Builds the release file `dist/cb-island-VERSION.plasmoid`: the island with its panel layout, `panel.sh` and `diagnose.sh` inside, so it can set itself up on first run. Needs `zip`. Each GitHub release also gets the bridge (`pcb-linux-amd64`, `pcb-linux-arm64` and `SHA256SUMS`), built by `.github/workflows/bridge.yml`. | `dist/` |

**First-run setup** (installing from the `.plasmoid` file) does what `install.sh` + `panel.sh on` do: it
installs the bundled panel layout, adds the `cb-island-panel` command, runs `panel.sh on`, and removes the
copy you dropped, but only once the new island is really in its top panel. It runs once; an island already
in a panel at the top is never moved. If Plasma doesn't know the island's panel layout yet, it uses Plasma's
standard panel instead. Each time the island starts it also updates the panel layout and the
`cb-island-panel` command when the file it came in has newer ones.

### Starting over

```bash
cb-island-panel off                 # removes the island's panel (settings are kept for the next 'on')
./install.sh --remove               # from the source: removes both widgets and the command
rm -rf ~/.config/cb-monitor/island-*  # forget saved settings and the chosen screen
```
If notifications are still off afterwards, see *Notifications stopped* above.

### Other problems

- **Settings (colours, sizes, tabs) do nothing after an update:** Plasma is still running the old island,
  which also can't save the new settings. `./install.sh` now reloads Plasma itself; if you installed another
  way, run `systemctl --user restart plasma-plasmashell` (or log out and in). `diagnose.sh` flags this as
  **STALE**, and also lists how many island widgets you have (with two, settings changed on one don't show on
  the other).
- **Nothing happens when I click the middle of the pill:** the island's panel is floating. Right-click
  the panel → *Enter Edit Mode* → turn *Floating* off (or `./panel.sh off && ./panel.sh on`).
- **Calendar shows "Couldn't load":** use *Test calendars* in Connections; a link must start with
  `https://` or `webcal://`. For Proton, *Check* shows the bridge's state; `pcb status` says more.
- **Ask says the command wasn't found:** put the full path in the Command field
  (e.g. `/home/you/.local/bin/claude -p`).
- **LM Studio "needs API token":** create one in LM Studio → Developer → API tokens and paste it in
  Connections.
- **Errors:** `journalctl --user -f | grep -i island` while reproducing.

## Change log
Newest first. Times are local (Pacific).

**2026-12-19**
- Version 0.3.6. **Calendar:** a slider icon next to the add-event field opens more options: start and end
  times, all day over several days, repeat (daily, weekdays, weekly, every 2 weeks, monthly, yearly; for ever or
  a number of times), a reminder and notes. Repeating events are saved in your time zone, so they keep their
  time across daylight saving.

**2026-12-17**
- Version 0.3.5. General: **Mouse wheel changes tabs** is now a setting, off by default (scrolling over the
  island used to switch tabs).
- Version 0.3.4. **System tab:** click CPU, Memory, GPU or Network for details and the apps using it most.
  **Fresh installs from the file:** fixed the pill not appearing when Plasma hadn't loaded the island's panel
  layout yet (it now falls back to Plasma's standard panel and says so). Updating from a file now also updates
  the panel layout and `cb-island-panel`. New **Settings → General → Extras**: one-click install of the Proton
  bridge (each release now carries it) and a system check. README: *Installed from a file: what's different*.

**2026-12-16**
- 17:30 — Version 0.3.3. Appearance: **Maximised windows** go under the island by default (the island's panel no
  longer reserves the whole top strip); *Stop below the island* brings back the old behaviour.
- 11:05 — Version 0.3.2. General: **Show buttons on notifications** (off by default). Apps' buttons such as *Mark read* no longer
  keep alerts on screen unless you turn it on; Claude Code approvals keep theirs.
- 09:40 — README: a troubleshooting guide (what it needs, when the pill doesn't show, Do Not Disturb, what each
  script does, starting over).
- 09:20 — Version 0.3.1. Fresh installs no longer change the system: **Notifications only on the island** is now
  off by default (it used to put Plasma in Do Not Disturb straight away), and the text colour follows the
  theme. First-run setup waits for Plasma to place the widget, asks Plasma where it really is, and only removes
  the dropped copy once the new top-panel island exists (it could loop and leave no island).
- 08:50 — Version 0.3.0. Released as a `.plasmoid` file: install it from Plasma's widget installer and, on
  first run, the island puts itself in its own panel at the top. `build-plasmoid.sh` builds it.
- 08:45 — New README photos: Prism Glass and Halo Glass, and the notch.
- 08:35 — Notch with the liquid-glass themes: the island and alerts float below it, rounded all round, so the lit
  edge isn't cut off. Other themes still hang straight from the notch.
- 08:20 — New defaults: Prism Glass theme, notch pill 200 × 35 with 10 px bottom padding, solid island look,
  pointing at the pill opens the island.
- 08:05 — Appearance: **pill text padding** (left, right, top, bottom) and **space between items**, for the pill and the notch.

**2026-12-15**
- 19:24 — Appearance: **pill style**, a floating pill or a **notch** joined to the top edge (the island grows out of it).
- 19:10 — Two liquid-glass themes, **Prism Glass** (per-tab accents, spectral ribbons) and **Halo Glass**
  (recessed well, refracted lower edge).
- 19:10 — Appearance: **island width** (wider by default, 760 px); the island also grows to fit its tabs, so the
  tabs no longer run into the clock.
- 19:10 — Music: progress bar styles (line, wave, bars, dots, capsule), album-art glow, live spectrum.
- 19:10 — New **Weather** tab (Open-Meteo).
- 19:10 — Notification buttons on alerts and in the Notifications tab; **Claude Code approvals** from the island.
- 18:30 — Themes: "by day / by night" no longer mentions `cb-theme auto` (removed from CB Monitor).

**2026-12-14**
- 09:56 — Themes: the drifting colour edge now also goes around the pill.
- 09:41 — Calendar: globe button opens the full calendar in the browser (Proton Calendar, or the site of your first
  calendar link; set your own in Settings → Connections → Open in browser).
- 09:31 — Controls: 10-band **equalizer** (31 Hz – 16 kHz, ±12 dB) with presets, on/off and remove; a PipeWire
  filter-chain smart filter in front of whatever output you use.
- 09:28 — Appearance: **pill position** (top left / centre / right, plus a distance from the edge). The island and its
  alerts follow the pill; Plasma's notification popups move to the same side.
- 09:28 — Calendar: a little more space above and below each day; the Calendar tab opens slightly taller by default.
- 09:15 — Themes: faster edge animation (about 9 s each way), smooth anti-aliased corners.
- 09:05 — Two new themes, **Pearl Frost** (light) and **Dusk Prism** (dark), plus "Pearl Frost by day, Dusk Prism by
  night": single-colour tabs, frosted cards, a hairline under the tabs, and an animated colour glow around the edge.

**2026-12-13**
- 21:19 — Controls: **Minimize all** (press again to bring the same windows back) and **Desktop icons** (hide/show;
  uses `cb-theme icons` while the CB Monitor theme is on) replace Airplane mode and Night Light.
- 17:31 — Proton bridge: the event cache is kept encrypted at rest with the key in your keyring.
- 16:26 — Calendar: Proton Calendar through the bridge, Add event form and quick-add pill ("14:30 Dentist"),
  sign-in prompt; settings cog in the island's header.
- 15:19 — Added the Proton calendar bridge (`pcb`, in `bridge/`).
- 13:22 — Hover to open (optional): open the island or a tab dock by pointing at the pill.
- 12:45 — CB Island became its own project: standalone README, `panel.sh` / `cb-island-panel`, screenshots, licence.
- 12:14 — `install.sh` reloads Plasma and records the installed version; `diagnose.sh` reports more.
- 12:04 — Live preview on the Appearance and Tabs settings pages.
- 11:41 — Search tab (KRunner results, calculator, keyboard navigation), opened with Meta+Space.
- 11:36 — Clipboard and Shelf tabs; pill width/height; island and pill text size.
- 11:31 — Controls tab: toggles, brightness per monitor, output device, per-app volume.
- 11:26 — Reorder/hide tabs, per-tab height with a drag handle, corner radius settings.
- 11:12 — Your own colours (background, text, accent) with presets.
- 11:07 — Choose the monitor; fixed a Plasma crash when the island was created while music played.
- 11:01 — `diagnose.sh` for troubleshooting.

**2026-12-10**
- 16:01 — Ask: choose the Claude model; follow-up fix.
- 12:44 — Ask: shell button opens a Konsole tab in its working folder.
- 12:40 — Ask can edit files or act (opt-in) in a chosen folder.
- 07:33 — Ask tab: real Claude Code sessions, continue in a terminal or the Claude app.

**2026-12-09**
- 17:22 — More see-through glass veil on the island and pill.
- 17:16 — The pill uses Plasma's own blur, shaped to the pill.
- 17:02 — System tab: RAM and swap on separate rows.
- 16:55 — Live blur behind the island via a small KWin plugin.
- 16:52 — Play/pause button on the pill.
- 16:47 — First version of CB Island.
