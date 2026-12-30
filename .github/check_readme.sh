#!/bin/sh
# Does what the README tells a new user to do: makes a project from its two "Quick start" files,
# fetches Sera from GitHub and runs the test. Also runs the example in the agent skill. Needs `blood` and python3.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
app=$(mktemp -d)
python3 - "$root" "$app" <<'PY'
import re, sys
root, app = sys.argv[1:]
for file, start, name in [
    ("README.md", "Package {", "package.blood"),
    ("README.md", "namespace app", "server_tests.blood"),
    ("skills/sera/SKILL.md", "namespace app", "config_tests.blood"),
]:
    text = open(f"{root}/{file}", encoding="utf-8").read()
    found = [b for b in re.findall(r"^```blood\n(.*?)^```", text, re.M | re.S) if b.startswith(start)]
    if len(found) != 1:
        sys.exit(f"{file} needs exactly one code block that starts with `{start}`, and has {len(found)}")
    code = found[0]
    if name == "package.blood":
        # The skill's example names `toml.Error`, so it needs this too, as the skill says.
        code = code.replace("deps: [", 'deps: [\n        Dep { name: "toml", source: .Blood }', 1)
    open(f"{app}/{name}", "w", encoding="utf-8").write(code)
PY
cd "$app"
tag=$(sed -n 's/.*tag: "\([^"]*\)".*/\1/p' package.blood | sort -u)
if [ -z "$(git ls-remote https://github.com/m-srk/sera "refs/tags/$tag")" ]; then
    echo "::notice::$tag isn't released yet, so there's nothing to install. This runs again when it is."
    exit 0
fi
blood pkg lock
blood test
