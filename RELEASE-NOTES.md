## Better Vitals 2.1.2

- Fix the remaining false health bonus caused by a persisted normal-health value and an incompatible native health base scale.
- Track normal health from the first coherent current-session maximum; distinguish rank progression from same-rank capacity increases. The reported normal 50/50 and boosted 100/100 sequence is explicitly covered by regression tests.
- Ignore a transient current-health read above a stale maximum until the next coherent cap sample.
- Existing radar, loading gate, weapon wheel, stamina, focus, installer and automatic updates remain intact.
- Limitation: an already-active health bonus at session entry cannot be independently identified until a capacity transition is observed. Direct same-rank permanent cap edits cannot always be distinguished from bonuses. Actual game validation pending.
