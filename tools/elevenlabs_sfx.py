"""Generate the Exclusive hammer sound cues with the ElevenLabs sound-effects API.

Reads the key from ELEVENLABS_API_KEY (process env, else the Windows user env).
Writes MP3s to assets/sfx/exclusive/<hammer>/<cue>_<take>.mp3. Existing files are skipped.

    python tools/elevenlabs_sfx.py                  # every cue, 3 takes
    python tools/elevenlabs_sfx.py corebreaker.slam # one cue
    python tools/elevenlabs_sfx.py --takes 1
"""
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sfx" / "exclusive"
URL = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
TAIL = ", clean game sound effect, no music"

# (cue, prompt, seconds, loop)
CUES = {
    "corebreaker": [
        ("equip", "Heavy industrial metal cage clamps shut around a humming energy core, deep magnetic thunk, rising electric whine, short gold-energy shimmer tail", 1.2, False),
        ("swing", "Fast heavy metal whoosh with a crackling electric energy trail, low sub-bass rush, sizzling sparks trailing behind", 0.6, False),
        ("slam", "Massive metal hammer smashes into concrete, deep sub-bass boom, electric discharge crack, metal shell chips scattering, short shockwave rumble", 1.5, False),
        ("idle", "Contained reactor core heartbeat, a double pulse every beat, low electric hum, faint crackle of energy leaking through cracked metal", 4.0, True),
        ("ko1_build", "Metal armour plates fly in and lock into place with heavy magnetic clanks, then three slow, deep, rising heartbeat pulses from an unstable energy core, tension building", 1.5, False),
        ("ko2_breach", "Unstable energy core breaches: blinding bright flash crack, huge sub-bass explosion, expanding energy dome whoosh, metal plates blasted outward", 1.0, False),
        ("ko3_after", "Smoke hiss, glowing embers crackling, scattered metal debris settling, low fading electric hum from a scorched crater", 2.0, False),
    ],
    "skipper": [
        ("equip", "Ice skate blade scraping to a crisp stop, bright crystalline chime, small crowd cheer burst", 1.2, False),
        ("swing", "Cold, airy whoosh with an ice-skate carve, crisp frosty shimmer trail, light snow spray", 0.6, False),
        ("slam", "Hammer smashes onto thick rink ice, sharp ice crack, chunks of ice skittering across the surface, snow spray burst", 1.5, False),
        ("idle", "Soft wind over an ice rink, gentle sparkling ice chimes, very faint distant arena crowd murmur", 4.0, True),
        ("ko1_freeze", "Water rapidly freezing into a solid ice block, creaking and crackling ice growth, two big arena spotlights clunking on, a crowd gasp", 1.5, False),
        ("ko2_shatter", "Huge block of ice shatters into chunks, bright glass-like burst, two confetti cannons popping, arena crowd erupts in cheers", 1.0, False),
        ("ko3_after", "Ice chunks sliding and tinkling on a rink, falling snow hush, crowd cheer fading out, a single arena horn note", 2.0, False),
    ],
    "victorylap": [
        ("equip", "Polished metal trophy lifted with a bright ringing chime, short triumphant brass sting, glitter sparkle", 1.2, False),
        ("swing", "Smooth, bright whoosh with a sparkling glitter shimmer trail and a soft metallic ring", 0.6, False),
        ("slam", "Hammer lands with a bright metallic trophy clang, gold medals jingling and scattering, short starburst shimmer", 1.5, False),
        ("idle", "Gentle spinning rotor whir, soft twinkling glitter chimes, warm faint stadium ambience", 4.0, True),
        ("ko1_podium", "Heavy stage podium rising with a mechanical rumble, spotlights sweeping on, a rising orchestral drum roll", 1.5, False),
        ("ko2_trophy", "Trophy reveal: big triumphant brass fanfare hit, three firework launches and bursts, stadium crowd roar", 1.0, False),
        ("ko3_after", "Ticker tape and glitter fluttering down, firework crackle tails, crowd applause fading, a final soft chime", 2.0, False),
    ],
}


def api_key():
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from sfx_gen import load_env

    load_env()  # repo .env, written by `elevenlabs onboard init`
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
                key = winreg.QueryValueEx(k, "ELEVENLABS_API_KEY")[0]
        except OSError:
            pass
    if not key:
        sys.exit("ELEVENLABS_API_KEY is not set.")
    return key


def generate(key, prompt, seconds, loop):
    # The API's minimum duration is 0.5 s; loop is supported by the v2 sound model.
    body = {
        "text": prompt + TAIL,
        "duration_seconds": max(0.5, seconds),
        "prompt_influence": 0.7,
        "model_id": "eleven_text_to_sound_v2",
    }
    if loop:
        body["loop"] = True
    req = urllib.request.Request(
        URL,
        data=json.dumps(body).encode(),
        headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def main(argv):
    takes = 3
    if "--takes" in argv:
        i = argv.index("--takes")
        takes = int(argv[i + 1])
        del argv[i : i + 2]
    only = set(argv)
    key = api_key()
    made = 0
    for hammer, cues in CUES.items():
        for cue, prompt, seconds, loop in cues:
            if only and f"{hammer}.{cue}" not in only and hammer not in only:
                continue
            folder = OUT / hammer
            folder.mkdir(parents=True, exist_ok=True)
            for t in range(1, takes + 1):
                path = folder / f"{cue}_{t}.mp3"
                if path.exists():
                    continue
                try:
                    path.write_bytes(generate(key, prompt, seconds, loop))
                except urllib.error.HTTPError as e:
                    sys.exit(f"{hammer}.{cue} take {t}: HTTP {e.code} {e.read()[:300].decode(errors='replace')}")
                made += 1
                print(f"{path.relative_to(ROOT)}")
    print(f"done, {made} new files")


if __name__ == "__main__":
    main(sys.argv[1:])
