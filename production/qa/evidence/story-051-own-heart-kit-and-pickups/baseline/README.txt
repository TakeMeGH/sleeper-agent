Story 051 -- solo regression baseline ("Solo is unchanged" criterion), taken BEFORE story 051's code changes.

Code under test: a full copy of the project without .git, taken before story 051 started
(/tmp/claude-0/s/030045536102/scratchpad/base051; BASE_HEAD.txt there: 3683e79; BASE_DIRTY_COUNT.txt: 107).
Engine: Godot 4.7.2.stable.official.ed1daf0bf, Linux headless. Run on 2026-12-13.
Every PROBE line is meant to be diffed against the same probe run on the code after story 051.

Files
- regression-051r-before-1.txt, regression-051r-before-2.txt
    Two runs of .scratch/probes/p051r.gd, the solo stand-in for the lost probes p002 (heart rate, zones, drift,
    danger countdown, pass out / heart attack), p003 (substances), p006 (Shift), p007 (dive), p008 (drops) and
    p034 (Max Ammo), plus an upgrade card changing the player (story 038).
    Command: godot --headless --fixed-fps 60 --path <base051> -s res://.scratch/probes/p051r.gd
    Result: both runs 69 checks, 69 PASS, 0 FAIL, exit 0. The PROBE lines (74 with the INFO lines) are identical
    between the two runs (diff of grep '^PROBE' is empty).
- regression-037-before.txt
    .scratch/probes/p037.gd (story 037, slow motion as a zone), once.
    Command: godot --headless --fixed-fps 60 --path <base051> -s res://.scratch/probes/p037.gd
    Result: 32 checks, 32 PASS, 0 FAIL, exit 0.
- regression-039-before.txt
    .scratch/probes/p039.gd (story 039, blasted props tumble), once, headless.
    Command: godot --headless --path <base051> --fixed-fps 60 -s res://.scratch/probes/p039.gd
    Result: 67 checks, 65 PASS, 0 FAIL, 2 NOTRUN (13.canteen and 13.balcony frame time need the Performance
    monitor, which reads 0 headless; by design of p039, not a failure). Exit 0.
- regression-050-solo-before.txt
    .scratch/probes/p050.gd solo role only (no ENet: the solo role never opens a peer), with p050_run.sh's arguments
    but pointed at base051 instead of the main project.
    Command: timeout 360 godot --headless --path <base051> -s res://.scratch/probes/p050.gd -- solo dir=<scratch dir>
    Result: 7 checks, 7 PASS, 0 FAIL, exit 0.

None of the five logs has a SCRIPT ERROR or an ERROR line other than Godot's "resources still in use at exit".

To compare after story 051: run the same commands on the main project and diff the PROBE lines, e.g.
    diff <(grep '^PROBE' regression-051r-before-1.txt) <(grep '^PROBE' <after-run>.txt)
