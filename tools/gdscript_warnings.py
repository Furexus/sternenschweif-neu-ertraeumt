"""GDScript-Diagnosen (Fehler und Warnungen, wie im Debugger des Editors) aller Projektskripte über den Sprachserver
des Godot-Editors (headless, --lsp-port). Aufruf: python tools/gdscript_warnings.py [Pfadteil ...]
Ausgabe je Zeile: W bzw. E, Datei:Zeile, Meldung; die Anzahl auf stderr."""
import json, os, socket, subprocess, sys, time, pathlib

GODOT = r"D:\Code\Godot\Godot_v4.4-rc1_win64.exe\Godot_v4.4-rc1_win64_console.exe"
PROJ = pathlib.Path(__file__).resolve().parents[1] / "godot"
PORT = 6018
only = sys.argv[1:]

proc = subprocess.Popen([GODOT, "--editor", "--headless", "--path", str(PROJ), "--lsp-port", str(PORT)],
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
try:
    sock = None
    for _ in range(240):
        try:
            sock = socket.create_connection(("127.0.0.1", PORT), timeout=2)
            break
        except OSError:
            time.sleep(1)
    if sock is None:
        sys.exit("kein LSP")
    sock.settimeout(0.5)
    buf = b""

    def send(obj):
        data = json.dumps(obj).encode("utf-8")
        sock.sendall(b"Content-Length: %d\r\n\r\n" % len(data) + data)

    def read_all(wait):
        global buf
        msgs = []
        end = time.time() + wait
        while time.time() < end:
            try:
                chunk = sock.recv(65536)
                if not chunk:
                    break
                buf += chunk
                end = max(end, time.time() + 0.3)
            except socket.timeout:
                pass
            while b"\r\n\r\n" in buf:
                head, rest = buf.split(b"\r\n\r\n", 1)
                length = int([l for l in head.split(b"\r\n") if l.lower().startswith(b"content-length")][0].split(b":")[1])
                if len(rest) < length:
                    break
                msgs.append(json.loads(rest[:length]))
                buf = rest[length:]
        return msgs

    root = PROJ.as_uri()
    send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"processId": None, "rootUri": root,
          "capabilities": {}}})
    read_all(5)
    send({"jsonrpc": "2.0", "method": "initialized", "params": {}})
    files = [p for p in PROJ.rglob("*.gd") if ".godot" not in p.parts and "addons" not in p.parts
             and not (p.parts[len(PROJ.parts)] == "assets")]
    if only:
        files = [p for p in files if any(o in p.as_posix() for o in only)]
    diags = {}
    for p in files:
        send({"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {"textDocument": {
            "uri": p.as_uri(), "languageId": "gdscript", "version": 1, "text": p.read_text(encoding="utf-8")}}})
        for m in read_all(0.4):
            if m.get("method") == "textDocument/publishDiagnostics":
                diags[m["params"]["uri"]] = m["params"]["diagnostics"]
    for m in read_all(5):
        if m.get("method") == "textDocument/publishDiagnostics":
            diags[m["params"]["uri"]] = m["params"]["diagnostics"]
    count = 0
    for uri, meldungen in sorted(diags.items()):
        rel = uri.split("/godot/", 1)[-1]
        for d in meldungen:
            count += 1
            sev = {1: "E", 2: "W"}.get(d.get("severity"), "?")
            print("%s %s:%d %s" % (sev, rel, d["range"]["start"]["line"] + 1, d["message"].replace("\n", " ")))
    print("ANZAHL", count, "Dateien", len(files), "mit Meldung", sum(1 for v in diags.values() if v), file=sys.stderr)
finally:
    proc.kill()
