Story 049 solo baseline, taken on the code before any story 049 change (story 048's final code), 2026-12-13.

- regression-042-before.txt: p042 (story 042, projectile bullets), copied from story 048's final suite (regression-042-final.txt): 45 PASS, 0 FAIL. No game code changed between that run and the start of 049.
- regression-039-before.txt: p039 (story 039, blasted props tumble), the same source: 65 PASS, 2 NOTRUN (as before), 0 FAIL.
- regression-035-before.txt: p035r.gd (p035r.gd.txt here), qa-tester's stand-in for story 035's lost grenade-launcher probe: 84 PASS, 0 FAIL, 18 INFO; two final runs gave identical PASS/FAIL lines.
- regression-036-before.txt, regression-036b-before.txt: NOT a baseline. p036 and p036b stop at once with a SCRIPT ERROR on PushablePropData.blast_shove_speed, a field story 039 removed (story-039-blasted-props-tumble-evidence.md line 96), then hang until the 900 s timeout. They have been stale since story 039; p039 replaced them. Kept as the record of that run.
