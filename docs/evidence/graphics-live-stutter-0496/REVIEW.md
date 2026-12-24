# Independent review: live stutter laboratory (not production acceptance)

Scope: base `9a60f9b`, unchanged shipping application. This laboratory tests two hypotheses in a separate Android package. Neither is a measured POCO improvement until a controlled hardware comparison is returned.

## What the owner's report establishes

The source available for this review is a Markdown summary of one POCO F6 trip, not the originating per-frame HTML. Café approach plus indoor phases: 89/212 intervals >50 ms (41.98%), versus 16/522 (3.07%) in the remaining measured route outside warm-up. Removing the single longest indoor interval leaves only ~21 FPS. Reaching 30 FPS inside would require roughly 15.6 ms less **mean wall time** per frame. The 200.217 ms visual-create span sits inside 205.368 ms visual work in the 244.352 ms monitor frame: do **not** add these spans. The 4.704M vs 4.682M café/square shadow primitive medians are geometry counts, not the time spent on shadows. Async GPU timing, missing thermals and one trip prevent a thermal or per-frame GPU causal conclusion.

## Review findings

- Identified missing existing-visual refresh instrumentation and a synchronous create that the existing frame budget cannot preempt. The NPC candidate prefetches existing imported far-rig resources ahead of demand, but cannot guarantee any upper bound for main-thread instantiation, skin binding, clothing or registration. Foreground calls must still produce the real identity and outfit; no workload may be erased to win this test.
- Café façade/cutaway is **not** an opaque box. A blanket 'hide exterior when indoors' would erase potential window/door, reflection, shadow and camera-turn contributions. The candidate's allowed target is a restricted set of originally shadow-disabled, opaque, static primitive MultiMeshes with individually bounded transforms; only out-of-frustum suffixes may be shortened. Changes to sources of light/glass/transparency/reflections are diagnostic ablations, not optimizations. No eligible active target means not available, not zero cost.
- Initial review required fail-closed source provenance, an effective world environment and secondary-camera/indirect checks, frozen gallery refresh after each manual camera move, exact A/candidate/restored view comparisons, explicit inactive-candidate reporting, plus actual selected/visible resident checks. Native raw image hashes must be distinguished from JPEG previews and a short sampled turn sequence from continuous physical video.
- Same serialized fixture/seed does not imply the same live world at every rendered frame. The simulation runs normally; invalid/camera- or population-mismatched phase pairs, missing thermal measurements and first-process vs warm data must remain distinguishable. Candidate setup/restore may not disappear from route overhead or be labelled an approach improvement if active only indoors.

## Evidence boundary

Before the temporary executor reset the reviewer ran Godot 4.7.2 headless on the actual main-scene route (176 resident identities, café input/enter/exit, and save) and the isolated A/B rig probe for one real resident; the staging test suite passed 2/2. The B probe completed four resource requests with a peak of two in flight. These are previous-tree functional checks, **not proofs for the reconstructed artifact** nor statistically valid speed measurements. The earlier independent four-route matrix did not finish before the reset. See final checks below for the tree eligible for delivery.
