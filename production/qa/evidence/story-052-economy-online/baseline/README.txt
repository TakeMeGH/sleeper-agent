Story 052 (the economy online): solo regression BASELINE, taken on the code before story 052
=======================================================================================

Story 052 ends with "Solo is unchanged. The probes of stories 024-034 and 038 pass." The probes of 024-034 were lost
with earlier sessions; only their logs survive (production/qa/evidence/story-0NN-*/probe.txt). p052r is one solo
stand-in that covers the same ground on today's game scene; p038, p038b (story 038) and p051r (story 051's stand-in,
which already covers 034 Max Ammo) survive and were run as they are. Everything here ran on the pre-052 copy, so the
after-052 runs can be diffed against it line by line.

Where it ran
------------
Baseline copy: /tmp/claude-0/s/030045536102/scratchpad/base052 (a full copy of the project without .git, taken before
story 052 started; its BASE_HEAD.txt and BASE_DIRTY_COUNT.txt name the commit and the uncommitted file count; both are
printed in run-summary.txt). Godot 4.7.2.stable.official.ed1daf0bf, Linux.
G=/tmp/claude-0/s/030045536102/scratchpad/godot-bin/Godot_v4.7.2-stable_linux.x86_64
B=/tmp/claude-0/s/030045536102/scratchpad/base052
The whole set is the script /tmp/claude-0/s/030045536102/scratchpad/run052r_base.sh (scratch, not kept); its commands
are listed below.

Files
-----
parse-check-p052r.txt
    The parse check of the probe on the main project (the only thing run against it):
    $G --headless --path . -s res://.claude/scripts/godot-parse-check.gd -- res://.scratch/probes/p052r.gd

regression-052r-before-1.txt, regression-052r-before-2.txt
    p052r (.scratch/probes/p052r.gd, copied unchanged into $B/.scratch/probes/) run twice on the baseline:
    timeout 900 $G --headless --fixed-fps 60 --path $B -s res://.scratch/probes/p052r.gd
    Lines: PROBE PASS|FAIL <id> <check> | <measured values>; PROBE INFO <values>; PROBE TOTAL. Exit 1 on any FAIL.

regression-052r-before-diff.txt
    diff <(grep '^PROBE' regression-052r-before-1.txt) <(grep '^PROBE' regression-052r-before-2.txt)
    Empty when the two runs print the same PROBE lines (the probe is deterministic).

regression-038-before.txt
    Story 038's probe, as its header says (no arguments, real time, headless; about 3 minutes):
    timeout 900 $G --headless --path $B -s res://.scratch/probes/p038.gd

regression-038b-before.txt
    Story 038's follow-up probe, as its header says (windowed under xvfb: mouse mode, a real click, a buy hold cut by
    the cards):
    timeout 600 xvfb-run -a $G --path $B --rendering-driver opengl3 --rendering-method gl_compatibility \
        --resolution 1280x720 -s res://.scratch/probes/p038b.gd

regression-051r-before.txt
    Story 051's solo stand-in (heart, substances, Shift, dive, drops, Max Ammo = 034, an upgrade card):
    timeout 900 $G --headless --fixed-fps 60 --path $B -s res://.scratch/probes/p051r.gd

run-summary.txt
    One line per run: exit code, PASS/FAIL/NOTRUN counts, SCRIPT ERROR count, the PROBE TOTAL line, and the
    run 1 vs run 2 diff count.

After story 052: run the same commands with --path . (or a post-052 copy) and diff the PROBE lines against these
files, e.g. diff <(grep '^PROBE' regression-052r-before-1.txt) <(grep '^PROBE' <after>.txt).

What p052r checks (and which lost probe each stands in for)
-----------------------------------------------------------
B1-B3  run start: 500 points, nothing earned; pistol only in 3 slots; no door, luck levels 0; one crate, machine,
       slot machine with two luck buttons, door in the canteen (024, 025, 026, 027, 029, 033)
A1     heart bonus bands at story 024's logged rates (024)
A2-*   13 payouts through the game's PointsEarner: hit / melee / ranged / boss kill at the bands, story 024's numbers,
       the wallet, the run's earned counter and payout_made (024)
A3     one payout per shot: two wounded, hits then the kill, kill + wound, no hit (024)
A4     rounding of x1.5 / x2 payouts (024)
W1-W2  wallet spend all or nothing, refused / spent signals, earned counts gains only (024)
A5     real pistol shots at a melee enemy: 10 per wounding shot, 60 for the kill (024)
A6-A7  the HUD points counter rolls up / down to the balance with the -150 delta, stepped by hand (024)
G1-G3  three gun slots: first empty slot, into the hand, the replace rules, the toss (025)
C1-C6  ammo crate: in reach, refused PISTOL_IN_HAND / AMMO_FULL / CANNOT_AFFORD with their texts, half hold and
       cancel, full hold buys (500 taken, spare filled, lid), the real interact action loop (026)
V1-V2  vending machine coffee and cigarette: refused CANNOT_AFFORD, a buy adds one and takes 300 (tray), at the cap
       refused ITEM_FULL with its text (026)
K1-K10 slot machine: 950, refused when short, a pull takes the price and its result (fixed rng) equals a plain
       SlotPull, one pull at a time, landing when the cues end within roll + 2 s (027, 030, 031), TAKE <GUN> free,
       the gun given with its PAIR grade (030), a carried gun upgraded to LINE in its slot (030), a jackpot gives
       an Overdosed gun (032), an untaken offer expires without a refund (027, 030)
L1-L6  Tier Luck and Line Luck: level 0 prompts and prices, refused when short, a buy raises the RunState level and
       the price, MAXED at level 4, the next pull reads the run's levels (033)
D1-D4  the canteen door: 750, refused when short, a buy opens it, RunState and door_opened, a second buy refused,
       the area's spawn points join the rotation once passable, lit, OPEN (029)
U1-U2  a cleared wave holds the next wave, deals three cards (seed 7) and pauses the tree; a pick raises the card,
       releases, unpauses, and the next wave starts after it (038's ground)

Results
-------
(run 2026-12-13 22:46-22:48 UTC; the per-run lines are in run-summary.txt)
p052r run 1: exit 0, 61 checks, PASS 61, FAIL 0, no SCRIPT ERROR
p052r run 2: exit 0, 61 checks, PASS 61, FAIL 0, no SCRIPT ERROR
p052r run 1 vs run 2: the PROBE lines are identical (regression-052r-before-diff.txt is empty). The only non-PROBE
    difference is run 1's exit-time "22 ObjectDB instances leaked / 9 resources still in use" notice, which run 2 did
    not print (engine teardown noise, not a check).
p038:  exit 0, 86 checks, PASS 84, FAIL 0, NOTRUN 2 (the two headless mouse-mode checks, which say they need a
    windowed run; p038b covers them)
p038b: exit 0, 9 checks, PASS 9, FAIL 0 (windowed under xvfb)
p051r: exit 0, 69 checks, PASS 69, FAIL 0
No FAIL on the baseline.

Note on parse-check-p052r.txt: it ran against the main project while builders were editing it. The probe itself is
"ok". The SCRIPT ERROR lines in that log come from the tree as it was then (src/economy/buy_station.gd uses
EconomySync, which was not declared/registered yet, and every script depending on it failed to compile), not from the
probe. Run the after-052 probes only once the main project parses clean.
