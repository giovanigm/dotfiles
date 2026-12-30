#!/usr/bin/env bash
# Claude Code UserPromptSubmit hook.
# Injects the system state into Claude's context on every user message:
#   - active NixOS generation (and latest built generation, if pending)
#   - boot time / uptime / boot_id
#   - login session (systemd-logind session id, type, start time)
#   - flags comparing with the previous user message:
#       reboot, logout/login (session change), generation switch
# State is tracked per Claude session and also globally (so a new or resumed
# conversation still gets the diff against the last Claude activity).
set -u

input=$(cat 2>/dev/null || true)
session_key=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null || true)
session_key=$(printf '%s' "$session_key" | tr -cd 'A-Za-z0-9_-')
[[ -n "$session_key" ]] || session_key="default"

state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/claude"
session_state="$state_dir/nixos-env-${session_key}.state"
global_state="$state_dir/nixos-env-global.state"
mkdir -p "$state_dir" 2>/dev/null || true

# --- NixOS generation -------------------------------------------------------
current_system=$(readlink -f /run/current-system 2>/dev/null || true)
latest_link=$(readlink /nix/var/nix/profiles/system 2>/dev/null || true)
latest_system=$(readlink -f /nix/var/nix/profiles/system 2>/dev/null || true)
latest_gen="unknown"
if [[ "$latest_link" =~ ^system-([0-9]+)-link$ ]]; then
  latest_gen="${BASH_REMATCH[1]}"
fi

active_gen="unknown"
if [[ -n "$current_system" && "$current_system" == "$latest_system" ]]; then
  active_gen="$latest_gen"
else
  for link in /nix/var/nix/profiles/system-*-link; do
    [[ -e "$link" ]] || continue
    if [[ "$(readlink -f "$link" 2>/dev/null)" == "$current_system" ]]; then
      n=$(basename "$link")
      if [[ "$n" =~ ^system-([0-9]+)-link$ ]]; then
        active_gen="${BASH_REMATCH[1]}"
      fi
    fi
  done
fi
version=$(nixos-version 2>/dev/null | head -n1 || true)

# --- Boot -------------------------------------------------------------------
boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || true)
btime=$(awk '/^btime/{print $2}' /proc/stat 2>/dev/null || true)
boot_time="unknown"
uptime_str="unknown"
if [[ -n "$btime" ]]; then
  boot_time=$(date -d "@$btime" '+%Y-%m-%d %H:%M:%S %Z')
  now=$(date +%s)
  up=$(( now - btime ))
  days=$(( up / 86400 ))
  hours=$(( (up % 86400) / 3600 ))
  mins=$(( (up % 3600) / 60 ))
  if (( days > 0 )); then
    uptime_str="${days}d ${hours}h ${mins}m"
  elif (( hours > 0 )); then
    uptime_str="${hours}h ${mins}m"
  else
    uptime_str="${mins}m"
  fi
fi

# --- Login session ----------------------------------------------------------
sess_id="${XDG_SESSION_ID:-}"
sess_type=""
sess_state=""
sess_start=""
if [[ -n "$sess_id" ]] && command -v loginctl >/dev/null 2>&1; then
  sess_info=$(loginctl show-session "$sess_id" -p Type -p State -p Timestamp 2>/dev/null || true)
  sess_type=$(printf '%s\n' "$sess_info" | sed -n 's/^Type=//p')
  sess_state=$(printf '%s\n' "$sess_info" | sed -n 's/^State=//p')
  sess_start=$(printf '%s\n' "$sess_info" | sed -n 's/^Timestamp=//p')
fi

# --- Compare with previous state -------------------------------------------
prev_file=""
prev_scope=""
if [[ -f "$session_state" ]]; then
  prev_file="$session_state"
  prev_scope="previous message in this conversation"
elif [[ -f "$global_state" ]]; then
  prev_file="$global_state"
  prev_scope="last Claude activity (another/previous conversation)"
fi

if [[ -n "$prev_file" ]]; then
  prev_boot_id=$(jq -r '.boot_id // empty' "$prev_file" 2>/dev/null || true)
  prev_boot_time=$(jq -r '.boot_time // empty' "$prev_file" 2>/dev/null || true)
  prev_session_id=$(jq -r '.session_id // empty' "$prev_file" 2>/dev/null || true)
  prev_system=$(jq -r '.active_system // empty' "$prev_file" 2>/dev/null || true)
  prev_active_gen=$(jq -r '.active_gen // empty' "$prev_file" 2>/dev/null || true)
else
  prev_boot_id=""
  prev_boot_time=""
  prev_session_id=""
  prev_system=""
  prev_active_gen=""
fi

if [[ -z "$prev_file" ]]; then
  since="reboot=unknown logout=unknown generation_change=unknown (no previous state recorded — first check)"
  changed=0
else
  rebooted="no"
  logout="no"
  gen_changed="no"
  details=""

  if [[ -n "$prev_boot_id" && "$prev_boot_id" != "$boot_id" ]]; then
    rebooted="yes"
    details+=" reboot: previous boot was ${prev_boot_time:-unknown}, now ${boot_time}"
  fi

  # After a reboot the login session is necessarily new, even if its numeric
  # id happens to repeat.
  if [[ "$rebooted" == "yes" ]]; then
    logout="yes"
    details+=" logout: new login session ${sess_id:-unknown} after reboot"
  elif [[ -n "$prev_session_id" && -n "$sess_id" && "$prev_session_id" != "$sess_id" ]]; then
    logout="yes"
    details+=" logout: login session changed from ${prev_session_id} to ${sess_id} (same boot — logout/login)"
  fi

  if [[ -n "$prev_system" && -n "$current_system" && "$prev_system" != "$current_system" ]]; then
    gen_changed="yes"
    details+=" generation_change: active generation ${prev_active_gen:-unknown} -> ${active_gen}"
  fi

  if [[ "$rebooted" == "no" && "$logout" == "no" && "$gen_changed" == "no" ]]; then
    since="reboot=no logout=no generation_change=no (same boot, same login session, same generation as ${prev_scope})"
    changed=0
  else
    since="reboot=${rebooted} logout=${logout} generation_change=${gen_changed} (compared with ${prev_scope};${details})"
    changed=1
  fi
fi

pending="no"
if [[ "$active_gen" != "unknown" && "$latest_gen" != "unknown" && "$active_gen" != "$latest_gen" ]]; then
  pending="yes (generation ${latest_gen} built but not active — nixos-rebuild switch or reboot pending)"
fi

# --- Build context ----------------------------------------------------------
ctx=$(cat <<EOF
<nixos-env-check>
generation_active=${active_gen} generation_latest_built=${latest_gen} pending_generation=${pending}
nixos_version="${version}"
active_system=${current_system}
boot_time="${boot_time}" uptime="${uptime_str}" boot_id=${boot_id}
login_session=${sess_id:-unknown} type=${sess_type:-unknown} state=${sess_state:-unknown} started="${sess_start:-unknown}"
since_previous_message: ${since}
EOF
)

if [[ "$changed" == "1" ]]; then
  ctx+=$'\n'"Note: reboot/logout/generation_change are yes — the machine's state changed since the previous user message. Re-verify running services/processes/config before trusting observations made before that change."
fi
ctx+=$'\n'"</nixos-env-check>"

# --- Save state -------------------------------------------------------------
state_json=$(jq -n \
  --arg boot_id "$boot_id" \
  --arg boot_time "$boot_time" \
  --arg session_id "$sess_id" \
  --arg active_system "$current_system" \
  --arg active_gen "$active_gen" \
  --arg latest_gen "$latest_gen" \
  --arg checked_at "$(date '+%Y-%m-%d %H:%M:%S %Z')" \
  '{boot_id:$boot_id, boot_time:$boot_time, session_id:$session_id, active_system:$active_system, active_gen:$active_gen, latest_gen:$latest_gen, checked_at:$checked_at}' \
  2>/dev/null || true)
if [[ -n "${state_json:-}" ]]; then
  for f in "$session_state" "$global_state"; do
    printf '%s\n' "$state_json" > "${f}.tmp" 2>/dev/null && mv "${f}.tmp" "$f" 2>/dev/null || true
  done
fi

jq -n --arg ctx "$ctx" \
  '{hookSpecificOutput:{hookEventName:"UserPromptSubmit",additionalContext:$ctx}}' 2>/dev/null || true
exit 0
