"""Offline controls, room persistence and software WebGPU smoke checks."""
import base64
import os
import struct
import subprocess
import wave
from pathlib import Path
from playwright.sync_api import sync_playwright

game = Path(__file__).resolve().parents[3] / "target/gloam/gloam.html"
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv("CHROMIUM"), args=[
        "--enable-unsafe-webgpu", "--use-angle=swiftshader", "--enable-features=Vulkan",
        "--use-vulkan=swiftshader"])
    page = browser.new_page(viewport={"width": 1080, "height": 740})
    page.set_default_timeout(30000)
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.add_init_script("""
        if (location.hash === '#cpu') Object.defineProperty(navigator, 'gpu', {value: undefined})
        const create = AudioContext.prototype.createStereoPanner
        window.panners = []
        AudioContext.prototype.createStereoPanner = function () {
          const p = create.call(this)
          panners.push(p)
          return p
        }
    """)
    page.goto(game.as_uri())
    page.wait_for_function("document.querySelector('#backend').textContent === 'WebGPU'")
    # Build a west-facing rope, change its finish and test it from the approach.
    page.click("#chart")

    # Exercise actual perspective picking before switching to the floor plan.
    assert page.text_content("#mode") == "Plan"
    def pixels():
        return page.eval_on_selector("#map", "c => c.toDataURL().length")
    initial = pixels()
    page.mouse.move(310, 310)
    page.mouse.down()
    page.mouse.move(395, 350)
    page.mouse.up()
    page.wait_for_function("n => document.querySelector('#map').toDataURL().length !== n", arg=initial)
    page.click("#closer")
    page.click("#home")
    page.click("#ground")
    assert pixels() != initial
    page.click("#ground")
    page.click('[data-tool="block"]')
    page.keyboard.press("r")
    assert page.input_value("#face") == "1"
    page.mouse.click(210, 545)
    assert "Edited" in page.text_content("#note"), page.text_content("#coords")
    page.click("#undo")
    assert page.locator("#adjust input").count() == 5
    light = page.get_by_label("Light", exact=True)
    light.press("End")
    assert light.input_value() == "80"
    page.click("#undo")
    assert light.input_value() == "0"
    page.click("#redo")
    page.click("#save")
    assert page.evaluate("JSON.parse(localStorage.getItem('gloam.archive.2')).state.finishes.oak[0]") == 80
    page.click("#mode")

    def tile(x, y):
        rect = page.locator("#map").bounding_box()
        page.mouse.click(rect["x"] + rect["width"] * (30 + x * 30) / 600,
                         rect["y"] + rect["height"] * (29 + y * 30) / 534)

    page.click('[data-tool="loft"]')
    tile(4, 2)
    assert 'Edited' in page.text_content('#note')
    page.click('[data-tool="lamp"]')
    tile(4, 2)
    page.click("#save")
    extra = page.evaluate("JSON.parse(localStorage.getItem('gloam.archive.2')).state.lofts[42]")
    assert extra["lamp"] and extra["level"] == 240
    page.click('[data-tool="cut"]')
    tile(4, 2)
    page.click('[data-tool="rope"]')
    page.select_option("#face", "2")
    page.select_option("#rise", "180")
    page.click('[data-skin="jade"]')
    tile(4, 1)
    assert "Blocked" in page.text_content("#note")
    tile(5, 1)
    assert "Edited" in page.text_content("#note")
    page.click("#shuffle")
    page.click("#undo")
    page.click("#redo")
    page.click("#undo")
    page.click('[data-tool="pin"]')
    tile(4, 1)
    def mouse_locked():
        page.wait_for_function("document.pointerLockElement === document.querySelector('#view')")

    page.click("#test")
    mouse_locked()
    page.wait_for_function("document.querySelector('#prompt').textContent.includes('Grip rope')")
    page.keyboard.press("q")
    page.keyboard.down("w")
    page.wait_for_function("document.querySelector('#meter').textContent.includes('Climbing')")
    page.keyboard.up("w")
    page.keyboard.press("m")
    page.wait_for_function("!document.pointerLockElement")
    assert "draft" in page.text_content("#note")
    page.click("#save")
    draft = page.evaluate("JSON.parse(localStorage.getItem('gloam.archive.2')).state")
    assert draft["pieces"]["24"] == {"kind": "rope", "rise": 180, "face": 2, "skin": "jade"}
    assert draft["tick"] == 0 and draft["climb"] is None
    page.click("#undo")
    page.click("#back")
    page.click("#go")
    mouse_locked()
    page.evaluate("document.exitPointerLock()")
    page.wait_for_function("!document.querySelector('#cover').hidden")
    page.click("#go")
    mouse_locked()
    page.keyboard.down("PageUp")
    page.wait_for_timeout(250)
    page.keyboard.up("PageUp")
    page.keyboard.press("Space")
    page.keyboard.press("m")
    assert page.is_visible("#map")
    page.select_option("#brush", "m")
    box = page.locator("#map").bounding_box()
    page.mouse.click(box["x"] + box["width"] * 60 / 600, box["y"] + box["height"] * 59 / 534)
    assert "Edited" in page.text_content("#note")
    page.click("#save")
    assert "Saved" in page.text_content("#note")
    saved = page.evaluate("JSON.parse(localStorage.getItem('gloam.archive.2')).state")
    assert saved["floor"][1][1] == "m" and saved["p"]["pitch"] > 0
    with page.expect_download() as event:
        page.click("#export")
    download = event.value.path()
    page.set_input_files("#file", str(download))
    page.wait_for_function("document.querySelector('#note').textContent.includes('Imported')")
    page.reload()
    page.click("#chart")
    page.click("#load")
    assert page.text_content("#note") == f"Restored tick {saved['tick']}"
    assert light.input_value() == "80"
    page.click("#back")
    page.click("#go")
    page.keyboard.press("c")
    page.keyboard.press("2")
    page.keyboard.press("f")
    page.wait_for_function("document.querySelector('#meter').textContent.includes('15/15')")
    assert 'Crouched' in page.text_content('#meter')
    page.keyboard.press("1")
    page.keyboard.press("f")
    page.wait_for_function("document.querySelector('#gear').textContent.endsWith('3')")
    page.wait_for_function("panners.some(p => Math.abs(p.pan.value) > 0.1)")
    assert page.text_content("#backend") == "WebGPU"
    page.keyboard.press("Escape")
    page.wait_for_function("!document.pointerLockElement && !document.querySelector('#cover').hidden")
    assert page.text_content("h1") == "Paused"
    # A sandbox can deny lock. Keep the game playable and allow a fresh click.
    page.evaluate("""() => { document.querySelector('#view').requestPointerLock =
        () => Promise.reject(new Error('blocked')) }""")
    page.click("#go")
    page.wait_for_function("document.querySelector('#look').textContent.includes('retry')")
    assert not page.is_visible("#cover")
    page.evaluate("delete document.querySelector('#view').requestPointerLock")
    page.click("#view")
    mouse_locked()
    page.evaluate("window.dispatchEvent(new Event('blur'))")
    page.wait_for_function("!document.pointerLockElement && !document.querySelector('#cover').hidden")
    page.goto("about:blank")
    page.goto(game.as_uri() + "#gl")
    page.wait_for_function("document.querySelector('#backend').textContent === 'WebGL2'")
    page.goto("about:blank")
    page.goto(game.as_uri() + "#cpu")
    page.set_viewport_size({"width": 375, "height": 740})
    assert page.evaluate("document.body.scrollWidth <= innerWidth")
    page.click("#go")
    assert page.evaluate('!document.pointerLockElement')
    page.click('[data-key="c"]')
    page.wait_for_function("document.querySelector('#meter').textContent.includes('Crouched')")
    page.click("#audio")
    assert page.text_content("#audio") == "Sound off"
    assert page.is_visible("#mesh") and page.text_content("#backend") == "CPU"
    root = game.parents[2]
    demo = subprocess.check_output(["node", "studio/web/test/gloam-audio.mjs",
                                    root / "target/release/s3"], cwd=root)
    page.add_script_tag(content=demo.decode())
    pcm = base64.b64decode(page.evaluate("renderDemo()"))
    assert len(pcm) == 6 * 48000 * 4
    samples = list(struct.iter_unpack("<hh", pcm))

    def energy(start, channel=0):
        i = int(start * 48000)
        return sum(pair[channel] ** 2 for pair in samples[i:i + 12000])

    assert 0 < energy(0) < energy(1) and energy(2) > energy(0)
    assert 0 < energy(3) < energy(4)
    assert energy(5, 0) > 100 * energy(5, 1)
    assert energy(5.5, 1) > 100 * energy(5.5, 0)
    with wave.open(str(game.with_name("archive.wav")), "wb") as wav:
        wav.setparams((2, 2, 48000, 0, "NONE", ""))
        wav.writeframes(pcm)
    assert not errors, errors
    browser.close()
    print("Gloam WebGPU, stereo, save/reload, edits and fallback controls passed")
