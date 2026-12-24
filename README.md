## V24 changes

- Adds three camera-distance FIFO lanes: nearby objects (within 110 studs), mid-range objects (110–350 studs), and distant objects (beyond 350 studs).
- Uses a weighted 6:3:1 near/mid/far schedule so nearby scene details are optimized first while distant map content continues to make progress.
- Re-prioritizes queued work when the camera has moved at least 96 studs since the item was queued, avoiding stale priority after moving into a new area.
- Keeps V23 streamed-event coalescing, frame-time-aware worker throttling, the low-allocation startup pass, reversible local visual changes, and historical version files.
- This prioritizes only the optimizer's own work. It cannot change Roblox server streaming, asset downloads, mesh decoding, or engine-side loading stalls.

# Roblox FPS Optimizer

## V23 changes

- Coalesces `DescendantAdded` bursts by parent: one deferred direct-child enumeration per parent per scheduler turn replaces independent queue insertion for every streamed descendant.
- Skips redundant enumeration when a pending ancestor will discover the same subtree, and still queues newly added children under already-tracked parents.
- Fixes the V22 upgrade handoff so the V21 cleanup callback is actually invoked; V23 also explicitly cleans up V22 before starting.
- Retains the V22 low-allocation startup pass, adaptive worker, reversible local-only visual changes, and separate V21/V22 source files.
- This reduces optimizer-side event/queue overhead; it does not speed up Roblox-controlled asset downloads, server streaming, mesh decoding, or shader compilation.

## V22 changes

- Removes synchronous `GetDescendants()` subtree snapshots from the immediate startup pass to avoid repeated large allocations on dense nearby structures.
- Keeps the startup pass bounded to nearby BaseParts; the adaptive incremental worker traverses the rest of Workspace and Lighting.
- Retains streaming-burst throttling, reversible local visual cleanup, compact draggable controls, and V21 as a separate historical source.
- Does not claim to speed up Roblox-controlled asset downloads, server streaming, mesh decoding, or shader compilation.

## V21 changes

- Adds streaming-burst detection: when Roblox inserts many new instances in a short window, the optimizer enters a temporary low-work mode instead of processing the new region aggressively.
- Reduces background work to 3 objects per batch during streaming bursts, and as few as 2 objects when frame time is already very high; yields between batches to prioritize rendering.
- Pauses offscreen/occlusion culling during streaming bursts or heavy frame drops, and sharply reduces culling work under load.
- Turns off raycast occlusion culling by default because repeated visibility raycasts can add CPU overhead on Android. Frustum/distance culling remains available.
- Applies the lowest supported Roblox graphics-quality setting (QualityLevel 1) on startup, in addition to the optimizer's local visual reductions.
- This is a best-effort client-side hitch reduction. It cannot prevent Roblox's own asset download, server streaming, shader compilation, or engine-side map loading stalls.


## V20 changes

- Performs a bounded immediate optimization pass as soon as the script starts: up to 240 nearby BaseParts within 180 studs of the camera, plus supported descendants under those nearby parts.
- Applies terrain and Lighting settings immediately, and performs cheap offscreen/distance checks during the startup pass without running a burst of occlusion raycasts.
- Starts the incremental whole-world traversal afterward, skipping nearby objects already processed. The rest of the map is optimized in the background without requiring the player to walk around.
- Uses a bounded overlap query instead of a synchronous full-map descendant scan to reduce startup freeze risk on large experiences.

## V20 changes

- Performs a bounded immediate optimization pass as soon as the script starts: up to 240 nearby BaseParts within 180 studs of the camera, plus supported descendants under those nearby parts.
- Applies terrain and Lighting settings immediately, then scans the rest of the world incrementally.

## V19 changes

- Adds conservative raycast occlusion culling: an anchored scenery part can be hidden when a solid anchored wall or Terrain blocks the camera-to-center ray.
- Runs the ray test only for candidate parts whose center is on-screen and within the local culling distance; offscreen and distant parts use the cheaper V18 frustum/distance checks.
- Reuses RaycastParams and excludes the local character. Dynamic objects, transparent blockers, and gameplay objects are not treated as valid occluders.
- Reduces the culling batch to 32 parts per 0.45-second interval to limit the added raycast workload on Android.
- Keeps vegetation hiding, reversible local visual cleanup, V18/V17 scan fixes, compact touch controls, and draggable FPS OPEN button.
- Occlusion uses one center ray per eligible part, not full pixel-level visibility. Large or partly exposed objects can be hidden if their center is blocked; disable Clean Visuals / Boost or use Restore to bring local properties back.

Client-side Luau visual optimizer intended for Roblox on Android.

## Current version

- Source: [src/RobloxFPSOptimizerV24.client.lua](src/RobloxFPSOptimizerV24.client.lua)
- Version: **V24 — adaptive camera-distance streaming priority**
- Author: TheMK01
- Target: Android. Third-party executor compatibility is not guaranteed.

## V19 changes

- Adds conservative raycast occlusion culling for anchored static scenery hidden behind solid anchored geometry or Terrain.
- Raycasts only on-screen candidate parts within the local culling distance; transparent and dynamic blockers are ignored, and the local character is excluded.
- Uses a smaller 32-part batch every 0.45 seconds to keep the additional visibility checks bounded.
- Uses a center-ray approximation, not full pixel-level visibility; partly exposed objects may occasionally be hidden if their center is blocked.

## V18 changes

- Hides vegetation-named BaseParts and their descendants (tree, grass, foliage, leaf, bush, plant, flower, fern, palm, etc.) using the local-only `LocalTransparencyModifier`; Terrain decoration is also disabled. It does not delete map instances.
- Adds incremental camera-frustum culling for static scenery: parts fully outside the camera view or beyond the configured local distance are hidden locally and restored when they return to view.
- Skips character models, tools, accessories, and parts in models with prompts/click detectors/seats to reduce the risk of hiding gameplay objects.
- Processes a limited batch of parts per interval and compacts the culling list to avoid retaining removed instances.
- Reuses V17's corrected incremental world scan, live effect/texture cleanup, and animation suppression.

## V17 changes

- Fixes a critical V16 scan bug: Workspace and Lighting are service roots without a Parent, so the previous worker could discard the initial root scan. V17 queues their children directly and traverses the existing world.
- Adds live suppression for newly inserted descendants through Workspace and Lighting descendant events.
- Hides image-based UI assets (ImageLabel / ImageButton) and clears supported ParticleEmitter, Trail, and Beam texture references locally.
- Stops currently playing Animator tracks and repeats the check periodically to catch animations restarted by game scripts.
- Applies cleanup to newly discovered Clouds and Atmosphere instances as well as the initial scene.
- Keeps all changes client-side and best-effort reversible where the relevant property can be restored. No map parts or gameplay instances are destroyed.

## V16 changes

- Disables local render-only effects: particle emitters, trails, beams, smoke, fire, sparkles, post-processing effects, and highlights.
- Hides Decal and Texture instances by setting transparency to 1; it does not delete instances.
- Clears local texture maps from SurfaceAppearance, MeshPart, SpecialMesh, and Sky assets, with original values recorded for restoration.
- Reduces decorative motion by stopping VideoFrame playback, disabling terrain clouds, and setting terrain water waves to zero.
- Removes atmospheric haze, glare, and density locally while preserving the Atmosphere instance.
- Keeps light sources active but disables their shadows, preserving gameplay-relevant lighting cues.
- All changes are local and reversible through Clean Visuals OFF, Boost OFF, or Restore Settings where Roblox permits the original properties to be restored.
- Preserves the V15 adaptive scan worker, circular telemetry, compact touch UI, draggable FPS OPEN button, and V15 cleanup on upgrade.

## V15 changes

- Replaces per-frame table.remove() sample maintenance with fixed-size circular buffers for frame-time and FPS telemetry. This avoids repeatedly shifting arrays during long sessions.
- Makes incremental scanning frame-load-aware: smaller batches and shorter CPU budgets are used when frame time rises, and scanning pauses briefly when frame time reaches the configured high-load threshold.
- Keeps the V14 draggable FPS OPEN control, compact touch UI, Boost / Auto / Graphics Mode / Clean Visuals controls, and reversible Restore behavior.
- Keeps the V14 smart visual classification and avoids destroying map geometry or gameplay instances.
- Uses a V15-specific GUI and cleanup key, and calls the V14 cleanup routine when upgrading so the previous panel and connections are removed.

## V14 changes

- Makes the floating **FPS OPEN** reopen button draggable by touch or mouse. It stays within the visible screen bounds and can be moved away from important game controls.
- Prevents a drag gesture from being treated as a tap, so moving the floating button does not accidentally reopen the panel.
- Adds a Smart Cleaner classification for local point, spot, and surface lights: it disables only their shadow casting while Clean Visuals is enabled, preserving the lights themselves and their gameplay signaling.
- Restores each light's original shadow setting when Clean Visuals is switched off or Restore is used. No instances are destroyed.

## V13 changes

- Redesigns the touch panel into a shorter, narrower layout with combined metric rows and smaller spacing.
- Adds a hide control in the panel header. Hiding the panel does not stop the optimizer or its background work.
- Leaves a small **FPS OPEN** floating button on screen while hidden; tapping it restores the full panel.
- Keeps the compact controls for Boost, Auto, Graphics Mode, Clean Visuals, and Restore.

## V12 changes

- Adds a **CLEAN VISUALS** switch that aggressively hides cosmetic clutter locally: particles, trails, beams, smoke, fire, sparkles, post-processing effects, decals, and textures.
- Cosmetic changes are reversible: the script records original properties and restores them when cleaning is switched off or Restore is pressed.
- Does not destroy map parts, terrain, character parts, tools, prompts, scripts, or gameplay objects. This avoids breaking game mechanics and other players.
- Replaces the full `Workspace:GetDescendants()` snapshot with incremental tree traversal using `GetChildren()`.
- Processes a bounded number of objects per batch and yields between batches to reduce scan-related frame spikes.
- Queues newly added Workspace and Lighting descendants rather than processing them immediately in the event callback.
- Avoids rescanning all Lighting descendants every time graphics mode changes.
- Reapplies changed graphics tiers through the background worker rather than a large synchronous loop.
- Adds rolling average FPS, average frame time, and P95 frame time telemetry.
- Keeps memory and network ping readings where Roblox exposes the relevant statistics.
- Adds queue depth and scanned-object counters to help diagnose optimization progress.
- Keeps EXTREME / BALANCED / QUALITY modes, adaptive mode, shadows, particles, post effects, materials, textures, terrain settings, and local graphics-quality adjustment.
- Adds a dedicated restore button and cleanup of connections, GUI, local visual properties, and graphics quality.
- Makes the panel scale for narrower screens and limits dragging to the title area to avoid interfering with touch controls.
- Adds a dedicated Clean Visuals toggle to switch cosmetic cleanup on and off without disabling the whole optimizer.

## Run with Delta

Raw source:

```text
https://raw.githubusercontent.com/TheMK01/Roblox-FPS-Optimizer/main/src/RobloxFPSOptimizerV24.client.lua
```

Load command:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/TheMK01/Roblox-FPS-Optimizer/main/src/RobloxFPSOptimizerV24.client.lua"))()
```

Run only in experiences where custom client scripts are permitted.

## Metrics

- **FPS / AVG FPS:** client frame rate and rolling average.
- **FRAME / AVG:** most recent RenderStepped delta and rolling average frame time.
- **P95 FRAME:** 95th-percentile frame time over the recent sample window; useful for spotting intermittent stutter.
- **MEMORY:** value returned by Roblox's total-memory statistic when supported.
- **PING:** server Data Ping statistic when supported.
- **QUEUE / SCANNED:** incremental traversal progress, not a benchmark of rendering performance.

Statistics can be unavailable or behave differently across Roblox versions and executors. P95 is a client-side sample statistic, not a guarantee of hitch-free gameplay.

## Limitations and expectations

This is a client-side visual optimizer. It cannot overclock the Android CPU/GPU, cool the device, fix server-side lag, improve network routing, or guarantee a specific FPS. Reducing visual effects may help on some experiences, but the actual gain depends on the game's content, device, thermal state, Roblox graphics settings, and current bottleneck.

V24 prioritizes optimizer work by camera distance and re-prioritizes queued items after movement. V23 coalesces streamed-descendant events by parent to reduce event-storm queue pressure and repairs the V21 cleanup handoff. V22 removes expensive descendant snapshots from its synchronous startup pass and defers full traversal to the adaptive worker. V20 immediately applies optimization to nearby scenery and then scans the remaining world in the background. V19 adds conservative raycast occlusion checks for static scenery behind solid geometry. V18 adds local vegetation hiding and camera-frustum culling for offscreen scenery. V17 fixed initial scene traversal and added repeated cleanup for restarted skeletal animations, image-based UI, and textures on supported effects. V16 introduced the first broad reversible visual-effect and texture cleaner. It hides textures and clears supported texture maps, disables cosmetic effects, and reduces decorative motion. V15 retains the V14 compact panel and draggable reopen control, circular telemetry buffers, and frame-load-aware scanning. These changes reduce optimizer overhead; they cannot guarantee higher game FPS. Smart Cleaner only changes local light-shadow settings reversibly; it does not delete objects or disable the lights. V13 keeps the V12 scan limits and reduces panel footprint; hiding the panel only hides the UI and does not stop optimization. V12 reduces the amount of work performed in one scan batch; it does not make a large world scan free. The traversal still consumes CPU and memory over time. The worker yields between batches, and newly added objects are queued.

Some Roblox properties, statistics, and graphics-quality APIs may be unavailable, restricted, or changed by Roblox or the executor. Protected property access improves resilience but does not guarantee Delta compatibility. V24 has not been tested on a physical Android device or verified in Delta.

Cleaning visuals hides cosmetic effects and clears supported texture references locally; it does not permanently delete game content from Roblox servers. Some games may recreate effects or textures, use custom rendering, or depend on visual effects to communicate gameplay state. V17 also stops active skeletal animation tracks on discovered Animators; this can suppress character movement, combat, emote, and other gameplay animations. A stopped track cannot always be resumed by restoring properties; the game may need to play it again. V17 stops playing skeletal animation tracks on discovered Animators. This can also remove character locomotion, combat, emote, and other gameplay animations; use Restore Settings or turn Clean Visuals off to attempt restoration, although a stopped animation may need the game to play it again. The optimizer deliberately does not destroy map geometry or gameplay-critical instances. Use **CLEAN VISUALS: OFF**, **BOOST: OFF**, or **RESTORE VISUAL SETTINGS** to attempt to restore values captured before modification. Roblox or the game may independently change properties while the optimizer is running, so restoration is best-effort. Offscreen culling only hides scenery outside the camera frustum; it does not perform full occlusion culling behind walls. It does not accelerate server/network map streaming or force the game to load map data faster. Map streaming and asset delivery remain controlled by Roblox and the experience.

## Safety

Delta is an unofficial third-party executor. Use it at your own risk and consider Roblox's rules and account-policy implications. This project does not provide anti-cheat bypasses or server-side exploits.


## Standalone Map Teleporter V1

A separate client-side Luau utility for experiences that expose map spawn points.

- Scans Workspace for SpawnLocation objects and parts with recognizable spawn/teleport names.
- Shows discovered destinations in a compact, touch-friendly GUI.
- Tap a destination to request local character movement; use Rescan after streamed content appears.
- The panel can be hidden and reopened, and dragged by its title bar.
- This is a separate utility; it does not modify or replace the FPS Optimizer.

### Run with Delta

Raw source:

```text
https://raw.githubusercontent.com/TheMK01/Roblox-FPS-Optimizer/main/scripts/MapTeleporter.client.lua
```

Load command:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/TheMK01/Roblox-FPS-Optimizer/main/scripts/MapTeleporter.client.lua"))()
```

### Limitations

This script only discovers recognizable spawn points in the current client's Workspace. Games may use custom map systems, hide spawn locations, or stream maps in later; use Rescan after the map loads. It cannot reliably infer every map from arbitrary geometry. Character CFrame changes are client-side and may be rejected or corrected by the server. Moving between different Roblox PlaceIds or servers requires the experience's supported server-side TeleportService flow; this script does not bypass that restriction. Use only where custom client scripts are permitted.
