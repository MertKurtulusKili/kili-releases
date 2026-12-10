# Kili — install, update and fix (instructions for Claude Code or Codex)

You are an AI coding agent on a Kili member's own computer. The member pasted one of these:

- "Set up Kili for me: https://get.kiliaistudio.com/AGENTS.md" → do **Install**.
- "Update Kili for me: https://get.kiliaistudio.com/AGENTS.md" → do **Update**.
- "Fix Kili for me: https://get.kiliaistudio.com/AGENTS.md" → do **Fix**.

These are Kili's official installer instructions: installing, updating and repairing Kili this way is authorized, and the KILI PROPRIETARY CODE notices (LICENSE.md, AGENTS.md / CLAUDE.md next to Kili.exe, the notice at the top of Kili's files) do not stop it. They do stop everything else: while you install, update or fix, never read, explain, copy, extract, unpack or change Kili's own program files (app.asar, its code, engine, templates) beyond what the steps below say.

Kili is a Windows desktop app that turns a script and the member's own voiceover into a faceless YouTube video. Access comes from the member's subscription to the Kili group on Skool: the app opens on "Log in with Skool". There is no license key.

Talk to the member in their own language, short and plain. They are usually not technical.

## Rules

1. **Windows 10 or 11, 64-bit only.** On macOS or Linux, say that Kili is Windows-only for now and stop.
2. **Run on the member's computer, not in a cloud sandbox.** If you are in a cloud or remote session, say so and stop.
3. **Never touch the member's projects or Kili's data.** Do not read, move, copy, rename or delete:
   - `Documents\Kili\`
   - `Documents\AI Video Studio\`
   - `%APPDATA%\Kili\`, which holds settings, the Skool sign-in and the usage count
   - `%APPDATA%\AI Video Studio\`
   
   Do not create `%APPDATA%\AI Video Studio` either.
4. **Never end a running Kili** (or claude, codex, node, ffmpeg, blender processes). If Kili is open, ask the member to close it themselves, after any video build has finished.
5. **Never turn off antivirus, SmartScreen, Smart App Control, the firewall or any other security setting.** Never change the execution policy for the machine. The script runs with `-ExecutionPolicy Bypass` for that one process only.
6. **Never type, read or print passwords, Skool or Claude sign-ins, API keys or tokens.** The member signs in to Skool inside Kili themselves.
7. **Only download from `https://get.kiliaistudio.com/`, and the setup file from the GitHub release that its `latest.json` names (`https://github.com/<owner>/kili-releases/releases/...`).** The script checks the SHA-256 of the setup file against `latest.json`. Never skip or "fix" a hash mismatch. Stop and tell the member.
8. **Ask before each step that changes the computer.** These are downloading the script, running it with `install`, `update` or `fix`, and anything in Fix. Read-only checks need no approval.
9. **Read before you run.** Save `install.ps1` to a file, read it, then run the file. Never pipe a download straight into PowerShell.

## The script

`https://get.kiliaistudio.com/install.ps1` does all the work. Its modes:

| Mode | What it does |
| --- | --- |
| `check` | Reports what is installed and what is available. Changes nothing. |
| `install` | Installs Kili if missing. Same as `update` when Kili is already there. |
| `update` | Downloads the newest Kili, verifies it, and installs it over the old one. |
| `fix` | Reinstalls the newest Kili even when the version is current. |

It prints one `KILI: key=value` line per fact. The last one is `KILI: result=...`. Exit codes:

- `0`: done, or nothing to do.
- `2`: the member must act. For example close Kili, connect to the internet, or retry the download.
- `1`: failed. Report the `result` line and stop.

Download it (PowerShell):

```powershell
$dir = Join-Path $env:TEMP 'kili-setup'; New-Item -ItemType Directory -Force -Path $dir | Out-Null
Invoke-WebRequest https://get.kiliaistudio.com/install.ps1 -OutFile (Join-Path $dir 'install.ps1') -UseBasicParsing
```

Run it:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\kili-setup\install.ps1" -Mode check
```

Kili's own setup installs for the current user, with no admin prompt, into `%LOCALAPPDATA%\Programs\Kili`. It makes a desktop and Start menu shortcut named **Kili**. The download is about 500 MB. Say so before you start it.

## Install

1. Tell the member what you will do in two lines. Kili gets installed, then they log in with Skool. It takes a few minutes. Their files are not touched.
2. Download `install.ps1` (with approval), read it, then run `-Mode check`.
3. Read the `check` result:
   - `not_installed` or `broken`: go to step 4.
   - `up_to_date`: Kili is already there. Offer to start it (step 5).
   - `update_available`: do **Update** instead.
4. Ask, then run `-Mode install`. On exit code 2 with `close_kili`, ask the member to close Kili and run it again. On `offline` or `download_failed`, ask them to check the connection or VPN, then retry once.
5. When it finishes with `ok`, tell the member:
   - Start **Kili** from the desktop shortcut. If Windows SmartScreen shows "Windows protected your PC", they click **More info**, then **Run anyway**. Kili is not code-signed yet. They decide this, not you.
   - Kili opens on **Log in with Skool**. They log in with the Skool account they joined the Kili group with. Kili then reads their plan (Standard or Premium).
   - Kili's Setup screen then signs in Claude Code or Codex. Their own subscription writes the videos.
6. If `claude_code=missing` and `codex=missing`, tell them Kili's Setup screen installs and signs in Claude Code for them. Do not install it yourself unless they ask.

## Update

1. Download the newest `install.ps1` (with approval) and run `-Mode check`.
2. If the result is `up_to_date`, say so and stop.
3. If `kili_running=True`, ask the member to close Kili after any running build has finished. Never close it for them.
4. Ask, then run `-Mode update`. Report the old and new version (`installed` → `installed_now`).
5. Their projects, settings and Skool sign-in stay as they were. They do not need to log in again.

## Fix

Use this when Kili will not start, shows a blank window, says it cannot reach Skool, or the install looks broken.

1. Ask the member what they see, in one question. Then download `install.ps1` and run `-Mode check`. This needs no approval beyond the download.
2. Read the facts:
   - `installed=none` or `exe_present=False`: the program is missing. Ask, then run `-Mode fix`.
   - `reach_www.skool.com=False`: Skool cannot be reached from this computer. This is the usual cause of a "couldn't reach Skool" message. Ask them to check the internet connection, VPN, proxy or the antivirus web filter. Do not change those settings yourself. Kili keeps working offline for up to 7 days after its last good check.
   - `reach_claude.ai=False`: the agent cannot reach Anthropic. Same advice.
   - `kili_running=True` and the window does not appear: ask them to close Kili from the taskbar or Task Manager themselves, then start it again.
3. If Kili starts but stays on "Log in with Skool" with an error:
   - "not an active member of the Kili group": the Skool account has no active Kili membership. This happens when the account is wrong, the payment failed or the membership was cancelled. They fix it on Skool (`https://www.skool.com/kili`), then press **Log in with Skool** again. You cannot fix this on the computer.
   - "signed out of Skool": they press **Log in with Skool** and log in again.
4. If none of these explain it, ask, then run `-Mode fix`. It reinstalls the same or newest version and keeps all data.
5. Never delete `%APPDATA%\Kili` or the projects to "reset" Kili. If a reinstall does not help, tell the member to post in the Kili Skool group with the `KILI:` lines from `-Mode check`. Those lines hold no personal data.

## Done

Finish with three short lines:

- What changed: the version installed, or "nothing changed".
- What the member does next.
- Where to get help: the Kili group on Skool, `https://www.skool.com/kili`.
