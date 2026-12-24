# Roblox FPS Optimizer

Client-side Luau performance-tuning script intended for Roblox on Android.

## Current version

- Source: src/RobloxFPSOptimizer.client.lua
- Version: V8 — Android Extreme Engine
- Target: Android; Delta executor compatibility is not guaranteed.

## Features

- FPS, average FPS, frame-time, memory, and ping display where supported.
- Adaptive graphics tiers based on measured average FPS.
- Batched Workspace descendant scanning.
- Optional reduction of client-side shadows, particles, trails, beams, and post effects.
- On-screen boost, automatic-mode, and manual-tier controls.
- Attempts to restore modified visual properties during disable/cleanup.

## Installation

1. Open src/RobloxFPSOptimizer.client.lua.
2. Copy the script contents.
3. Run it only in an experience where custom client scripts are permitted.
4. Check the in-game panel and console for errors.

## Limitations

This is a client-side visual optimizer. It cannot directly improve server performance, fix network routing, control Android CPU/GPU clocks or device temperature, or guarantee a particular FPS. Some Roblox statistics and graphics-quality APIs may be unavailable or change over time.

## Known issues in this V8 source

- The manual mode button is positioned at the panel's lower edge and may be clipped.
- Some GUI event connections are not registered with the cleanup connection manager.
- PowerSaver is reserved but has no implemented behavior.
- Re-enabling boost does not immediately reapply every previously changed setting until scanning runs.

This repository preserves the submitted V8 source as-is. These issues can be addressed in a subsequent maintenance version.

## Safety

Delta is an unofficial third-party executor. Use it at your own risk and consider its security and account-policy implications. Do not use scripts to bypass anti-cheat or interfere with other users.
