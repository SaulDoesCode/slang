"""Drive two Slang processes over independent loopback sockets and save slots."""
import socket
import struct
import subprocess
import tempfile
import time
from contextlib import ExitStack
from pathlib import Path

from check_echo import ROOT, SOURCE, build, inputs, replay, simulate

LOCAL = ("127.0.0.1", 0)
WINDOW = 30
PACKET = struct.Struct("!IB")
SIZE = struct.Struct("!I")
LIMIT = 4096


def read_exact(stream, size):
    data = bytearray()
    while len(data) < size:
        part = stream.recv(size - len(data))
        if not part:
            raise EOFError("partial frame")
        data.extend(part)
    return bytes(data)


def receive(stream):
    size, = SIZE.unpack(read_exact(stream, SIZE.size))
    if size > LIMIT:
        raise ValueError("frame too large")
    return read_exact(stream, size)


def transfer(sender, receiver, data):
    if len(data) > LIMIT:
        raise ValueError("frame too large")
    sender.sendall(SIZE.pack(len(data)) + data)
    return receive(receiver)


def connect(stack):
    with socket.create_server(LOCAL) as server:
        server.settimeout(5)
        a = stack.enter_context(socket.create_connection(server.getsockname(), timeout=5))
        b = stack.enter_context(server.accept()[0])
        b.settimeout(5)
    ports = [stack.enter_context(socket.socket(socket.AF_INET, socket.SOCK_DGRAM)) for _ in range(2)]
    for port in ports:
        port.bind(LOCAL)
        port.settimeout(5)
    for port, other in zip(ports, reversed(ports)):
        port.connect(other.getsockname())
    return (a, b), ports


def transmit(port, start, keys):
    # A delayed packet from the last window, reversed delivery, loss and duplicates.
    port.send(PACKET.pack(start, 0))
    for offset in reversed(range(WINDOW)):
        tick = start + offset + 1
        if tick % 7:
            packet = PACKET.pack(tick, keys[offset])
            port.send(packet)
            if tick % 5 == 0:
                port.send(packet)


def collect(port, start):
    slots = [None] * WINDOW
    deadline = time.monotonic() + 0.04
    for _ in range(64):
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            break
        port.settimeout(remaining)
        try:
            packet = port.recv(PACKET.size + 1)
        except socket.timeout:
            break
        if len(packet) != PACKET.size:
            continue
        tick, key = PACKET.unpack(packet)
        offset = tick - start - 1
        if not 0 <= offset < WINDOW or key > 3:
            continue
        if slots[offset] not in (None, key):
            raise ValueError("conflicting input")
        slots[offset] = key
    return slots


def repair(receiver, sender, slots, original):
    missing = bytes(i for i, key in enumerate(slots) if key is None)
    request = transfer(receiver, sender, missing)
    if len(request) > WINDOW or any(i >= WINDOW for i in request):
        raise ValueError("invalid repair request")
    keys = transfer(sender, receiver, bytes(original[i] for i in request))
    if len(keys) != len(missing) or any(key > 3 for key in keys):
        raise ValueError("invalid repair reply")
    for i, key in zip(missing, keys):
        slots[i] = key
    return len(missing)


def check_frames():
    with ExitStack() as stack:
        (a, b), _ = connect(stack)
        a.sendall(SIZE.pack(LIMIT + 1))
        try:
            receive(b)
        except ValueError:
            pass
        else:
            raise AssertionError("oversize frame accepted")
        a.sendall(SIZE.pack(3) + b"x")
        a.shutdown(socket.SHUT_WR)
        try:
            receive(b)
        except EOFError:
            return
        raise AssertionError("truncated frame accepted")


def log(keys):
    return " ".join(map(str, keys))


def session(host, guest, a, b, left, right, expected, modes, *, abort=False):
    """Only launch and observe. Slang owns both ends of every connection."""
    ready = a.with_suffix(".port")
    ready.unlink(missing_ok=True)
    before = a.read_bytes(), b.read_bytes() if b.exists() else None
    start = time.monotonic()
    with tempfile.TemporaryFile() as output:
        server = subprocess.Popen([*host, log(left), "host", a, ready, modes[0]],
                                  stdout=output, stderr=subprocess.STDOUT)
        try:
            while not ready.exists() or not ready.stat().st_size:
                if server.poll() is not None or time.monotonic() - start > 10:
                    output.seek(0)
                    raise AssertionError(f"Listener failed: {output.read()[-300:]}")
                time.sleep(0.005)
            address = ready.read_text().strip()
            client = subprocess.run([*guest, log(right), "join", b, address, modes[1]],
                                    capture_output=True, timeout=15)
            server.wait(timeout=5)
        finally:
            if server.poll() is None:
                server.kill()
                server.wait()
        elapsed = time.monotonic() - start
        output.seek(0)
        results = [(server.returncode, output.read()), (client.returncode, client.stdout)]
    if client.stderr:
        raise AssertionError(client.stderr)
    if abort:
        for code, out in results:
            lines = [row.strip() for row in out.decode().strip().splitlines()]
            if code != 3 or lines != [*expected, "peer-error"]:
                raise AssertionError(results)
        if before != (a.read_bytes(), b.read_bytes()):
            raise AssertionError("Aborted session changed a slot")
        return
    counts = []
    for (code, out), sender_mode in zip(results, reversed(modes)):
        lines = [row.strip() for row in out.decode().strip().splitlines()]
        if code or lines[:-1] != expected or not lines[-1].startswith("repairs "):
            raise AssertionError(f"Persistent peer failed ({code}): {lines[-3:]}")
        count = int(lines[-1].split()[1])
        omitted = sum(int(row.split()[0]) % 7 == 0 for row in expected) if sender_mode == "test" else 0
        if not omitted <= count < len(expected):
            raise AssertionError(f"Expected at least {omitted} repairs, got {count}")
        counts.append(count)
    if a.read_bytes() != b.read_bytes():
        raise AssertionError("Persistent peers committed different slots")
    print(f"Persistent {modes} session matched {len(expected)} ticks in {elapsed:.3f}s, repairs {counts}")


def interrupted_checkpoint(command, slot, header):
    # Keep the connection open. The Slang reader must stop on its own.
    original = slot.read_bytes()
    with socket.create_server(LOCAL) as listener:
        listener.settimeout(5)
        address = "127.0.0.1:" + str(listener.getsockname()[1])
        peer = subprocess.Popen([*command, "0", "join", slot, address, "clean"],
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        try:
            with listener.accept()[0] as link:
                link.sendall(header)
                out, err = peer.communicate(timeout=6)
        finally:
            if peer.poll() is None:
                peer.kill()
                peer.wait()
        if peer.returncode != 3 or out.strip() != b"peer-error" or err or slot.read_bytes() != original:
            raise AssertionError("Interrupted checkpoint did not abort cleanly")


def persistent(host, guest, a, b, seed, left, right, rows):
    for command in (host, guest):
        interrupted_checkpoint(command, seed, SIZE.pack(LIMIT + 1))
        interrupted_checkpoint(command, seed, SIZE.pack(32) + b"[2,")
    a.write_bytes(seed.read_bytes())
    b.unlink()
    session(host, guest, a, b, left[300:], right[300:], rows[300:], ("test", "test"))
    final = a.read_bytes()
    session(guest, host, a, b, [1, 2], [1], [], ("clean", "clean"), abort=True)
    # The guest exits on invalid input after two ticks. The host must see EOF.
    session(guest, host, a, b, [0, 0, 0], [1, 1, 9],
            list(simulate(left + [0, 0], 21, right + [1, 1]))[-2:], ("clean", "clean"), abort=True)
    # Restart from the initial host checkpoint. The joiner has a newer local slot.
    a.write_bytes(seed.read_bytes())
    session(guest, host, a, b, left[300:], right[300:], rows[300:], ("clean", "test"))
    if a.read_bytes() != final:
        raise AssertionError("Swapping backends changed the final checkpoint")
    a.write_bytes(seed.read_bytes())
    session(host, guest, a, b, left[300:], right[300:], rows[300:], ("clean", "clean"))
    if a.read_bytes() != final:
        raise AssertionError("Packet loss changed the final checkpoint")


def main():
    check_frames()
    left = inputs()
    right = left[::-1]
    rows = list(simulate(left, 21, right))
    repaired = 0
    recorded = [[], []]
    with tempfile.TemporaryDirectory(dir=ROOT / "target") as tmp:
        src = Path(tmp) / SOURCE.name
        src.write_bytes(SOURCE.read_bytes())
        host, guest = [build(name, src) for name in ("native", "machine")]
        a, b, seed = [Path(tmp) / (name + ".s3db") for name in ("a", "b", "seed")]
        replay(host, left[:300], rows[:300], "save", a, log(right[:300]))
        seed.write_bytes(a.read_bytes())
        replay(guest, [0], ["slot-error"], "load", seed, error=True)
        for boundary in (300, 450):
            with ExitStack() as stack:
                (tx, rx), (p, q) = connect(stack)
                b.write_bytes(transfer(tx, rx, a.read_bytes()))
                for start in range(boundary, boundary + 150, WINDOW):
                    end = start + WINDOW
                    local, remote = left[start:end], right[start:end]
                    transmit(p, start, local)
                    transmit(q, start, remote)
                    at_host, at_guest = collect(p, start), collect(q, start)
                    repaired += repair(tx, rx, at_host, remote)
                    repaired += repair(rx, tx, at_guest, local)
                    recorded[0].extend(at_guest)
                    recorded[1].extend(at_host)
                    replay(host, local, rows[start:end], "sync", a, log(at_host))
                    replay(guest, at_guest, rows[start:end], "sync", b, log(remote))
                    if a.read_bytes() != b.read_bytes():
                        raise AssertionError(f"checkpoint divergence at {end}")
        replay(guest, recorded[0], rows[300:], "load", seed, log(recorded[1]))
        persistent(host, guest, a, b, seed, left, right, rows)
        if not 86 <= repaired < 600:
            raise AssertionError(f"unexpected repair count {repaired}")
    print(f"Loopback replay passed at tick 600 with {repaired} repaired inputs and one reconnect")


if __name__ == "__main__":
    main()
