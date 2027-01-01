"""Make upload-ready clips (trimmed, same loudness) and a local page for picking takes."""
import base64
import json
import os
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
CLEAN = os.path.join(HERE, "clean")
# A take that needs more boost than this is too quiet to be a usable recording
MAX_GAIN = 4.5


def load(name: str):
    with open(os.path.join(HERE, name), encoding="utf-8") as fh:
        return json.load(fh)


def ogg(take: dict) -> str:
    return os.path.splitext(take["file"])[0] + ".ogg"


def clean(take: dict, boost: float) -> None:
    length = take["duration"] - take["seek"]
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", os.path.join(HERE, "raw", take["file"]), "-af",
         f"atrim=start={take['seek']},asetpts=PTS-STARTPTS,volume={take['gain'] * boost:.3f},"
         f"alimiter=limit=0.7:level=false,afade=t=out:st={max(0, length - 0.05):.2f}:d=0.05",
         "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6",
         os.path.join(CLEAN, ogg(take))],
        check=True,
    )


def main() -> None:
    os.makedirs(CLEAN, exist_ok=True)
    takes = load("takes.json").values()
    rows = []
    for sound in load("sounds.json")["sounds"]:
        mine = sorted((t for t in takes if t["key"] == sound["key"]), key=lambda t: t["file"])
        mine = mine[sound.get("skip_first", 0):]
        mine = [t for t in mine if t["gain"] <= MAX_GAIN]
        for take in mine:
            clean(take, sound.get("boost", 1.0))
        rows.append({"key": sound["key"], "label": sound["label"], "style": sound["style"], "new": sound.get("new", False),
                     "takes": [ogg(t) for t in mine]})
        print(sound["key"], len(mine))
    # Embedded, because the app's preview pane cannot load audio files next to the page
    audio = {}
    for name in (n for row in rows for n in row["takes"]):
        with open(os.path.join(CLEAN, name), "rb") as fh:
            audio[name] = "data:audio/ogg;base64," + base64.b64encode(fh.read()).decode("ascii")
    with open(os.path.join(HERE, "listen_template.html"), encoding="utf-8") as fh:
        page = fh.read()
    with open(os.path.join(HERE, "listen.html"), "w", encoding="utf-8") as fh:
        fh.write(page.replace("/*ROWS*/[]", json.dumps(rows)).replace("/*AUDIO*/{}", json.dumps(audio)))


if __name__ == "__main__":
    main()
