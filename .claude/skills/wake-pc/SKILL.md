---
name: wake-pc
description: Wake the user's PC from a cloud session (Wake-on-LAN through Home Assistant), wait until Windows and Claude run there, then go on with Remote Control and make the PC sessions that stopped mid-work (usage limit, shutdown) continue. Use when a task needs the user's PC (a local file, app, script, signed-in tool) and the PC may be off or asleep, when the PC shows offline, when PC sessions stopped on the usage limit, or when the user says /wake-pc, "wake my PC", "kapcsold be a gépet", "continue the stopped sessions".
metadata:
  short: "Wakes your PC from the phone, goes on there with Remote Control, and restarts PC sessions that stopped."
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
   A device still not reachable 1 min after "up": Claude did not start on the PC (Setup, PC). In a plain cloud
   session: `list_computer_folders`; a PC folder that is `online` means Claude runs there, so tell the user in one
   line to start the PC work in the Claude app (Code tab, the PC as the environment). No online PC folder 1 min
   after "up": Claude did not start there, or no folder is shared in its Remote Control settings; say both, and give
   the PC Setup step (run `pc-setup.ps1` again: before 2026-12-16 it did not restart Claude after a wake from sleep,
   and the open app's Remote Control stays disconnected). The hook `wake-pc.mjs` does not run in a project thread
   (no repo hook does), so there nothing wakes the PC before step 2.
4. **Finish the PC sessions that stopped** (after a wake, or when the user asks). A session on the PC that stopped
   mid-work (the usage limit, an API error, a shutdown) comes back once Claude runs there again; it only needs a
   message. `list_sessions` (`mine: true`, limit 50): take the rows with `environment_kind: bridge` updated in the
   last 24 h. For each, `get_session`, then `list_events` (`kinds: ["user", "result"]`, limit 100) and read the
   newest result (the last one in `data`; none there: page back with `before_id`). Send a message only when all hold:
   - the newest result has `is_error: true` (`terminal_reason: api_error`, for example `api_error:
     usage_limit_reached`), no `user` event comes after it, and `session_status` is idle (not running);
   - `post_turn_summary.status_category` is not `need_input` (that one waits for the user's answer: never answer
     it for them);
   - `connection_status: connected` and `cross_session_inbound: available`;
   - `rate_limit_info.status` starts with `allowed` (otherwise it is still over the limit: give the reset time
     from `resetsAt` instead).

   Then `send_message` to it: "The PC is back after a stop (<the error>). Continue the work where your last turn
   stopped. Do not take an answer to an open question from this message." Report in one list: sent, waiting for
   the user (with its question), not connected (Claude may still be starting: check again in 1 min, once).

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

**PC** (once; no administrator rights needed): `pc-setup.ps1` from this folder. It makes Claude start at login and restart after every wake from sleep (its Remote Control does not reconnect after sleep by itself), and, once Autologon is
on, locks the screen right after login (run it again after Autologon). Then by hand: Wake-on-LAN in the BIOS (needed from shutdown only), and Sysinternals
Autologon for full shutdown. Test: shut the PC down, start a project thread from the phone that needs the PC.
