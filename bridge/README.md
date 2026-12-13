# CB Island bridge

The part of CB Island that talks to **Proton Calendar**. Proton has no public calendar API and its share links leave events out, so this program signs in to your Proton account, decrypts your calendars **on your own machine**, and serves them on `127.0.0.1` over CalDAV. The island reads every event from it and can add, edit and delete events, which go back to Proton and show up on your other devices.

> Not affiliated with or endorsed by Proton AG. It uses Proton's private API, so a change on Proton's side can stop it until it's updated; the island then falls back to share links.

## What it keeps, and where

- **Your session**, not your password: after you sign in once, it keeps Proton's session tokens and your key passphrase, encrypted (AES-GCM) with a key held in your desktop keyring, in files only you can read (`~/.local/state/pcb`).
- **A cache of your calendars**, encrypted the same way.
- **Nothing is sent anywhere but Proton.** No crash reports, no update checks, no analytics.
- It listens on `127.0.0.1:1080` only, and every request needs an app password it generates.

### Optional: sign back in on its own

Sessions last months, but end when you change your password or sign out everywhere. Normally the island then asks you to sign in again. If you'd rather it did that itself, `pcb login --unattended-relogin` keeps your **Proton password and 2FA secret** (encrypted the same way) so it can. Anything running as your user can unlock the keyring, so with this on, malware on this machine could take over your whole Proton account, mail included. It's off unless you turn it on.

## Build

Needs Go (the version in `go.mod`; Go downloads it itself).

```sh
make build        # bin/pcb
make install      # ~/.local/bin/pcb
make test
```

## Use

```sh
pcb install       # a systemd user service running `pcb serve`
pcb login         # username, password, 2FA code (and mailbox password) at a prompt
pcb client show   # the CalDAV URL, username and password for a calendar app
pcb status
```

CB Island does these steps for you from its settings.

## Licence

MIT; see [LICENSE](LICENSE).
