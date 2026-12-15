Story 050 solo baseline, taken 2026-12-13 on the code before any story 050 change (story 049's final code, uncommitted
on top of the commit in head.txt; git_status.txt lists the working tree then).
- regression-037-before.txt: p037 (slow-motion zones), 32 PROBE PASS, 0 FAIL.
- regression-039-before.txt: p039 (blasted props tumble), 65 PROBE PASS, 0 FAIL, 2 NOTRUN (frame time needs a window).
- regression-036-before.txt: p036 does not run: SCRIPT ERROR at p036.gd:44, PushablePropData.blast_shove_speed was
  removed when story 039 replaced the flat shove with blast_throw. p039 replaced it. It stays stale; the story's
  "the probes of stories 036, 037 and 039 pass" is read as p037 and p039.
The other solo regressions (p035r, p042, p040, p043) compare against story 049's final2 suite, which ran on the same
pre-050 code: production/qa/evidence/story-049-shooting-online/regression-0NN-final2.txt.
