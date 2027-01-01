#!/usr/bin/env python3
"""Run from the repo root: python apply_dev_emp.py
Adds the Stormburst Bomb to the F8 dev console. All-or-nothing, safe to run twice."""
import sys
from pathlib import Path

CLI = Path("src/client/ui/DevToolsConsoleClient.luau")
SRV = Path("src/server/survival/SurvivalBootstrap.luau")
THR = Path("src/server/survival/ThrowableService.luau")

if b"ShockBomb" not in THR.read_bytes():
    sys.exit("STOP: run apply_throwables.py first.")

out = {}

cli = CLI.read_bytes().decode("utf-8")
if "ShockBomb" not in cli:
    nl = "\r\n" if "\r\n" in cli else "\n"
    anchor = '\taddCmd("Items", "MedsGadgets", "Improvised Suppressor (12)"'
    if cli.count(anchor) != 1:
        sys.exit(f"STOP {CLI}: anchor not found. Nothing was written.")
    block = nl.join([
        '\taddCmd("Items", "MedsGadgets", "Stormburst Bomb (+2)", "EMP blast, ragdoll throwable", "+2 EMP", false, function()',
        '\t\tsendDevAction({ Command = "GiveItem", ItemKind = "Gadget", ItemId = "ShockBomb", Amount = 2 })',
        "\tend)",
        "",
    ])
    out[CLI] = cli.replace(anchor, block + anchor)

srv = SRV.read_bytes().decode("utf-8")
if "ShockBomb" not in srv:
    old = 'if itemId == "DecoyCan" or itemId == "AcidVial" then'
    if srv.count(old) != 1:
        sys.exit(f"STOP {SRV}: anchor not found. Nothing was written.")
    out[SRV] = srv.replace(old, 'if itemId == "DecoyCan" or itemId == "AcidVial" or itemId == "ShockBomb" then')

for path, text in out.items():
    path.write_bytes(text.encode("utf-8"))
    print("patched", path)
print("Done." if out else "Already applied.")
