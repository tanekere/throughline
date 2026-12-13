# Check that Throughline.md carries one version: the tl.version constant and
# the "Version X.Y.Z." line above the code must agree. Given a tag, also check
# that the tag is v followed by that version, so a release cannot be tagged
# with a version the library does not report.
#
#   python3 scripts/check-version.py           constant and prose agree
#   python3 scripts/check-version.py v0.3.0    ...and the tag matches them
import os
import re
import sys

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
page = open(os.path.join(root, "Throughline.md"), encoding="utf-8").read()


def fail(msg):
    print(msg)
    sys.exit(1)


constants = re.findall(r'^tl\.version = "([^"]*)"$', page, re.M)
if len(constants) != 1:
    fail(f'Throughline.md should set tl.version = "X.Y.Z" once; found {len(constants)}')
version = constants[0]

prose = re.findall(r"^Version (\S+)\.(?: |$)", page, re.M)
if prose != [version]:
    fail(f"the Version line above the code says {prose or 'nothing'}, tl.version is {version}")

if len(sys.argv) > 1:
    tag = sys.argv[1]
    if tag != "v" + version:
        fail(f"tag {tag} does not match tl.version {version}; expected v{version}")
    print(f"tag {tag} matches tl.version {version}")
else:
    print(f"tl.version {version} matches the Version line")
