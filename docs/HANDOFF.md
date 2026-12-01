# Handoff: where Tidebound stands (read after CLAUDE.md)

## Owner (Miles) preferences
- Wants things done, not explained. Short replies, no emojis anywhere.
- Publish every update so he can test on his phone.
- Check generated builds actually look right before saying done.
- Admin commands are creator-only. Never copy Island Tribes assets.
- If a window blocks Studio on his PC, close it yourself.

## Repo and machine
- Branch `feature/volcano` (PR #17, do not merge unless asked). Other sessions push too: `git pull --rebase` before pushing.
- PC folder `C:\Users\Miles\Desktop\Tidebound`. Never touch the untracked `aftman.toml` or `assets/models/Models.rbxm`, never `git clean`.
- `rojo serve` is running for Studio; leave it alone. Studio syncs from it.

## Codex
- Codex CLI and the `codex@openai-codex` plugin are installed and signed in.
- Hand coding jobs to Codex with `/codex:rescue --wait <job>`. Keep each job small and name the files (see CODEMAP). Never send "review everything" jobs: one 13-commit review used half the Codex limit.
- `model_reasoning_effort = "low"` by default; medium only for bugs that can't be explained.
- Check what Codex pushed (`git show --stat HEAD`) before publishing.

## Studio steps
- Rebake the map (edit mode, command bar, about 3 minutes):
  `local s = game.ServerScriptService.Server:Clone() s.Parent = game.ServerStorage require(s.WorldBake).bakeInStudio() s:Destroy()`
- Publish: Alt+P; Output shows "Published new changes".
- Crack audit: same clone, then `require(s.WorldSettle).cracks(2600, 16, 4)`.

## Pending now
1. Rebake (bake version 15, deeper crack fill) and publish. Unpublished so far: instant gate toggle, click-hit snap fix, all of round 6 (levels, PvP balance, combat gear loss, totems, soul cooldown, hotbar, pickup, drops, mobile drag), the totem fix and Codex's fix commit.
2. Playtest those in Play; if cracks remain after the rebake, get their spots with /where and fix them.
