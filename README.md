# Roblox FPS Optimizer

Client-side Luau visual optimizer intended for Roblox on Android.

## Current version

- Source: [src/RobloxFPSOptimizer.client.lua](src/RobloxFPSOptimizer.client.lua)
- Version: **V14 — compact Android / Delta-oriented client-side optimizer**
- Author: TheMK01
- Target: Android. Third-party executor compatibility is not guaranteed.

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
https://raw.githubusercontent.com/TheMK01/Roblox-FPS-Optimizer/main/src/RobloxFPSOptimizer.client.lua
```

Load command:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/TheMK01/Roblox-FPS-Optimizer/main/src/RobloxFPSOptimizer.client.lua"))()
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

V14 keeps the compact V13 panel and adds a draggable reopen control. Smart Cleaner only changes local light-shadow settings reversibly; it does not delete objects or disable the lights. V13 keeps the V12 scan limits and reduces panel footprint; hiding the panel only hides the UI and does not stop optimization. V12 reduces the amount of work performed in one scan batch; it does not make a large world scan free. The traversal still consumes CPU and memory over time. The worker yields between batches, and newly added objects are queued.

Some Roblox properties, statistics, and graphics-quality APIs may be unavailable, restricted, or changed by Roblox or the executor. Protected property access improves resilience but does not guarantee Delta compatibility. This version has not been represented as device-tested.

Cleaning visuals hides cosmetic effects and textures locally; it does not permanently delete game content from Roblox servers. The optimizer deliberately does not destroy map geometry or gameplay-critical instances. Use **CLEAN VISUALS: OFF**, **BOOST: OFF**, or **RESTORE VISUAL SETTINGS** to attempt to restore values captured before modification. Roblox or the game may independently change properties while the optimizer is running, so restoration is best-effort.

## Safety

Delta is an unofficial third-party executor. Use it at your own risk and consider Roblox's rules and account-policy implications. This project does not provide anti-cheat bypasses or server-side exploits.
