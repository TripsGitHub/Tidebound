# Regenerates docs/CODEMAP.md from each Lua file's opening comment.
import os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(root)
out = ["# Tidebound code map", "", "Read this first. One line per file, from each file's opening comment, so you can go straight to the right file instead of reading the codebase. Regenerate with `python3 docs/make_codemap.py` after adding files.", ""]
for d in ["src/shared", "src/server", "src/client"]:
    out.append(f"## {d}")
    for f in sorted(os.listdir(d)):
        if not f.endswith(".lua"):
            continue
        lines = open(os.path.join(d, f), encoding="utf-8").read().split("\n")
        desc = ""
        for l in lines[:12]:
            l = l.strip()
            if l.startswith("--!"):
                continue
            if l.startswith("--"):
                desc += " " + l[2:].strip()
                if len(desc) > 160:
                    break
            elif desc:
                break
        out.append(f"- `{f}` ({len(lines)} lines): {desc.strip()[:200]}")
    out.append("")
out += ["## Key facts",
        "- Tuning numbers: `src/shared/Config.lua` (combat, progression, ranges, cooldowns).",
        "- Items, tools, armour: `src/shared/Items.lua`; recipes: `Recipes.lua`; gatherable nodes and drops: `Nodes.lua`.",
        "- Map terrain is baked: bump `WorldBake.VERSION` after terrain code changes and rebake in Studio.",
        "- Workflow: push to `feature/volcano`, pull on the PC, Rojo syncs into Studio, Alt+P publishes."]
open("docs/CODEMAP.md", "w", encoding="utf-8").write("\n".join(out) + "\n")
