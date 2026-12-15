"""Smoke-test the standalone game without a web server."""
import os
from pathlib import Path
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[3]
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv("CHROMIUM"))
    page = browser.new_page(viewport={"width": 390, "height": 740})
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.goto((root / "target/court/echo-court.html").as_uri())
    page.set_default_timeout(8000)
    page.click("#flow")
    assert page.is_hidden("#field")
    page.click("#flow")
    assert page.is_visible("#field")
    page.click("#go")
    page.wait_for_function("parseInt(document.querySelector('#status').textContent.split(' ')[1]) >= 40")
    page.keyboard.press("Space")
    assert page.text_content("#status") == "Paused"
    assert int(page.text_content("#misses")) >= 1
    page.click("#sound")
    assert page.text_content("#sound") == "Sound off"
    page.click("#reset")
    assert page.text_content("#misses") == "00"
    page.click("canvas", position={"x": 30, "y": 115})
    page.wait_for_function("document.querySelector('#status').textContent.startsWith('Tick')")
    page.keyboard.down("ArrowUp")
    page.wait_for_timeout(150)
    page.keyboard.up("ArrowUp")
    assert page.evaluate("document.body.scrollWidth <= innerWidth")
    page.click("#mode")
    assert page.text_content("#status") == "Ready"
    assert page.text_content("#mode") == "2P"
    page.keyboard.down("w")
    page.keyboard.down("ArrowDown")
    page.click("#go")
    page.wait_for_function("parseInt(document.querySelector('#status').textContent.split(' ')[1]) >= 34")
    page.keyboard.up("w")
    page.keyboard.up("ArrowDown")
    assert int(page.text_content("#misses")) >= 1
    assert int(page.text_content("#hits")) >= 1
    page.click("#mode")
    assert page.text_content("#right") == "Misses"
    assert page.text_content("#hits") == "00"
    assert not errors, errors
    browser.close()
    print("Offline arcade controls passed")
