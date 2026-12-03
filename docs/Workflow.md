# Workflow

## Repo
- GitHub `TripsGitHub/Tidebound`, branch `feature/volcano`, PR #17 open (don't merge unless asked). PR #18 (sound) is merged into it.
- Several sessions push to the same branch: `git pull --rebase origin feature/volcano` before every push.
- Commit, push, then pull on the PC so Rojo syncs the change into Studio.

## PC
- Repo folder `C:\Users\Miles\Desktop\Tidebound`. Never touch the untracked `aftman.toml` or `assets/models/Models.rbxm`; never `git clean`.
- `rojo serve` (Rojo 7.7.1 via aftman) runs hidden on port 34872. Leave it running. After Studio restarts, click Connect on the Rojo popup.
- Opening Studio by app name can start the Roblox Studio installer, which updates Studio and closes the open window. Switch to the open Studio window instead.
- Obsidian vault: `C:\Users\Miles\Desktop\vault\tidebound\tidebound`. Its `Tidebound` folder is a junction to the repo's `docs` folder, so these notes are the same files git tracks.

## Studio
- Command bar at the bottom. A "Dangerous Command Detected" popup appears for these commands: click Continue.
- The command bar caches required modules for the session. After Rojo syncs a change or after importing meshes, clone the folder first (`local S = game.ReplicatedStorage.Shared:Clone() S.Parent = game.ReplicatedStorage ... S:Destroy()`) and require from the clone, or the old code and old mesh list are used (relics showed as the old block models until this was done).
- Rebake the map (edit mode, about 172 seconds). Needed whenever `WorldBake.VERSION` changes:
  `local s = game.ServerScriptService.Server:Clone() s.Parent = game.ServerStorage require(s.WorldBake).bakeInStudio() s:Destroy()`
  Output ends with "[WorldBake] baked version N".
- Bake extras (minimap land and sea-floor dressing, about 30 seconds, edit mode; rebakes make them by themselves). Run after a rebake that predates them, then save the place:
  `local s = game.ServerScriptService.Server:Clone() s.Parent = game.ServerStorage require(s.WorldBake).bakeExtras() s:Destroy()`
  Output ends with "[WorldBake] extras made in Ns".
- Streaming must be on in the place (edit mode command bar, then save): `workspace.StreamingEnabled = true workspace.StreamingTargetRadius = 2048 workspace.StreamingMinRadius = 128 workspace.StreamingIntegrityMode = Enum.StreamingIntegrityMode.MinimumRadiusPause`. Check in Play: `print(workspace.StreamingEnabled, workspace:GetAttribute("BuildTimes"))`.
- Crack audit: same clone, then `require(s.WorldSettle).cracks(2600, 16, 4)`.
- Publish: Alt+P. Output shows "Published new changes in Tidebound to Roblox". The current version was v150 on 2026-12-01.
- Publish without screen control: save the place (Studio MCP `save_place`, Edit mode, not during Play), then run `powershell -ExecutionPolicy Bypass -File scripts\publish.ps1`. It downloads the latest saved version through Open Cloud asset delivery and publishes it (Place Publishing API). `-Version N` picks a saved version; `-File x.rbxl` publishes a local file. IDs: universe 10779129453, place 110797383162916.
- The publish key is an Open Cloud API key owned by Miles, stored in `%USERPROFILE%\.roblox-api-key` (outside the repo, never commit it) or the `ROBLOX_API_KEY` env var. Permissions: universe-places write and legacy-asset manage, experience Tidebound.
- Play test: F5, then Play on the title screen; Shift+F5 stops.
- Give yourself items in Play (client command bar): `require(game.ReplicatedStorage.Shared.Remotes).AdminRun:FireServer('give <id> <n>')`. Chat commands are in [[Admin]].
- Saving in Studio needs Game Settings > Security > Enable Studio Access to API Services.

## Codex
- Codex CLI 0.172 and the `codex@openai-codex` Claude Code plugin are installed and signed in (ChatGPT login) on the PC.
- Send a job from a Claude Code session started on the PC (Code tab, Tidebound folder, not Auto mode): `/codex:rescue --wait <job>`. Remote Control sessions run in Auto mode, which refuses to send code to Codex.
- Jobs must be small and name the files. One whole-branch review used half the Codex usage limit.
- Reasoning: `model_reasoning_effort = "low"` in `C:\Users\Miles\.codex\config.toml`; medium only for bugs that can't be explained.
- Check what Codex pushed (`git show --stat HEAD`) before publishing.

## Token rules (CLAUDE.md)
Read [[Home]] and [[HANDOFF]], use [[CODEMAP]] to find files, grep for symbols and read only nearby lines, tuning lives in `src/shared/Config.lua`, don't re-read edited files, short replies. Syntax check before committing (balanced brackets and `end`s).
