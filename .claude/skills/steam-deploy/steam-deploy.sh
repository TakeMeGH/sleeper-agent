#!/usr/bin/env bash
# steam-deploy.sh — the commands behind /steam-deploy: exports the Windows build
# and uploads it to Steam with steamcmd. SKILL.md decides when to run each one
# and asks the person before an upload.
#
# Usage: bash .claude/skills/steam-deploy/steam-deploy.sh <command>
#   check                     what is installed, logged in and set (changes nothing)
#   build                     export the "Windows Steam" preset to build/steam,
#                             then start it headless: to the menu, and in a run
#   info                      the app's branches and builds, as Steam reports them
#   upload --desc TEXT [--branch NAME] [--preview]
#                             upload build/steam; --branch puts it live on that
#                             beta branch; --preview uploads nothing
#
# The App ID comes from assets/data/net/steam.tres. The Steam login NAME comes
# from $SDK/build_user.txt, outside the repo. The password is never read, stored
# or passed here: the person logs in to steamcmd once and steamcmd keeps the token.
#
# Exit codes: 0 done; 1 something needed is missing; 2 usage error; 3 the export
# failed or the exported game logged errors; 4 steamcmd failed.

set -u

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
cd "$ROOT" || exit 1

SDK="${STEAMWORKS_SDK:-E:/steamworks_sdk_165}"
STEAMCMD="$SDK/sdk/tools/ContentBuilder/builder/steamcmd.exe"
STEAM_CONFIG="$SDK/sdk/tools/ContentBuilder/builder/config/config.vdf"
USER_FILE="$SDK/build_user.txt"
GODOT="${GODOT_CONSOLE:-E:/GodotEngine/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"

PRESET="Windows Steam"
EXE="SleeperAgent"
OUT="build/steam"
UPLOAD="build/steam-upload"
CHECK="build/steam-check"
RUN_SCENE="res://src/run/game.tscn"
FILES="$EXE.exe $EXE.pck libgodotsteam.windows.template_release.x86_64.dll steam_api64.dll"

APP_ID="$(sed -n 's/^app_id = \([0-9][0-9]*\).*/\1/p' assets/data/net/steam.tres)"
# Steam gives an app's first depot the App ID plus one (true for 4948960).
DEPOT_ID="$(( ${APP_ID:-0} + 1 ))"
STEAM_USER="$(head -n 1 "$USER_FILE" 2>/dev/null | tr -d '\r\n ')"

stop() { echo "steam-deploy: $2" >&2; exit "$1"; }

need_login() {
  [ -x "$STEAMCMD" ] || stop 1 "steamcmd not found at $STEAMCMD"
  [ -n "$STEAM_USER" ] || stop 1 "no Steam login name in $USER_FILE"
}

steamcmd() {
  "$STEAMCMD" +@ShutdownOnFailedCommand 1 +@NoPromptForPassword 1 \
    +login "$STEAM_USER" "$@" +quit < /dev/null
}

has_preset() { grep -q "^name=\"$PRESET\"" export_presets.cfg 2>/dev/null; }

# export_presets.cfg is gitignored, so a fresh clone or worktree lacks the preset.
add_preset() {
  has_preset && return 0
  local last next
  last="$(sed -n 's/^\[preset\.\([0-9]*\)\]$/\1/p' export_presets.cfg 2>/dev/null | sort -n | tail -n 1)"
  next=$(( ${last:--1} + 1 ))
  { echo; sed "s/^\[preset\.N/[preset.$next/" "$(dirname "$0")/windows-preset.cfg"; } >> export_presets.cfg
  echo "preset	added \"$PRESET\" to export_presets.cfg as preset.$next"
}

cmd_check() {
  local state
  [ -x "$GODOT" ] && state=present || state=MISSING
  echo "godot	$state	$GODOT"
  [ -x "$STEAMCMD" ] && state=present || state=MISSING
  echo "steamcmd	$state	$STEAMCMD"
  [ -n "$STEAM_USER" ] && state=set || state=MISSING
  echo "login name	$state	$USER_FILE"
  # Only whether the account has a saved login; the file holds tokens, never print it.
  if [ -n "$STEAM_USER" ] && grep -qi "\"$STEAM_USER\"" "$STEAM_CONFIG" 2>/dev/null; then state=saved; else state="NOT SAVED"; fi
  echo "steam login	$state"
  echo "app	${APP_ID:-MISSING}	depot $DEPOT_ID"
  has_preset && state=present || state="missing (build adds it)"
  echo "preset	$state"
  echo "cheats in release	$(sed -n 's/^enabled_in_release = //p' assets/data/debug/cheats.tres)"
  state="$(date +%Y.%m.%d)-$(git rev-parse --short HEAD 2>/dev/null)"
  [ -n "$(git status --porcelain 2>/dev/null)" ] && state="$state-dirty"
  echo "label	$state"
  [ -f "$OUT/$EXE.pck" ] && echo "last build	$(date -r "$OUT/$EXE.pck" '+%Y-%m-%d %H:%M')" || echo "last build	none"
}

cmd_build() {
  [ -x "$GODOT" ] || stop 1 "Godot not found at $GODOT"
  mkdir -p "$OUT" && touch build/.gdignore
  add_preset
  # So a failed export can never leave the last build looking fresh.
  ( cd "$OUT" && rm -f $FILES )
  "$GODOT" --headless --path . --export-release "$PRESET" "$OUT/$EXE.exe" > build/export-steam.log 2>&1
  echo "export	exit $?	build/export-steam.log"
  grep -n "ERROR" build/export-steam.log && stop 3 "the export log has errors"
  local f missing=0
  for f in $FILES; do
    if [ -s "$OUT/$f" ]; then echo "file	$(stat -c %s "$OUT/$f")	$f"; else echo "file	MISSING	$f"; missing=1; fi
  done
  [ "$missing" = 0 ] || stop 3 "the build is incomplete"
  for f in "$OUT"/*; do
    case " $FILES " in *" ${f##*/} "*) ;; *) stop 3 "$f is not part of the build and would be uploaded; move it away" ;; esac
  done
  start_game menu "$OUT"
  grep -E "^Steam " build/steam-start-menu.log
  # A release build takes no scene on its command line, so a copy that is never
  # uploaded opens the run scene through override.cfg.
  mkdir -p "$CHECK" && ( cd "$OUT" && cp $FILES "$ROOT/$CHECK/" ) || stop 3 "could not copy the build to $CHECK"
  printf '[application]\n\nrun/main_scene="%s"\n' "$RUN_SCENE" > "$CHECK/override.cfg"
  start_game run "$CHECK"
  grep "^LEVEL loaded" build/steam-start-run.log || stop 3 "the exported game never loaded its level"
}

# start_game <name> <folder>: the log file closes before engine shutdown, so known
# exit-time leak notes stay out of it.
start_game() {
  local log="build/steam-start-$1.log" code
  rm -f "$log"
  timeout 120 "$2/$EXE.exe" --headless --quit-after 300 --log-file "$(cygpath -m "$ROOT")/$log" > /dev/null 2>&1
  code=$?
  echo "start $1	exit $code	$log"
  [ "$code" = 0 ] && [ -s "$log" ] || stop 3 "the exported game did not start and quit cleanly"
  grep -n "ERROR" "$log" && stop 3 "the exported game logged errors"
  return 0
}

cmd_info() {
  need_login
  steamcmd +app_info_update 1 +app_info_print "$APP_ID" || stop 4 "steamcmd failed"
}

cmd_upload() {
  local desc="" branch="" preview=0 code
  while [ $# -gt 0 ]; do
    case "$1" in
      --desc) [ $# -ge 2 ] || stop 2 "--desc needs a value"; desc="$2"; shift 2 ;;
      --branch) [ $# -ge 2 ] || stop 2 "--branch needs a value"; branch="$2"; shift 2 ;;
      --preview) preview=1; shift ;;
      *) stop 2 "unknown argument: $1" ;;
    esac
  done
  [ -n "$desc" ] || stop 2 "--desc is needed"
  [ "$preview" = 1 ] && branch=""
  case "$branch" in
    default|public) stop 2 "steamcmd cannot set the default branch live; do it on the Steamworks site" ;;
    *[!A-Za-z0-9_.-]*) stop 2 "branch name has characters this script does not pass on: $branch" ;;
  esac
  need_login
  [ -s "$OUT/$EXE.exe" ] && [ -s "$OUT/$EXE.pck" ] || stop 1 "no build in $OUT; run build first"
  mkdir -p "$UPLOAD/output"
  # Paths are relative to this file, as in the SDK's simple_app_build.vdf.
  cat > "$UPLOAD/app_build.vdf" <<VDF
"AppBuild"
{
	"AppID" "$APP_ID"
	"Desc" "$(printf %s "$desc" | tr -d '"\\')"
	"Preview" "$preview"
	"SetLive" "$branch"
	"ContentRoot" "..\\steam\\"
	"BuildOutput" "output\\"
	"Depots"
	{
		"$DEPOT_ID"
		{
			"FileMapping"
			{
				"LocalPath" "*"
				"DepotPath" "."
				"Recursive" "1"
			}
		}
	}
}
VDF
  steamcmd +run_app_build "$(cygpath -m "$ROOT")/$UPLOAD/app_build.vdf" > "$UPLOAD/steamcmd.log" 2>&1
  code=$?
  echo "steamcmd	exit $code	$UPLOAD/steamcmd.log"
  grep -E "Successfully finished|BuildID|ERROR|FAILED|Failure" "$UPLOAD/steamcmd.log"
  [ "$code" = 0 ] || stop 4 "steamcmd failed; see the log and $UPLOAD/output/*.log"
}

case "${1:-}" in
  check) cmd_check ;;
  build) cmd_build ;;
  info) cmd_info ;;
  upload) shift; cmd_upload "$@" ;;
  *) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
