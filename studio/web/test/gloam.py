"""Offline keyboard and narrow-screen pointer smoke checks."""
import os
from pathlib import Path
from playwright.sync_api import sync_playwright

game = Path(__file__).resolve().parents[3] / "target/gloam/gloam.html"
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv("CHROMIUM"))
    page = browser.new_page(viewport={"width": 1080, "height": 740})
    page.set_default_timeout(6000)
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.goto(game.as_uri())
    page.click("#go")
    page.keyboard.press("c")
    page.keyboard.press("2")
    page.keyboard.press("Space")
    page.wait_for_function("document.querySelector('#meter').textContent.includes('15/15')")
    assert 'Crouched' in page.text_content('#meter')
    page.keyboard.press("1")
    page.keyboard.press("Space")
    page.wait_for_function("document.querySelector('#gear').textContent.endsWith('3')")
    page.keyboard.press("m")
    assert page.is_visible("#map")
    page.click("#map")
    page.keyboard.press("Escape")
    assert page.text_content("h1") == "Paused"
    page.set_viewport_size({"width": 375, "height": 740})
    assert page.evaluate("document.body.scrollWidth <= innerWidth")
    page.click("#go")
    page.click('[data-key="c"]')
    page.wait_for_function("document.querySelector('#meter').textContent.includes('Standing')")
    page.click("#audio")
    assert page.text_content("#audio") == "Sound off"
    assert not errors, errors
    browser.close()
    print("Gloam offline controls passed")
