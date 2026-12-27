#!/usr/bin/env python3
"""Generate bundled MP3 speech clips from assets/content/*.json using kokoro-onnx.

Build tool only — never ship this script, Python, or the ONNX model in the app.
Reads assets/content/units.json (and letters.json / sentences.json when present),
synthesizes US English speech at a slightly slow child-friendly speed, trims
leading/trailing silence, normalizes loudness with ffmpeg, and writes
assets/audio/<id>.mp3.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import tempfile
import urllib.request
from pathlib import Path

import soundfile as sf
from kokoro_onnx import Kokoro

REPO_ROOT = Path(__file__).resolve().parents[2]
CONTENT_DIR = REPO_ROOT / "assets" / "content"
AUDIO_OUT_DIR = REPO_ROOT / "assets" / "audio"
MODELS_DIR = Path(__file__).resolve().parent / "models"

MODEL_URL = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx"
VOICES_URL = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin"

DEFAULT_VOICE = "af_heart"
DEFAULT_SPEED = 0.90


def format_for_tts(text: str) -> str:
    """Ensure single words have clean sentence prosody so Kokoro doesn't clip them."""
    cleaned = text.strip()
    if not cleaned:
        return cleaned
    if cleaned[-1] not in ".!?":
        cleaned = f"{cleaned[0].upper()}{cleaned[1:]}."
    return cleaned


def ensure_models() -> tuple[Path, Path]:
    MODELS_DIR.mkdir(parents=True, exist_ok=True)
    model_path = MODELS_DIR / "kokoro-v1.0.onnx"
    voices_path = MODELS_DIR / "voices-v1.0.bin"

    if not model_path.exists():
        print(f"Downloading {MODEL_URL} ...")
        urllib.request.urlretrieve(MODEL_URL, model_path)
    if not voices_path.exists():
        print(f"Downloading {VOICES_URL} ...")
        urllib.request.urlretrieve(VOICES_URL, voices_path)

    return model_path, voices_path


def collect_items() -> list[tuple[str, str]]:
    items: list[tuple[str, str]] = []

    units_path = CONTENT_DIR / "units.json"
    if units_path.exists():
        data = json.loads(units_path.read_text(encoding="utf-8"))
        for unit in data.get("units", []):
            for word in unit.get("words", []):
                word_id = word["id"].strip()
                text = word["en"].strip()
                if word_id and text:
                    items.append((word_id, text))

    letters_path = CONTENT_DIR / "letters.json"
    if letters_path.exists():
        data = json.loads(letters_path.read_text(encoding="utf-8"))
        for item in data.get("letters", []):
            letter = item["letter"].strip()
            example = item["exampleWord"].strip()
            if letter and example:
                items.append(
                    (
                        f"letter_{letter.lower()}",
                        f"{letter}! {example.capitalize()}.",
                    )
                )

    sentences_path = CONTENT_DIR / "sentences.json"
    if sentences_path.exists():
        data = json.loads(sentences_path.read_text(encoding="utf-8"))
        for item in data.get("sentences", []):
            sid = item["id"].strip()
            text = item["en"].strip()
            if sid and text:
                items.append((sid, text))

    # About Me / self-introduction spoken clips
    intro_items = [
        ("intro_hello", "Hello!"),
        ("intro_my_name_prompt", "My name is..."),
        ("intro_nice_to_meet", "Nice to meet you!"),
        ("intro_boy", "I am a boy."),
        ("intro_girl", "I am a girl."),
        ("intro_age_4", "I am four years old."),
        ("intro_age_5", "I am five years old."),
        ("intro_age_6", "I am six years old."),
        ("intro_age_7", "I am seven years old."),
        ("intro_age_8", "I am eight years old."),
        ("intro_live_egypt", "I live in Egypt."),
        ("intro_live_saudi_arabia", "I live in Saudi Arabia."),
        ("intro_live_uae", "I live in the UAE."),
        ("intro_live_jordan", "I live in Jordan."),
        ("intro_live_kuwait", "I live in Kuwait."),
        ("intro_live_qatar", "I live in Qatar."),
        ("intro_live_morocco", "I live in Morocco."),
        ("intro_live_algeria", "I live in Algeria."),
        ("intro_live_tunisia", "I live in Tunisia."),
        ("intro_live_iraq", "I live in Iraq."),
        ("intro_live_palestine", "I live in Palestine."),
        ("intro_live_lebanon", "I live in Lebanon."),
        ("intro_live_oman", "I live in Oman."),
        ("intro_live_bahrain", "I live in Bahrain."),
        ("intro_live_sudan", "I live in Sudan."),
        ("intro_live_libya", "I live in Libya."),
        ("praise_great_job", "Great job!"),
        ("praise_awesome", "Awesome!"),
        ("praise_well_done", "Well done!"),
        ("praise_try_again", "Try again!"),
    ]
    items.extend(intro_items)

    return items


def synthesize_mp3(
    kokoro: Kokoro,
    text: str,
    out_mp3: Path,
    voice: str,
    speed: float,
) -> None:
    spoken_text = format_for_tts(text)
    samples, sample_rate = kokoro.create(
        spoken_text,
        voice=voice,
        speed=speed,
        lang="en-us",
    )
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=True) as tmp_wav:
        sf.write(tmp_wav.name, samples, sample_rate)
        # Gently trim only outer leading/trailing silence (never internal pauses
        # or soft consonants like /f/ and /h/), pad edges, and normalize loudness.
        audio_filter = (
            "silenceremove=start_periods=1:start_duration=0:start_threshold=-55dB,"
            "areverse,"
            "silenceremove=start_periods=1:start_duration=0:start_threshold=-55dB,"
            "areverse,"
            "adelay=40|40,"
            "apad=pad_dur=0.12,"
            "loudnorm=I=-16:TP=-1.5:LRA=11"
        )
        subprocess.run(
            [
                "ffmpeg",
                "-y",
                "-loglevel",
                "error",
                "-i",
                tmp_wav.name,
                "-af",
                audio_filter,
                "-codec:a",
                "libmp3lame",
                "-b:a",
                "96k",
                str(out_mp3),
            ],
            check=True,
        )


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate MP3 clips with kokoro-onnx")
    parser.add_argument("--voice", default=DEFAULT_VOICE)
    parser.add_argument("--speed", type=float, default=DEFAULT_SPEED)
    parser.add_argument("--force", action="store_true", help="Overwrite existing MP3s")
    args = parser.parse_args()

    AUDIO_OUT_DIR.mkdir(parents=True, exist_ok=True)
    model_path, voices_path = ensure_models()
    kokoro = Kokoro(str(model_path), str(voices_path))

    items = collect_items()
    print(f"Found {len(items)} items to synthesize.")
    for item_id, text in items:
        out_mp3 = AUDIO_OUT_DIR / f"{item_id}.mp3"
        if out_mp3.exists() and not args.force:
            print(f"  [skip] {out_mp3.name}")
            continue
        print(f"  [gen]  {out_mp3.name} -> {text!r}")
        item_voice = "af_nova" if item_id.startswith("letter_") else args.voice
        synthesize_mp3(kokoro, text, out_mp3, voice=item_voice, speed=args.speed)

    print("Done.")


if __name__ == "__main__":
    main()

