#!/bin/bash
# Wakes the user's PC from a cloud session and waits until it is up (the /wake-pc skill).
#   bash .claude/skills/wake-pc/wake.sh [max seconds to wait, default 300]
# How: posts a "wake" comment on the GitHub issue in $WAKE_PC_ISSUE ("owner/repo#number"). Home Assistant reads
# that issue's new comments every 15 s with its own token, wakes the PC (Wake-on-LAN), waits for Windows and Claude
# to start, and answers with an "up" (or "fail") comment on the same issue. Only outbound traffic on both sides, no
# shared quota: GitHub counts the requests per token (ntfy.sh counted them per IP, and the cloud shares one IP).
# Exit: 0 up, 2 no issue set, 3 the comment could not be posted, 4 Home Assistant said fail, 5 no answer in time.
spec=${WAKE_PC_ISSUE:-}
max=${1:-300}
if ! [[ $spec =~ ^([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)#([0-9]+)$ ]]; then
  echo "WAKE_PC_ISSUE is not set (or not owner/repo#number) in this cloud environment: the PC cannot be woken from here (the /wake-pc skill, Setup)."
  exit 2
fi
repo=${BASH_REMATCH[1]} num=${BASH_REMATCH[2]}
api="repos/$repo/issues/$num/comments"
# 2 tries: one network error should not stop the wake.
since=
for _ in 1 2; do
  since=$(gh api "$api" -f body=wake --jq .created_at 2>/dev/null) && [ -n "$since" ] && break
  since=; sleep 3
done
if [ -z "$since" ]; then
  echo "The wake comment could not be posted on $repo#$num: this session cannot write to $repo. Attach it (add_repo $repo, push access) and run this again."
  exit 3
fi
echo "Wake request sent. Waiting up to $max s for the PC."
start=$(date +%s); end=$((start + max))
while [ "$(date +%s)" -lt "$end" ]; do
  sleep 10
  # The first line of each comment since ours (a tool may add a footer below the word).
  answers=$(gh api "$api?since=$since&per_page=100" --jq '.[].body | split("\n")[0]' 2>/dev/null) || continue
  if grep -qx 'up' <<<"$answers"; then echo "PC is up ($(( $(date +%s) - start )) s)."; exit 0; fi
  if grep -qx 'fail' <<<"$answers"; then
    echo "Home Assistant could not wake the PC (no answer to Wake-on-LAN in 4 min)."; exit 4
  fi
done
echo "No answer from Home Assistant in $max s (is it online, and does its GitHub poll run?)."
exit 5
