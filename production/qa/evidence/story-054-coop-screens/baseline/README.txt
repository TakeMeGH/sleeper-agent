Story 054 - solo HUD baseline taken BEFORE the build (criterion 6: "Solo shows none of this, and the HUD screenshots
of stories 005 and 024 still match"). Taken 2026-12-14 by qa-tester.

WHAT WAS RUN
  Copy:    /tmp/claude-0/s/030045536102/scratchpad/base054. This is the pre-054 copy of the project: HEAD 3683e79
           (base054/BASE_HEAD.txt) plus the 191 uncommitted files of the working tree at copy time
           (base054/BASE_DIRTY_COUNT.txt). Godot ran only on this copy, never on /home/user/sleeper-agent.
           `--headless --import` was run once on the copy first. It exited 0 with no errors.
  Engine:  Godot_v4.7.2-stable_linux.x86_64 in xvfb (screen 1920x1080x24), --rendering-driver opengl3
           --rendering-method gl_compatibility, --fixed-fps 60, plus Engine.max_fps 60 and seed(54) set in the probe.
  Probe:   .scratch/probes/p054_solo.gd and p054_solo.sh. The copies in the main project and in base054 are identical.
  Command: bash base054/.scratch/probes/p054_solo.sh <base054> <this folder>/run1, then the same into run2.

  p054_solo.sh runs five Godot processes, one after another, each in its own xvfb:
    05-01-calm            test_range_hr_calm.tscn at 1280x720 (the scene of story 005's 01-calm.png)
    05-01-calm-1920x1080  the same scene at 1920x1080
    05-01-calm-1280x1024  the same scene at 1280x1024 (5:4)
    24-01-hud-balance     game_points_hud.tscn at 1280x720 (the scene of story 024's 01-hud-balance.png)
    game-solo             the real solo start, Session.start_run() (what the menu's Solo button calls), at
                          1280x720. No PNG is saved, because the tutorial's hints run on wall-clock time.
  Stories 005 and 024 name these capture scenes in their file lists. Their probe.txt files do not name a scene.
  The probe loads each scene with change_scene_to_file and keeps the scene's own debug settings, as the old
  captures did:
    - test_range_hr_calm sets 80 bpm at start, then lets it drift.
    - game_points_hud's PointsCapture (mode hud, hold_rate 0) stops the waves at frame 2 and earns 1240 at
      frame 10. The heart is not held.
  The shot is the root viewport image, saved after RenderingServer.frame_post_draw:
    - calm: 64 frames after the scene became current (1.07 s).
    - points: 100 frames after (1.67 s).
  These frames reproduce the old readouts: 77 BPM and TIME 00:01 for 005; 75 BPM, TIME 00:01 and POINTS 1740
  for 024.

FILES (in run1 and in run2)
  <name>.png        the screenshot (not for game-solo)
  <name>.rects.txt  the deterministic log, written by the probe:
    VIEW       window size, root size, visible rect, content scale and the stretch (final) transform
    STATE      heart rate at the shot, paused, time scale, process and physics delta (0.016667 = the fixed 60 fps)
    DATA       HudData.bar_height_ratio. After 054 there is also Hud.get_bar_height_ratio(), if it exists.
    WORLD      the 3D view container's rect and its SubViewport size
    VIEWMODEL  the viewmodel container's rect
    CROSSHAIR  the crosshair's rect
    BAR        the status bar's rect
    BOXES      the box row's rect
    BOX        each of the 6 boxes
    NODE       every node under the HUD's BarLayer, with:
                 key   the path from Boxes for nodes under it, so moving Boxes keeps the key
                 path  the path from BarLayer
                 also class, visible-in-tree, the global rect (canvas units), the pixel rect in the PNG, and the
                 text of every Label and glyph row, or the texture file of every TextureRect
    COOP       every co-op screen node in the whole tree (TeamPanel, TeammatePanel/Item, NetMessages(+Item),
               CoopMenu, CoopOverlay) and their count
    TUTORIAL   TutorialHost.is_active() and is_wave_held()
    INPUT      Input.mouse_mode before and after one Esc key event (Input.parse_input_event), and the distance
               one held W key (physical W, move_forward) moves the player in 30 physics frames
  <name>.log        Godot's stdout. INFO lines that depend on wall-clock time appear only here.
  exits.txt         exit code of each of the five processes

RUN-TO-RUN DIFF (run1 vs run2)
  All five processes exited 0 in both runs, with no SCRIPT ERROR or parse error.
  rects.txt: all 5 are identical (87/84/84/87/87 lines).
  PNGs: all 4 are pixel-identical and byte-identical:
    05-01-calm.png (1280x720), 05-01-calm-1920x1080.png, 05-01-calm-1280x1024.png, 24-01-hud-balance.png
  Two earlier trial runs, made with the same final probe, were also identical to each other and to run1.
  The only noise is in the .log files:
    - ALSA "ERR_CANT_OPEN" (no sound device in xvfb; Godot falls back to the dummy audio driver)
    - "Could not set V-Sync mode"
    - in 3 of the 10 logs, "2 ObjectDB instances were leaked at exit", printed at quit after the probe finished

BASELINE VALUES (1280x720, canvas units; identical in the calm, points and real solo game runs)
  bar_height_ratio 0.2000
  WorldContainer   0,0 1280x576. Its SubViewport is 1280x576, and the viewmodel container is the same rect.
  Crosshair        600,248 80x80, centred on (640,288)
  Bar              0,576 1280x144
  Boxes            9.333,585.333 1261.334x125.334
  Each box is 125 tall at y 585.333:
    SubstancePanel  9.333   w227  (ends 236.333)
    HeartPanel      241.333 w234  (ends 475.333)
    FacePanel       480.333 w117  (ends 597.333)
    RunPanel        602.333 w248  (ends 850.333)
    GunPanel        855.333 w240  (ends 1095.333)
    PointsPanel     1100.333 w170 (ends 1270.333)
  Note for plan054 section 3: the HBox gives each box a whole-pixel width, so these are the real rects. The
  plan's table uses the unrounded stretch shares (for example Substance 9.3-237.1, Heart 242.1-476.3), which
  are 0.3 to 1 px off. Compare against this log, not against the plan.
  At 1920x1080 the canvas rects are the same, and the pixels are x1.5: the bar is at px y 864, 216 tall.
  At 1280x1024 (aspect expand):
    - the bar is at 819.2 and 204.8 tall; the boxes are 186 tall at y 828.533, with the same x as above;
    - the 3D view is 1280x819.2 (SubViewport 1280x819); the crosshair is at 600,369.6.
  COOP count=0 in every run: no co-op node exists in solo before 054.
  TutorialHost:
    - the two capture scenes: active=false. They are not the game scene, as with stories 005 and 024.
    - game-solo (the real solo start): active=true and wave_held=true at frame 120. The log shows the opening
      hint "move_look" and heart limits (40,160).
  Esc, in the calm, points and game-solo runs: mouse_mode is CAPTURED before and VISIBLE after the press and
  after the release, with paused=false.
  W, in the same three runs: move_forward pressed, the player moved 2.4167 m in 30 physics frames, and
  input_locked is false.

HOW TO COMPARE AFTER STORY 054
  Do this when the builders are done and the main project has been imported once. It runs Godot on the main
  project:
    bash /home/user/sleeper-agent/.scratch/probes/p054_solo.sh /home/user/sleeper-agent <out>
  1. Exact diff. It also shows the planned restructure (Bar/Rows, a hidden TeamPanel, new paths):
       diff baseline/run1/05-01-calm.rects.txt <out>/05-01-calm.rects.txt
     Run it for each of the 5 names.
  2. Diff that ignores the restructure. Rects, texts and visibility are compared by key:
       diff <(sed -E 's/ path=[^ ]*//; s/ idx=[0-9]+//' baseline/run1/05-01-calm.rects.txt) \
            <(sed -E 's/ path=[^ ]*//; s/ idx=[0-9]+//' <out>/05-01-calm.rects.txt)
     Expected after 054, per plan054:
       - new lines Bar/Rows and Bar/Rows/TeamPanel... with vis=false;
       - the Boxes line's key changes from Bar/Boxes to Bar/Rows/Boxes;
       - a new "DATA get_bar_height_ratio()=0.2000" line;
       - in COOP, the hidden TeamPanel (vis=false) and nothing else.
     Any other change of a rect, text, VIEW, WORLD, CROSSHAIR, BAR, BOX, TUTORIAL or INPUT value is a regression.
  3. PNGs. Pass the bar's first pixel row: 576 at 1280x720, 864 at 1920x1080, 819 at 1280x1024.
       python3 -I -c 'import sys; from PIL import Image, ImageChops as C; a=Image.open(sys.argv[1]).convert("RGB"); b=Image.open(sys.argv[2]).convert("RGB"); d=C.difference(a,b); t=int(sys.argv[3]); print("whole", d.getbbox(), "bar", d.crop((0,t,a.width,a.height)).getbbox())' baseline/run1/05-01-calm.png <out>/05-01-calm.png 576
     "whole None" means pixel-identical. "bar None" means the bar region is unchanged.

COMPARED WITH THE ORIGINAL SCREENSHOTS (1280x720; for description only, not pass/fail)
  The originals were taken before later stories changed the HUD and the scenes. Pixel diffs:
    005: 560,097 of 921,600 px differ: 375,777 in the 3D view and every one of the 184,320 bar pixels.
    024: 791,872 of 921,600 px differ: 730,675 in the view (mean diff 6-9 per channel) and 61,197 in the bar.

  baseline 05-01-calm.png vs story-005-status-bar-hud/01-calm.png:
    Bar:
      - The old bar has 5 boxes in a light-bevelled style:
          substance x 6-177, heart 184-563, face 570-725, run 732-990, gun 997-1273.
        The baseline has 6 boxes in the dark frame style (the story 024 layout):
          substance 9-236, heart 241-475, face 480-597, run 602-850, gun 855-1095, and a new POINTS box at
          1100-1270 showing 0.
      - The substance box now has names and counts ("Coffee 7/9", "Cigarette 3/5") and a held-item row
        (< coffee > bar 100%). Before, it had icons and the counts 7 and 3.
      - Heart: "77 BPM" with a bigger icon, the trace inside a dark track, and NORMAL under it. Before, NORMAL
        was above the trace.
      - The run box reads "ENEMIES LEFT 8 / WAVE 1 / TIME 00:01". Before, it read "ENEMIES 8 / WAVE 1 / TIME 0:01"
        with glyph digits.
      - The gun box has a slot row "1 PISTOL | 2 - | 3 -" above 12/inf. Before, it had a pistol icon,
        "PISTOL" and 12/inf.
      - The face is smaller.
    3D view:
      - Same test range and dummies, but framed tighter: the boxes and dummies are larger.
      - The floor and boxes are darker grey: the mean view brightness is about 70 now and was about 95.
      - The viewmodel changed from a bare arm and a flat grey pistol to gloved hands holding a coffee can (left)
        and a black pistol (right).
      - The white crosshair shows on the middle dummy at (640,288).
      - There is a faint grey puff near (505,375).
  baseline 24-01-hud-balance.png vs story-024-points-economy/01-hud-balance.png:
    Bar:
      - The same 6 boxes and readouts: Coffee 7/9, Cigarette 3/5, 100%, 75 BPM NORMAL, ENEMIES LEFT 0, WAVE 0,
        TIME 00:01, 12/inf, POINTS 1740.
      - Box edges moved by 1 to 3 px. The outer frame edges are:
          old: 10-238, 243-478, 483-598, 603-851, 856-1097, 1103-1271
          new: 9-236, 241-475, 480-597, 602-850, 855-1095, 1100-1270
        So Substance and Heart are 1 px narrower, Face is 2 px wider, Points is 2 px wider and starts 3 px
        further left, and Gun is 1 px narrower.
      - The gun box changed from "< pistol icon > Pistol" to the slot row "1 PISTOL | 2 - | 3 -".
      - The heart trace is at another phase.
    3D view:
      - Same canteen, viewpoint, tables and viewmodel pose.
      - The lighting is brighter and warmer: an orange glow behind the left pillar, a lit ceiling and right wall,
        and a red and white sign at the right edge (x about 1270, y 260-345).
  story-005's 05-1080p.png is a cropped 1280x720 window (its notes say so), so it was not compared with
  05-01-calm-1920x1080.png.
