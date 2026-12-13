---
name: wake-pc
description: Wake the user's PC from a cloud session (Wake-on-LAN through Home Assistant), wait until Windows and Claude run there, then go on with Remote Control. Use when a task needs the user's PC (a local file, app, script, signed-in tool) and the PC may be off or asleep, when the PC shows offline, or when the user says /wake-pc, "wake my PC", "kapcsold be a gépet".
metadata:
  short: "Wakes your PC from the phone and goes on there with Remote Control."
---

# Wake the PC

A task started from the phone must not stop at "the PC is off". Wake it, wait, go on.

## Steps

1. **Is the PC already there?** In a project thread: `list_devices`. A device that is reachable now: skip to
   step 3. Elsewhere (a plain cloud session): go to step 2.
2. **Wake it and wait:** `bash .claude/skills/wake-pc/wake.sh` (one call, up to 5 min; it sends the wake request
   and waits for Home Assistant's "up"). By exit code:
   - 0: the PC is up. Go on.
   - 3: this session cannot write to the wake issue's repo (the owner/repo part of `WAKE_PC_ISSUE`). Attach it with
     `add_repo` (push access) and run `wake.sh` again. Still 3: say so in one line and go on with the rest.
   - 2: the setup is missing (no `WAKE_PC_ISSUE`). Tell the user in one line, give the Setup steps below that are
     missing, and go on with the work that does not need the PC.
   - 4 or 5: the PC did not wake. Say so in one line (from shutdown: Wake-on-LAN in the BIOS may be off) and go on
     with the rest.
3. **Go on there.** In a project thread: `list_devices` again, then `start_remote_control` with the listed folder.
   A device still not reachable 1 min after "up": Claude did not start on the PC (Setup, PC, step 2). In a plain
   cloud session: tell the user in one line to open the PC's Remote Control session in the Claude app (Code tab,
   the session named after the PC). The hook `wake-pc.mjs` already sends the wake request when a project thread
   calls a device tool, so step 2 often finds the PC on its way up.

Never ask the user to wake the PC by hand before trying this. Never sleep in a loop yourself: `wake.sh` waits.

## How it works

The cloud cannot reach the home network. So the session posts a "wake" comment on a closed GitHub issue in a
private repo (`WAKE_PC_ISSUE`, for example `owner/home-lab#12`), with the GitHub access every cloud session has.
Home Assistant at home reads that issue's new comments every 15 s with its own token, sends Wake-on-LAN, waits for
the PC, then 1 more minute for Windows to log in and Claude to start, and answers with an "up" comment (or "fail"
after 4 min). Both sides only call out; no port is open at home, and no shared quota applies (GitHub counts per
token; ntfy.sh, used before, counted per IP, and all cloud sessions share one IP: it ran out on 2026-12-12).
From full shutdown, Windows logs in by itself (Autologon) and locks the screen at once; Claude starts at login.

## Setup (once; the user's steps, written out in the chat when one is missing)

**Wake issue:** an issue in a private repo of the user's, closed at once so it stays out of the open work
(Claude can open it). Its comments are the messages.

**GitHub token for Home Assistant** (the user's step; Claude never sees the token): github.com, profile picture,
Settings, Developer settings, Personal access tokens, Fine-grained tokens, Generate new token. Name `Home Assistant
wake`; Expiration: the longest offered; Repository access: Only select repositories, the wake issue's repo;
Permissions, Repository permissions, Issues: Read and write. Generate, copy it into `/config/secrets.yaml` as
`claude_wake_auth: "Bearer <token>"`.

**Home Assistant:** `ha-package.yaml` from this folder as `/config/packages/claude_wake.yaml` (packages turned on
in `configuration.yaml`), with the wake issue and the user's own PC switch and wake script filled in. Then a
Core restart (ask the user first).

**Cloud environment** (claude.ai, Code, the environment menu, the gear beside the environment): Environment
variables, add `WAKE_PC_ISSUE=<owner>/<repo>#<number>`. No network entry is needed: GitHub is always reachable. A
project picks that environment in Project settings, Cloud environment. New sessions get it.

**PC** (once; no administrator rights needed): `pc-setup.ps1` from this folder. It makes Claude start at login, and, once Autologon is
on, locks the screen right after login (run it again after Autologon). Then by hand: Wake-on-LAN in the BIOS (needed from shutdown only), and Sysinternals
Autologon for full shutdown. Test: shut the PC down, start a project thread from the phone that needs the PC.
