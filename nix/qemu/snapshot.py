"""snapshot.py <config.json> <file>: saves a machine that has one compiler ready.

Boots the disk in the normal QEMU, without help from the processor so that it is
the same computer as the one in the page. Checks and runs the page's programs in
it the way the page does, stops if one doesn't end or print as it should, and
saves the memory with the compiler still warm in it.
"""
import base64, json, os, re, socket, subprocess, sys, threading, time

config, out = sys.argv[1:]
c = json.load(open(config))
tool = c["tool"]
prints = []
control = os.path.join(os.environ.get("TMPDIR", "/tmp"), "qmp")
machine = subprocess.Popen(
    [c["qemu"], "-accel", "tcg,thread=single", *c["machine"], "-serial", "stdio", "-qmp", f"unix:{control},server=on,wait=off",
     "-kernel", c["kernel"], "-append", c["cmdline"],
     "-drive", f"id=d,file={c['disk']},format=raw,if=none,read-only=on", "-device", "virtio-blk-device,drive=d"],
    stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


def late():
    print(f"{tool}: no answer in time")
    machine.kill()


def ask(request, word, seconds):
    if request:
        machine.stdin.write((request + "\n").encode())
        machine.stdin.flush()
    timer = threading.Timer(seconds, late)
    timer.daemon = True
    timer.start()
    for line in machine.stdout:
        line = line.decode(errors="replace").strip()
        if line.startswith(word):
            timer.cancel()
            return line
        if line.startswith("OUT "):
            prints.append(text(line[4:]))
        elif line != "RUN":
            print("   ", line[:300])
    sys.exit(f"{tool}: the machine stopped")


def encode(code):
    return base64.b64encode((code.rstrip() + "\n").encode()).decode()


def text(encoded):
    return base64.b64decode(encoded)


def tidy(output):
    return output.decode(errors="replace").replace("/tmp/job/", "").replace("\r", "").rstrip()


def run(program):
    """How it ends, and what the page would show. See run() in site/app.js."""
    code = encode(program["code"])
    if c["check"]:
        _, exit_code, *says = ask(f"{tool} {c['file']} {code}", "DONE", 400).split(" ")
        if exit_code != "0":
            return "refused", tidy(text("".join(says)))
    prints.clear()
    _, exit_code, why, *says = ask(f"go:{tool} {c['file']} {code}", "DONE", 400).split(" ")
    if why == "build":
        return "refused", tidy(text("".join(says)))
    printed = tidy(b"".join(prints))
    if exit_code == "0":
        return "done", printed
    return "refused" if c["refuses"] and re.search(c["refuses"], printed, re.M) else "crash", printed


def right(end, printed, program):
    expect = program.get("expect")
    if expect is None:
        return end == "done" and printed == program["prints"].rstrip()
    return end == expect if expect in ("refused", "crash") else end == "done" and expect in printed


ask(None, "READY", 120)
ask(f"load {tool}", "LOADED", 60)
# The page only checks a program if it has no main function.
_, exit_code, *says = ask(f"{tool} {c['file']} {encode(c['cases'][-1]['code'])}", "DONE", 400).split(" ")
if exit_code != "0":
    machine.kill()
    sys.exit(f"WRONG, the check should accept {c['cases'][-1]['name']}\n{tidy(text(''.join(says)))}")
ran = 0
# At least twice, and often enough for a compiler that gets faster as it runs.
while ran < max(12, 2 * len(c["cases"])):
    for program in c["cases"]:
        start = time.time()
        end, printed = run(program)
        ran += 1
        print(f"{tool} {program['name']}: {end} in {time.time() - start:.1f} s", flush=True)
        if not right(end, printed, program):
            machine.kill()
            sys.exit(f"WRONG, expected {program.get('expect', program.get('prints'))}\nbut got:\n{printed[:1500]}")

qmp = socket.socket(socket.AF_UNIX)
qmp.connect(control)
stream = qmp.makefile("rw")


def do(command, **arguments):
    stream.write(json.dumps({"execute": command, "arguments": arguments}) + "\n")
    stream.flush()
    while True:
        answer = json.loads(stream.readline())
        if "error" in answer:
            sys.exit(f"{tool}: {answer['error']}")
        if "return" in answer:
            return answer["return"]


stream.readline()
do("qmp_capabilities")
do("migrate", uri="file:" + out)
while (status := do("query-migrate").get("status")) != "completed":
    if status == "failed":
        sys.exit(f"{tool}: could not save the machine")
    time.sleep(0.1)
do("quit")
machine.wait()
print(f"{tool}: saved, {os.path.getsize(out) / 1e6:.0f} MB")
