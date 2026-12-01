# Workflow

## Repo
- GitHub `TripsGitHub/Tidebound`, branch `feature/volcano`, PR #17 open (don't merge unless asked).
- Several sessions push: always `git pull --rebase` before pushing.
- Commit, push, then pull on the PC so Rojo syncs to Studio.

## PC
- Folder `C:\Users\Miles\Desktop\Tidebound`.
- Never touch the untracked `aftman.toml` or `assets/models/Models.rbxm`. Never `git clean`.
- `rojo serve` runs hidden (aftman rojo 7.7). Leave it alone. If Studio restarts, click Connect on the Rojo popup.
- Opening "Roblox Studio" by name can launch the installer (updates Studio and closes the open window). Prefer switching to the already-open Studio window.

## Studio
- Command bar: bottom of the window. Dangerous Command popup: click Continue.
- Rebake (edit mode, about 3 minutes, needed whenever WorldBake.VERSION changes):
  `local s = game.ServerScriptService.Server:Clone() s.Parent = game.ServerStorage require(s.WorldBake).bakeInStudio() s:Destroy()`
- Crack audit: same clone, then `require(s.WorldSettle).cracks(2600, 16, 4)`.
- Publish: Alt+P. Output shows "Published new changes".
- Play test: F5, Play button on the title screen, Shift+F5 to stop.
- Test helpers in Play (client command bar): `require(game.ReplicatedStorage.Shared.Remotes).AdminRun:FireServer('give id n')`.

## Codex
- Codex CLI 0.172 and the `codex@openai-codex` Claude Code plugin are installed and signed in on the PC.
- Hand jobs over with `/codex:rescue --wait <job>` from a Claude Code session on the PC (not Auto mode: Auto refuses to send code to Codex).
- Small, file-specific jobs, `model_reasoning_effort = "low"`. One whole-branch review used half the Codex limit.
- Check what Codex pushed before publishing.

## Token rules (CLAUDE.md)
Read [[CODEMAP]] first, grep for symbols, read only nearby lines, tuning lives in `src/shared/Config.lua`, no re-reading edited files, short replies.
