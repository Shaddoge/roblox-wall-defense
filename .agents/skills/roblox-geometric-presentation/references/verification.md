# Geometric presentation verification

Select checks relevant to the task; do not claim unrun checks passed.

- UI: inspect actual viewport sizes, touch hit targets, safe areas, input mode changes, aspect ratio, contrast, clipping and legibility. Ensure progress remains understandable and geometry does not intercept world input.
- State: distinguish ready, charging, active, missed/rejected and reset states if applicable. Preserve the actual gameplay eligibility rules.
- VFX: local action feedback should not wait unnecessarily for a round trip. Confirm remote players see appropriate successful outcomes. Simulate latency; a confirmation must not replay an already predicted one-shot. A rejected prediction must remove invalid persistent visuals. Effects must not imply success for an unsuccessful attempt.
- Physics: confirm decorative parts do not alter collision, mass, touch or spatial-query behavior. Keep simulation state and visual interpolation separate.
- Cleanup: repeat activation, elimination, respawn, ball reset and session exit. Check for lingering instances, event connections, trails, tweens or sounds.
- Performance: test repeated overlapping effects with the intended player count. Check actual mobile hardware when possible; Studio device emulation alone cannot establish hardware performance.
- Repository: run its required lint, format, build and appropriate test commands. Report exactly what was run and what still needs Studio or human playtesting.
