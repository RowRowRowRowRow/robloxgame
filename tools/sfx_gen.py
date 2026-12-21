"""Generate game sound effects from text prompts with ElevenLabs (SFX v3).

The API key is read from ELEVENLABS_API_KEY, loaded from the repo's .env
(gitignored) when it isn't already in the environment. Files are written as
<out>/<name>_<take>.<ext>; existing files are skipped unless --force.

    python tools/sfx_gen.py "Bomb fuse hissing, sparks crackling" --name FuseHiss --duration 2 --loop
    python tools/sfx_gen.py "Soft UI click" --name UiClick --duration 0.5 --takes 4 --influence 0.8
    python tools/sfx_gen.py --batch cues.json   # [{"name","prompt","duration"?,"loop"?,"influence"?}, ...]

Pick a take, trim it, then upload it as an audio asset (see assets/sfx/).
"""
import argparse
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT = ROOT / "assets" / "sfx" / "generated"
MODEL = "eleven_text_to_sound_v3"
TAIL = ", clean game sound effect, no music"


def load_env(path=ROOT / ".env"):
    """Put KEY=VALUE lines from .env into os.environ, without overriding what is set."""
    if not path.exists():
        return
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        k = k.strip().removeprefix("export ").strip()
        os.environ.setdefault(k, v.strip().strip('"').strip("'"))


def client():
    load_env()
    if not os.environ.get("ELEVENLABS_API_KEY"):
        sys.exit("ELEVENLABS_API_KEY is not set (run: elevenlabs onboard init in the repo root).")
    from elevenlabs import ElevenLabs  # imported after the key is in the environment

    return ElevenLabs()


def generate(c, prompt, duration=None, loop=False, influence=0.6, fmt="mp3_44100_128", raw=False):
    kwargs = {
        "text": prompt if raw else prompt + TAIL,
        "model_id": MODEL,
        "prompt_influence": influence,
        "output_format": fmt,
    }
    if duration is not None:
        kwargs["duration_seconds"] = min(30.0, max(0.5, duration))
    if loop:
        kwargs["loop"] = True
    return b"".join(c.text_to_sound_effects.convert(**kwargs))


def ext_for(fmt):
    return {"mp3": "mp3", "wav": "wav", "pcm": "pcm", "opus": "opus"}.get(fmt.split("_")[0], "bin")


def run_cue(c, cue, args):
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    made = 0
    for t in range(1, args.takes + 1):
        path = out / f"{cue['name']}_{t}.{ext_for(args.format)}"
        if path.exists() and not args.force:
            print(f"skip {path.relative_to(ROOT) if path.is_relative_to(ROOT) else path}")
            continue
        try:
            data = generate(
                c,
                cue["prompt"],
                cue.get("duration", args.duration),
                cue.get("loop", args.loop),
                cue.get("influence", args.influence),
                args.format,
                args.raw,
            )
        except Exception as e:  # 401 bad key, 422 bad params, 429 rate limit
            sys.exit(f"{cue['name']} take {t}: API error: {e}")
        path.write_bytes(data)
        made += 1
        print(path.relative_to(ROOT) if path.is_relative_to(ROOT) else path)
    return made


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("prompt", nargs="?", help="what the sound should be")
    p.add_argument("--name", help="file name stem (required with a prompt)")
    p.add_argument("--batch", help="JSON file with a list of cues")
    p.add_argument("--duration", type=float, help="seconds, 0.5-30 (default: auto)")
    p.add_argument("--loop", action="store_true", help="seamless loop")
    p.add_argument("--influence", type=float, default=0.6, help="prompt adherence 0-1 (default 0.6)")
    p.add_argument("--takes", type=int, default=3, help="variations to generate (default 3)")
    p.add_argument("--format", default="mp3_44100_128", help="output format, e.g. mp3_44100_128, wav_44100")
    p.add_argument("--out", default=str(DEFAULT_OUT), help="output folder")
    p.add_argument("--raw", action="store_true", help="don't append the game-SFX prompt tail")
    p.add_argument("--force", action="store_true", help="overwrite existing takes")
    args = p.parse_args(argv)

    if args.batch:
        cues = json.loads(Path(args.batch).read_text(encoding="utf-8"))
    elif args.prompt and args.name:
        cues = [{"name": args.name, "prompt": args.prompt}]
    else:
        p.error("give a prompt with --name, or --batch FILE")

    c = client()
    made = sum(run_cue(c, cue, args) for cue in cues)
    print(f"done, {made} new files")


if __name__ == "__main__":
    main()
