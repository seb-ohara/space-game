# Combat performance audit

## Finding

Before the fixes, **ship/asteroid collision checks were the primary bottleneck**, with **projectile/asteroid checks** next when missed shots accumulated. Obstacle avoidance scanned the same asteroid list again per enemy. Rendering was a secondary cost and mattered more with complex hulls. Shield flashes were not required to reproduce the slowdown.

## Implemented and measured

- Ship contacts, enemy obstacle avoidance, projectile sweeps and NPC spawn clearance now query the same [local asteroid index](scripts/asteroid_index.gd). The exact intersection tests, asteroid order, and collision passes are unchanged. A push that moves a ship refreshes the candidates for the rest of the current pass. The index rebuilds after a system change or floating-origin rebase; each caller still checks whether the rock is depleted. Enemy pairs also reject distant ships before the exact hull-radius math.
- Enemies now use the cached tiled-hull mesh path. Copies in a single spawn batch share the hull mesh and prebuilt relief texture, but keep individual lighting materials. Graphics quality and weapon behavior were not reduced.

| Scenario | Before mean FPS | After mean FPS | Before p95 | After p95 |
|---|---:|---:|---:|---:|
| Four modular enemies firing | 49.7 | 135.6 | 29.4 ms | 13.2 ms |
| Eight modular enemies firing (two samples) | 18.2–18.9 | 152.0–153.1 | 84.2–87.1 ms | 9.4–9.5 ms |
| Eight starter enemies firing (player taking hits) | 21.6–22.5 | 125.8 | 51.2–52.0 ms | 11.7 ms |
| Four 225-panel enemies firing | 62.5 | 258.7 | 19.6 ms | 7.8 ms |

Window sizes matched within each comparison: 2940×1846 for modular/starter, 1920×1080 for tiles. On the eight-ship modular benchmark the simulation sustained 1×, and p95 was below the 16.7 ms 60 FPS budget. In the tiled test, draw calls dropped from roughly 1,212 to 533. These are short, uncapped, machine-specific samples, not an FPS guarantee for other saves or systems.

Automated coverage includes [asteroid query and combat parity](tests/asteroid_index_test.gd) (cell boundaries, collision push order, diagonal steering, depletion, first hit and origin shifts, and shared relief isolation), plus the existing asteroid generation, game systems, combat controllers, debug flight, simulation flight, fleet navigation and ship registry suites.

## Reproduction

```sh
godot --path . --script res://tests/combat_performance_benchmark.gd -- modular \
  idle four-no-fire four-live eight-live eight-no-contacts eight-no-avoidance \
  eight-no-shot-rock-tests eight-no-enemy-draw eight-live
```

Apple M4 MacBook Air, Godot 4.7.2, GL Compatibility, uncapped, High graphics, 1× simulation. The rows below reported a 2940×1846 window. Each row builds a fresh 100-system galaxy (seed 7419), with 1,574 asteroids loaded in the starting system, then samples for three seconds after 1.5 seconds of warm-up. The pilot is stationary and topped up to prevent respawns; enemies use the normal debug-spawn, steering and firing code. `modular` uses a seeded 30-part raider for every enemy. Four no-fire leaves ships hostile and moving but prevents them from firing. Headless mode runs the CPU instrumentation but does not measure real rendering performance.

| Test | Mean FPS | p95 frame time | Physics CPU ms/frame | Contact CPU ms/frame | Steering CPU ms/frame | Projectile vs. asteroid CPU ms/frame |
|---|---:|---:|---:|---:|---:|---:|
| Idle, no enemies | 233.4 | 7.0 ms | 0.24 | 0.22 | 0.00 | 0.00 |
| Four enemies, no fire | 76.1 | 17.5 ms | 4.49 | 3.29 | 1.10 | 0.00 |
| Four enemies, firing | 49.7 | 29.4 ms | 10.05 | 4.99 | 1.66 | 3.20 |
| Eight enemies, firing | 18.9 | 84.2 ms | 40.96 | 22.79 | 7.73 | 9.92 |
| Eight, skip ship contacts | 61.2 | 24.2 ms | 6.01 | 0.00 | 2.57 | 3.23 |
| Eight, skip obstacle avoidance | 25.7 | 51.5 ms | 25.22 | 17.03 | 0.00 | 7.72 |
| Eight, skip projectile/asteroid checks | 31.6 | 34.7 ms | 19.20 | 14.06 | 4.80 | 0.00 |
| Eight, hide enemy visuals | 25.8 | 67.5 ms | 30.32 | 16.91 | 5.70 | 7.31 |
| Eight enemies, firing (repeat) | 18.2 | 87.1 ms | 42.45 | 23.65 | 7.98 | 10.28 |

Lower p95 is better; 60 FPS leaves 16.7 ms per frame. CPU subsystem columns are included in physics, not additive on top. A slow render frame can contain multiple physics ticks; the first eight-enemy baseline averaged about **7.3 ms/tick** in contacts, **3.2 ms/tick** testing shots against rocks, and **2.5 ms/tick** in steering. Ablations are diagnostic only and can change motion, projectile lifetime and visibility; their FPS gains should not be summed or treated as promised results.

A separate run reported **15.5 FPS** with eight modular enemies firing and **33.2 FPS** without the projectile/asteroid scan at the same reported 1920×1080 window size. The modular fixture fired but didn't register player hits during the measured samples; it averaged about 14–15 shots in flight in the eight-ship baseline. As a hit-heavy comparison, eight starter-preset enemies scored 27–29 player hits per sample and averaged fewer than one live projectile per frame; they ran at 21.6–22.5 FPS, with contact checks still dominant. Four starter enemies ran at about 66 FPS with fire versus 67 FPS without. These fixtures reproduce the symptom range, not the exact encounter or ship designs reported by the player.

## Original diagnosis and recommendations

1. **Contact resolution scans the whole asteroid list three times per physics tick.** [`_resolve_ship_collisions`](scripts/game.gd#L3683) checks every active enemy against every non-depleted asteroid inside those passes, regardless of visibility or proximity. Eight enemies and 1,574 rocks mean up to **37,776 enemy–rock broad-phase tests per tick**, before player and ship-pair tests. Index rock bounds in a spatial grid when the local system loads; query nearby candidates for each ship during the passes. Keep the existing exact contact math and ensure candidates remain correct as ships are pushed. Add a conservative radius rejection before the exact enemy–enemy ellipse math.
2. **Every live projectile scans the same list every tick.** [`combat_controller.gd`](scripts/combat_controller.gd#L127) calls [`asteroid_hit`](scripts/projectile_geometry.gd#L52) before resolving ship hits. About 15 live shots imply about **24,000 rock candidate checks per tick**. Reuse the grid to query swept projectile bounds before doing exact intersections. Preserve first-hit ordering between rocks and ships. Add an inexpensive ship-level bounds rejection before detailed unshielded player hull checks if profiling complex player ships shows a need.
3. **Enemy steering does another full scan.** [`_enemy_steering`](scripts/game.gd#L3149) only cares about a short corridor ahead but scans all rocks for each moving NPC. Query corridor candidates from the same grid. Handle large rocks, depleted rocks and world-origin rebases explicitly in all three callers.
4. **Rendering is worth optimizing after the simulation scans.** In a separate 1920×1080 test, four enemies made of 225 hull panels each ran at 62.5 FPS with about 1,212 draw calls and 110 FPS with enemy visuals hidden (about 540 draws), leaving simulation and firing on. [`_draw_enemy_hull`](scripts/game.gd#L4730) draws modules individually, while the [player hull](scripts/game.gd#L4774) and [parked fleet](scripts/game.gd#L1782) already use cached tiled meshes. Reuse that mesh path for enemies, then profile engine lights and relief shaders individually before simplifying them. Enemy shield glow can invalidate an enemy's hull draw commands; the player's glow already uses shader uniforms. The main benchmark did not shoot back, so it does not quantify sustained enemy shield hits.

Spawn setup is separate from the sustained drop: about 22 ms total for four modular raiders and 40 ms for eight in the primary run; the separate 225-panel fixture took about 87 ms to spawn four. For mass spawning, reusing same-design relief and hull assets is worth profiling separately.

For future regression checks, rerun both modular and starter scenarios at the same resolution, compare p95 plus physics CPU per tick, and check contact, steering and first-hit parity near grid boundaries, after asteroid depletion, and after origin rebases. Use 16.7 ms p95 as the 60 FPS target in the dense combat fixture.
