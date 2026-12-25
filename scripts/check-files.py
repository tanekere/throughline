# Check the pages a release is made of. SilverBullet installs Throughline.md
# and the pages in its `files:` list, all from the same release: one missing
# there makes the install fail halfway.
#
#   python3 scripts/check-files.py
#
# Fails unless each page in `files:` exists, is tagged meta/skill with a
# description (what MCP's `help` lists), calls only functions Throughline.md
# has, and is attached by .github/workflows/release.yml, which attaches
# nothing else.
import os
import re
import sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAIN = "Throughline.md"


def read(name):
    return open(os.path.join(root, name), encoding="utf-8").read()


def frontmatter(text):
    m = re.match(r"---\n(.*?)\n---\n", text, re.S)
    return m.group(1) if m else ""


bad = []
page = read(MAIN)
listed = re.search(r"^files:\n((?:- .+\n?)+)", frontmatter(page), re.M)
files = [f[2:].strip().strip("\"'") for f in listed.group(1).splitlines()] if listed else []
if not files:
    bad.append(f"{MAIN} has no files: list in its frontmatter")
if not re.search(r"^description: \S", frontmatter(page), re.M):
    bad.append(f"{MAIN} has no description")

defined = set(re.findall(r"^function tl\.(\w+)", page, re.M)) | set(re.findall(r"^tl\.(\w+) =", page, re.M))
for name in files:
    # GitHub renames an attached file with other characters in its name
    if not re.fullmatch(r"[\w.-]+\.md", name):
        bad.append(f"{name}: use letters, digits, - and _ only, ending in .md")
    if not os.path.exists(os.path.join(root, name)):
        bad.append(f"{name} is in files: but does not exist")
        continue
    text = read(name)
    front = frontmatter(text)
    if not re.search(r"^tags: meta/skill$", front, re.M) or not re.search(r"^description: \S", front, re.M):
        bad.append(f"{name} needs `tags: meta/skill` and a description")
    for fn in sorted(set(re.findall(r"\bthroughline\.(\w+)\(", text)) - defined):
        bad.append(f"{name} uses throughline.{fn}(), which {MAIN} does not have")

create = re.search(r'^\s*gh release create "\$GITHUB_REF_NAME" (.*)$', read(".github/workflows/release.yml"), re.M)
attached = re.findall(r"[\w./-]+\.md", create.group(1)) if create else []
if sorted(attached) != sorted([MAIN] + files):
    bad.append(f"release.yml attaches {attached or 'nothing'}; it should attach {[MAIN] + files}")

for b in bad:
    print(b)
if bad:
    sys.exit(1)
print(f"a release has {', '.join([MAIN] + files)}")
