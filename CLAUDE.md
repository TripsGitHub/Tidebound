# Working on Tidebound (read before anything else)

Token budget matters more than thoroughness. Follow these rules:

1. Start with `docs/CODEMAP.md` to find the right file. Do not read whole files or sweep the codebase; `grep -n` for the symbol, then read only the lines around it.
2. Tuning lives in `src/shared/Config.lua`. Most balance requests are a one-line change there.
3. No subagents (except handing coding jobs to Codex, rule 7), no deep research, no screenshots unless a change can only be checked visually. Prefer command-bar prints in Studio over screenshots.
4. Make the edit, run the syntax check, commit, push. Do not re-read files you just edited.
5. Keep replies short. The owner tests in Studio himself.
6. Never use emojis in game text or UI. Never copy Island Tribes assets.
7. Coding jobs go to Codex through the installed plugin (`/codex:rescue`), small and file-specific, low reasoning. `docs/` is an Obsidian vault and the shared memory: read `docs/Home.md` and `docs/HANDOFF.md` at the start of a session, and after every change update the system note it touches and add a line to `docs/History.md`.
