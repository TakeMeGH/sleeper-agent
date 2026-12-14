Story 053 (down, revive, run end, travel): solo regression BASELINE, taken on the code before story 053
=====================================================================================================

Story 053 ends with "Solo is unchanged: collapse, tip, results and restart as today (story 018's probe passes)."
Story 018's probe was lost with .scratch; its copy is production/qa/evidence/story-018-death-and-loading-flow/
probe_script.gd.txt and its log is probe.txt next to it. It was restored as .scratch/probes/p018.gd, with a driver
.scratch/probes/p018_run.sh, and run on the pre-053 copy, so the after-053 runs can be diffed against this.

Where it ran
------------
Baseline copy: B=/tmp/claude-0/s/030045536102/scratchpad/base053 (a full copy without .git and evidence, taken before
story 053's builders started; BASE_HEAD.txt 3683e79, BASE_DIRTY_COUNT.txt 152). Godot 4.7.2.stable.official.ed1daf0bf,
Linux, 2026-12-14 02:48-02:56 UTC. Builders were editing src/ in the main project at the same time; nothing here ran
on the main project.
G=/tmp/claude-0/s/030045536102/scratchpad/godot-bin/Godot_v4.7.2-stable_linux.x86_64

The restored probe (.scratch/probes/p018.gd; copied unchanged into $B/.scratch/probes/)
--------------------------------------------------------------------------------------
One change from the story 018 copy, listed in its header: _initialize() calls TutorialHost.skip() before the game
enters the tree. The tutorial (story 023) did not exist when story 018 ran; since story 045 LevelRotation turns it on
for game.tscn played solo, and its opening clamps the heart rate and holds wave 1, so the debug pass-out never ended
the run. Run unchanged on $B, the copy reached "PROBE TIMEOUT stages=" at frame 1500 in all 11 run-end modes; the
other four (restart_mid, fallside, loadfail, travel) ran as logged. p019r/p035r/p051r/p052r make the same call.
No check, mode, timing or output line was changed. Parse check on $B: "ok: res://.scratch/probes/p018.gd".

The driver (.scratch/probes/p018_run.sh <project-path> <out-dir> [mode ...]; --norm <file>)
------------------------------------------------------------------------------------------
Runs the 15 modes one at a time:
    timeout 120 $G --headless --max-fps 60 --path <project-path> -s res://.scratch/probes/p018.gd -- <mode>
--max-fps 60, not --fixed-fps 60: that is the probe's own usage line and story 018's log header. The probe times the
flow in wall-clock ms and acts on frame numbers, and the game counts the flow in real time (RealClock), so
--fixed-fps would run frames faster than real time and the run-end modes would hit the probe's 1500-frame TIMEOUT.
The probe prints observations only; the driver turns them into CHECK PASS/FAIL lines against story 018's evidence
(story-018-death-and-loading-flow-evidence.md, its probe.txt) and plan053 section 4: layers 20/25/30/3; level starts
black and clears only once ready; run end reason; crosshair hidden; fall side; stage order; times within 50 ms of
story 018's (rest 1101, fade 2317, tip 2834, results 7983; results = tip with no tip); roll 65 / pitch 30 / sideways
0.5 / arms 0.80 (comfort 0: all 0, no rise); 0 clip frames; rest camera identical to story 018's; results shown,
paused; gun asleep within 1.5 m; skip within 50 ms, no restart; restart reload < 200 ms from black, mid-run 200-400 ms
after a fade to >= 0.9; new scene starts covered and clears once ready; fallside, wall rays, loadfail and travel lines
as logged. Fed story 018's own probe.txt, every check passes except restart R4 (that log was trimmed, see below).
Output per run: <mode>.txt (full output + CHECK lines), summary.txt (one line per mode), probe.txt (PROBE lines under
"=== mode", story 018's layout), probe-norm.txt (probe.txt with run-varying values masked: ms, frame numbers,
cam_y_rises, the clip-check denominator, restart fade alphas, times_ms values; gun sample lines dropped).

Files
-----
p018-run1/, p018-run2/   p018_run.sh $B <dir>, twice.
p018-run1-vs-run2.diff   diff p018-run1/probe-norm.txt p018-run2/probe-norm.txt
p018-old018-vs-run1.diff diff <(p018_run.sh --norm story-018-death-and-loading-flow/probe.txt) p018-run1/probe-norm.txt
regression-051r-before.txt  timeout 900 $G --headless --fixed-fps 60 --path $B -s res://.scratch/probes/p051r.gd
regression-052r-before.txt  timeout 900 $G --headless --fixed-fps 60 --path $B -s res://.scratch/probes/p052r.gd
                         (both probes were already in $B, identical to .scratch/probes/ and to story 051/052's copies)
run-summary.txt          one line per mode and run, the diffs, p051r and p052r.

Results
-------
p018 run 1: 15 modes, PASS 166, FAIL 0, SCRIPT ERROR 0, other ERROR 0, every mode exit 0.
p018 run 2: the same (166/0/0/0). Per mode (both runs): flow, slowmo, comfort0, notip, tip0 13; skip_enter,
    skip_click 11; restart 12; restart_mid 7; wall_side, wall_face, hit_left 14; fallside 6; loadfail 5; travel 7.
p051r: exit 0, PASS 69, FAIL 0, SCRIPT ERROR 0 (PROBE lines identical to story 052's suite-final/regression-051r.txt).
p052r: exit 0, PASS 61, FAIL 0, SCRIPT ERROR 0 (PROBE lines identical to story 052's suite-final/regression-052r.txt).
The only ERROR/WARNING lines are the engine's exit-time "N resources still in use" / "ObjectDB instances leaked"
notices (teardown noise, not counted, as in the 051/052 baselines), plus loadfail's two expected LEVEL errors.

Run 1 vs run 2: the normalised PROBE lines are identical (empty diff). What the mask hides varies by a frame:
    stage times 0-17 ms (e.g. results 7966/7967/7983/7984), run-end frame 95/96, level clear frame 19-21,
    cam_y_rises 5/6, restart reload 78/87 ms, mid-run reload 282/290 ms (alpha before it 0.995/0.997), new-scene first
    alpha 0.76-0.81, travel done frame 214/215; gun samples differ in the 3rd decimal (final distance the same).
    Cause: --max-fps 60 is real-time pacing; where a wall-clock threshold falls relative to a 16.7 ms frame moves.

Story 018's log vs run 1: once normalised, the only difference is 33 lines that run 1 has and the old log does not:
    "event phase_buckle", "event gun_released" and "event phase_settle" in each of the 11 run-end modes. The probe
    prints every _mark() event, and the old log's own summary/times_ms lines list those three, so the old probe.txt
    was trimmed when it was saved; the code prints them as it always did. Every other line matches: layers, stage
    order, rest cameras (exact), collapse numbers, wall rays, fallside sides, loadfail, travel, restart lines.
    Masked values: the stage times match within 2 ms of story 018's, except gun_released, which fires one 60 Hz frame
    earlier now (67-69 ms, 5 frames after run end) than in the old log (84-86 ms, 6 frames). death_collapse.gd (only a
    comment added by story 037), RealClock (same), death_flow.tres (gun_release_seconds 0.08, unchanged per story 018's
    stamp hash) are unchanged. 0.08 s sits between the 5th tick (0.083 s) and the 6th, and the collapse clock takes
    the smaller of the wall step and delta each frame, so frame pacing decides it. Probable cause: the host (story
    018's run was most likely on the Windows build pinned in VERSION.md; these ran on Linux headless). Not verified.
    It is within the 50 ms tolerance. Because of it, the dropped gun lands 0.69 m from the player in all the plain
    modes (0.60 wall_side, 0.78 slowmo still falling) where story 018 logged 1.04-1.07 m in most and 0.69 in flow.
Story 018 files changed since its stamp (git hash-object on $B): death_collapse.gd (comment only), level_rotation.gd,
    run_end_screen.gd, player_controller.gd, viewmodel.gd, game.tscn. run_flow.gd, death_flow_data.gd, death_tip.gd,
    screen_fade.*, tip_list_data.gd, death_flow.tres, tips.tres and the capture scenes are unchanged.

After story 053
---------------
Run the same on the post-053 project (once it parses clean):
    .scratch/probes/p018_run.sh /home/user/sleeper-agent <after-dir>
    diff p018-run1/probe-norm.txt <after-dir>/probe-norm.txt
    timeout 900 $G --headless --fixed-fps 60 --path . -s res://.scratch/probes/p051r.gd   (and p052r.gd)
    diff <(grep '^PROBE' regression-051r-before.txt) <(grep '^PROBE' <after>.txt)
An empty p018 normalised diff plus 166/0 means solo's death flow is unchanged. Story 053's TutorialHost.skip() needs
no change unless 053 touches the tutorial.
