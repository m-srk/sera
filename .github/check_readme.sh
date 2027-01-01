#!/bin/sh
# Does what the README tells a new user to do: makes a project from its two "Quick start" files,
# fetches Sera from GitHub and runs the test. Also runs the example in the agent skill. Needs `blood` and python3.
#
# GitHub may not have what the README names yet: a tag before its release, or `main` before a merge.
# Then it installs Sera from this checkout's last commit instead, so the examples are always run.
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
if [ -n "$tag" ]; then
    [ -n "$(git ls-remote https://github.com/m-srk/sera "refs/tags/$tag")" ] && from=github || from=checkout
else
    [ "${GITHUB_REF:-}" = refs/heads/main ] && from=github || from=checkout
fi
if [ "$from" = checkout ]; then
    echo "::notice::GitHub doesn't have ${tag:-this version of main} yet, so this installs Sera from the checkout."
    git clone -q --bare "$root" "$app/.sera.git"
    git -C "$app/.sera.git" update-ref refs/heads/checkout "$(git -C "$root" rev-parse HEAD)"
    python3 - "$app" <<'PY'
import re, sys
path = f"{sys.argv[1]}/package.blood"
text = open(path, encoding="utf-8").read()
text, n = re.subn(r'url: "https://github.com/m-srk/sera", (?:tag|branch): "[^"]*"',
                  f'url: "file://{sys.argv[1]}/.sera.git", branch: "checkout"', text)
if n == 0:
    sys.exit("README.md has no dependency on https://github.com/m-srk/sera with a tag or a branch")
open(path, "w", encoding="utf-8").write(text)
PY
    # Blood only lets a package depend on a local repository when this is set.
    export BLOOD_PKG_ALLOW_LOCAL=1
fi
blood pkg lock
blood test
