"""Render an edited patch offline and compare its downloadable PCM to s3."""
import os
from pathlib import Path
import struct
import subprocess
import wave
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[3]
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv("CHROMIUM"))
    page = browser.new_page(viewport={"width": 375, "height": 740})
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.goto((root / "target/court/sound.html").as_uri())
    assert page.evaluate("document.body.scrollWidth <= innerWidth")
    page.select_option("#patch", "edge")
    page.get_by_label("Sustain").fill("200")
    assert page.is_disabled("#play") and page.is_hidden("a")
    page.get_by_label("Sustain").fill("18")
    page.get_by_label("Period").fill("84")
    page.click("#play")
    page.wait_for_selector("a", timeout=15000)
    args = page.text_content("code").split()[1:-1]
    assert args == "2 84 104 24 496 18 5504 2 6".split()
    with page.expect_download() as event:
        page.click("a")
    expected = subprocess.check_output([root / "target/release/s3", "run",
                                        root / "examples/voice.s", *args])
    with wave.open(str(event.value.path()), "rb") as f:
        assert f.getparams()[:4] == (1, 2, 48000, 6144)
        assert f.readframes(6144) == struct.pack("<6144h", *map(int, expected.split()))
    assert not errors, errors
    browser.close()
    print("Sound bench export matches Slang")
