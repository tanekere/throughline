# Check that EXPLAINER.md's line links point at what they name. A link such as
# [`tl.sources`](throughline.lua#L481) passes when line 481 of throughline.lua
# contains tl.sources; a link into Throughline.md?plain=1 is checked the same
# way, ignoring case. Links whose text is prose, not `code`, are not checked.
#
#   python3 scripts/check-explainer-links.py     lists each link that drifted
import os
import re
import sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def lines(name):
    return open(os.path.join(root, name), encoding="utf-8").read().split("\n")


files = {"throughline.lua": lines("throughline.lua"), "Throughline.md": lines("Throughline.md")}
link = re.compile(r"\[`([^`]+)`\]\((throughline\.lua|Throughline\.md\?plain=1)#L(\d+)(?:-L\d+)?\)")

bad, checked = [], 0
for n, text in enumerate(lines("EXPLAINER.md"), 1):
    for m in link.finditer(text):
        name, target, line = m.group(1), m.group(2).split("?")[0], int(m.group(3))
        name = re.sub(r"\(.*\)$", "", name)  # `tl.sources()` names tl.sources
        src = files[target]
        got = src[line - 1] if 0 < line <= len(src) else ""
        if target == "Throughline.md":
            ok = name.lower() in got.lower()
        else:
            ok = re.search(r"(?<![\w.])" + re.escape(name) + r"(?!\w)", got) is not None
        checked += 1
        if not ok:
            bad.append(f"EXPLAINER.md:{n}: `{name}` -> {target}#L{line}: {got.strip()[:60]!r}")

for b in bad:
    print(b)
print(f"{checked - len(bad)} of {checked} EXPLAINER.md line links point at what they name")
sys.exit(1 if bad else 0)
