# Tidebound vault

Original Roblox survival game: islands, tribes, caves, bosses, PvP. This vault is the shared memory for every Claude or Codex session. Every number here was read from the code on 2026-12-01; if code and vault disagree, the code wins and the note must be fixed.

## Start here
- [[Owner preferences]]: how Miles wants things done
- [[Workflow]]: git, Rojo, Studio, rebake, publish, Codex
- [[HANDOFF]]: the current state on one page
- [[Open issues]]: what's pending or unconfirmed
- [[History]]: what changed, newest first
- [[CODEMAP]]: one line per source file (regenerate with `python3 docs/make_codemap.py`)

## Systems
- [[Items and tiers]]: tiers, tool and armour numbers, bags
- [[Combat and PvP]]
- [[Survival]]: hunger, healing, air, death, respawn
- [[Progression]]: levels, XP, Shells, rewards
- [[Quests and guide]]
- [[Rewards]]: daily claim track and active playtime rewards
- [[Crafting, smelting and farming]]
- [[Building and gates]]
- [[Tribes and totems]]
- [[Inventory and hotbar]]
- [[Animals and bosses]]
- [[World and terrain]]
- [[World events]]
- [[Traders and shop]]
- [[Vehicles]]
- [[Saving]]
- [[Admin]]
- [[Audio]]
- [[Mobile]]
- [[Map]]: corner map, big map, pings and notes
- [[Animation]]: code-driven player animation, pose preview, the review
- [[Models]]: Blender sets, how meshes build, the model review
- [[Performance]]: loading time, streaming, bake extras, what is still heavy

## Keeping the vault current (every session, every change)
1. Change code.
2. Update the system note it touches with the new numbers, file names and rules.
3. Add one dated line to [[History]].
4. Move anything finished out of [[Open issues]]; add anything new.
5. Regenerate [[CODEMAP]] if files were added or removed.
Short and exact: facts, numbers, files. No emojis.
