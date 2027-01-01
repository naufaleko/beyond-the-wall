"""Write uploaded asset ids into SoundAssets, SoundVariants, WeaponsController/Config and HubAmbientAudioClient.

A sound without an uploaded clip keeps its old ids. Gains come from levels.json (default 1.0), since all clips share one loudness.
The files as they were before the change are in before/.
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "..", "..", "src")
HUB = {"HubCampfire": "CAMPFIRE_SOUND_ID", "HubWind": "HUB_WIND_SOUND_ID"}


def load(name: str, default=None):
    path = os.path.join(HERE, name)
    if default is not None and not os.path.isfile(path):
        return default
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def edit(rel: str, change) -> None:
    path = os.path.join(SRC, rel)
    with open(path, encoding="utf-8", newline="") as fh:
        old = fh.read()
    nl = "\r\n" if "\r\n" in old else "\n"
    new = change(old.replace("\r\n", "\n")).replace("\n", nl)
    if new != old:
        with open(path, "w", encoding="utf-8", newline="") as fh:
            fh.write(new)
        print("updated", rel)


def sub_once(pattern: str, text: str, source: str) -> str:
    source, count = re.subn(pattern, lambda _: text, source, flags=re.S | re.M)
    if count != 1:
        raise ValueError(f"{pattern}: {count} matches")
    return source


def main() -> None:
    manifest, levels = load("manifest_sounds.json"), load("levels.json", {})
    ids = {key: [manifest[c["file"]]["id"] for c in clips if c["file"] in manifest]
           for key, clips in load("selection.json").items()}
    ids = {key: found for key, found in ids.items() if found}
    game = {k: v for k, v in ids.items() if not k.startswith("sfx.") and k not in HUB}

    def assets(source: str) -> str:
        for key, found in game.items():
            source = sub_once(rf'^\t{key} = "rbxassetid://\d+"', f'\t{key} = "rbxassetid://{found[0]}"', source)
        return source

    def variants(source: str) -> str:
        for key, found in game.items():
            # HeartbeatLoop has no pool: the client plays its primary id directly
            if not re.search(rf"^\t{key} = \{{", source, re.M):
                continue
            gain = levels.get(key, 1.0)
            rows = "".join(f'\t\t{{ Id = "rbxassetid://{i}", Seek = 0.00, Gain = {gain:.2f} }},\n' for i in found)
            source = sub_once(rf"^\t{key} = \{{\n.*?^\t\}},", f"\t{key} = {{\n{rows}\t}},", source)
        return source

    def banks(source: str) -> str:
        for key, found in ids.items():
            if not key.startswith("sfx."):
                continue
            parts = key.split(".")[1:]
            listed = ", ".join(f"'rbxassetid://{i}'" for i in found)
            if parts == ["equip"]:
                source = sub_once(r"^\tequip = \{\n.*?^\t\},", "\tequip = { " + listed + " },", source) \
                    if re.search(r"^\tequip = \{\n", source, re.M) else \
                    sub_once(r"^\tequip = \{[^\n]*\},", "\tequip = { " + listed + " },", source)
                continue
            group, name = parts
            start = source.index(f"\n\t{group} = {{", source.index("Config.sfx = {"))
            end = source.index("\n\t},", start)
            block = sub_once(rf"^\t\t{name} = \{{[^\n]*\}},", f"\t\t{name} = {{ {listed} }},", source[start:end])
            source = source[:start] + block + source[end:]
        return source

    def hub(source: str) -> str:
        for key, const in HUB.items():
            if key in ids:
                source = sub_once(rf'{const} = "rbxassetid://\d+"', f'{const} = "rbxassetid://{ids[key][0]}"', source)
        return source

    edit("shared/SoundAssets.luau", assets)
    edit("shared/SoundVariants.luau", variants)
    edit("shared/WeaponsController/Config.luau", banks)
    edit("client/survival/HubAmbientAudioClient.luau", hub)
    print(len(ids), "sounds,", sum(map(len, ids.values())), "ids")


if __name__ == "__main__":
    main()
