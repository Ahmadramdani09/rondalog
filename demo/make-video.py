#!/usr/bin/env python3
"""Build demo/rondalog-demo.mp4 from text slides (1280x720, ~75s).
Slides show the real local-chain run: seed calls + Render output."""
import os, subprocess, textwrap
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1280, 720
BG, FG, ACC, DIM = (16, 20, 28), (235, 240, 245), (255, 193, 7), (160, 170, 185)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"

SLIDES = [
    ("RondaLog", [
        "The night-watch logbook that cannot be rewritten.",
        "",
        "A Gno.land realm for guard posts, boarding houses,",
        "and neighbourhood patrols.",
        "",
        "Gnome Tavern Hackathon - Onyx testnet",
    ], 9),
    ("The problem", [
        "In Indonesia the night log is still a paper book.",
        "",
        "- Pages get lost.",
        "- Lines get rewritten after an incident.",
        "- Nobody can prove who was on duty, or when.",
        "",
        "I work night shifts in Bekasi. This is my book.",
    ], 11),
    ("The idea", [
        "One on-chain logbook per guard post.",
        "",
        "CreatePost   open a post, you are owner + first guard",
        "JoinPost     register as a guard",
        "CheckIn      I am on duty",
        "Report       open an incident, severity 1-3",
        "Resolve      close it - the report is never edited",
        "Handover     a note for the next shift",
    ], 13),
    ("Live run (local Gno chain)", [
        "== CreatePost Kos Melati / Bekasi, Gate 2 / Dimas",
        "(1 int)  OK!  HEIGHT: 3",
        "== CheckIn 1  On duty, gate locked, all quiet",
        "(1 int)  OK!  HEIGHT: 5",
        "== Report 1 2  Knocking from locked room 7 at 02.47",
        "(2 int)  OK!  HEIGHT: 7",
        "== Resolve 2  Checked with owner, all clear",
        "OK!  HEIGHT: 9",
        "== Handover 1  Keys in drawer, room 7 quiet",
        "(3 int)  OK!  HEIGHT: 11",
    ], 14),
    ("The log page (Render)", [
        "# Kos Melati - Bekasi, Gate 2",
        "",
        "- #3 [HANDOVER] Dimas @height 11:",
        "  Keys in drawer, room 7 quiet since 03.10",
        "- #2 [INCIDENT medium] Dimas @height 7:",
        "  Knocking from locked room 7 at 02.47",
        "  -> RESOLVED: Checked with owner, all clear",
        "- #1 [CHECK-IN] Dimas @height 5:",
        "  On duty, gate locked, all quiet",
    ], 13),
    ("Rules on-chain", [
        "- Only registered guards can write.",
        "- Only the owner can close a post.",
        "- Incidents resolve once. History stays.",
        "- Notes are capped and markdown-stripped.",
        "- No coins move. No admin key. No funds held.",
        "",
        "7 unit tests, all passing. Lint clean.",
    ], 11),
    ("RondaLog", [
        "Realm: gno.land/r/g1rsrfd75tm69594270rn7pre7w",
        "       zw6u9sskyf92u/rondalog  (Onyx testnet)",
        "",
        "Built by Ahmad Ramdani, Bekasi, Indonesia.",
        "Night-shift guard. First Gno realm.",
        "",
        "The book stays honest now.",
    ], 10),
]

def slide(i, title, lines):
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 10], fill=ACC)
    d.text((70, 60), title, font=ImageFont.truetype(BOLD, 54), fill=ACC)
    mono = any(l.startswith(("==", "(", "OK", "- #", "Create", "Join", "Check", "Report", "Resolve", "Handover", "Realm", "  ")) for l in lines)
    font = ImageFont.truetype(MONO if mono else SANS, 30 if mono else 34)
    y = 170
    for line in lines:
        for part in textwrap.wrap(line, 62) or [""]:
            d.text((70, y), part, font=font, fill=FG)
            y += 46
    d.text((70, H - 60), "RondaLog - Gnome Tavern Hackathon", font=ImageFont.truetype(SANS, 24), fill=DIM)
    path = os.path.join(HERE, f"slide-{i}.png")
    img.save(path)
    return path

def main():
    inputs, filters = [], []
    for i, (title, lines, dur) in enumerate(SLIDES):
        p = slide(i, title, lines)
        inputs += ["-loop", "1", "-t", str(dur), "-i", p]
        filters.append(f"[{i}:v]fps=30,format=yuv420p[v{i}]")
    concat = "".join(f"[v{i}]" for i in range(len(SLIDES))) + f"concat=n={len(SLIDES)}:v=1:a=0[out]"
    out = os.path.join(HERE, "rondalog-demo.mp4")
    subprocess.run(["ffmpeg", "-y", *inputs, "-filter_complex",
                    ";".join(filters + [concat]), "-map", "[out]",
                    "-c:v", "libx264", "-preset", "medium", "-crf", "20", out],
                   check=True, capture_output=True)
    print(out)

if __name__ == "__main__":
    main()
