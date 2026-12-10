#!/usr/bin/env python3
"""Drafts the release notes for a tag.

With ANTHROPIC_API_KEY set, asks the Anthropic Messages API to write player-facing notes from the commits since the
previous v* tag and the CHANGELOG.md "Unreleased" section. Without it, writes "## Changes" and one bullet per commit
subject since the previous v* tag (all commits when there is none).

usage: release_notes.py <ref> <out.md>
Python 3 standard library only. Never prints the request headers or the key.
"""

import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request

API_URL = "https://api.anthropic.com/v1/messages"
MODEL = "claude-opus-5-5"

SYSTEM = """\
You write the release notes players read for MCP Pal, a World of Warcraft Forever addon: one small frame with Swap, \
Use and Battery buttons for the Manual Crowd Pummeler. Players read the notes on CurseForge, GitHub and Discord.

The material is written by and for developers. Write only what a player would notice in game; leave out tests, \
tooling, refactors and documentation. Never write file or function names or commit hashes. Do not invent changes.

Format, GitHub markdown, under 30 lines: no title; one sentence that sums up the release; then one bullet per change, \
one line each. Output only the notes."""


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def previous_tag(ref, run=git):
    """The newest non-prerelease v* tag before ref (so a final's notes span its release candidates), or None."""
    try:
        return run("describe", "--tags", "--abbrev=0", "--match", "v[0-9]*", "--exclude", "*-*", ref + "^").strip()
    except subprocess.CalledProcessError:
        return None


def subjects(ref, run=git):
    prev = previous_tag(ref, run)
    out = run("log", "--no-merges", "--format=%s", prev + ".." + ref if prev else ref)
    return prev, [s for s in out.splitlines() if s.strip()]


def fallback_notes(ref, run=git):
    return "## Changes\n\n" + "".join("- %s\n" % s for s in subjects(ref, run)[1])


def unreleased(ref, run=git):
    try:
        text = run("show", ref + ":CHANGELOG.md")
    except subprocess.CalledProcessError:
        return ""
    m = re.search(r"^## Unreleased[ \t]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    return m.group(1).strip() if m else ""


def build_request(ref, run=git):
    prev, subs = subjects(ref, run)
    msg = "Release %s (previous release: %s).\n\n<changelog>\n%s\n</changelog>\n\n<commits>\n%s\n</commits>\n\nWrite the release notes for %s." % (
        ref, prev or "none", unreleased(ref, run), "\n".join(subs), ref)
    return {
        "model": MODEL,
        "max_tokens": 8000,
        "system": SYSTEM,
        "messages": [{"role": "user", "content": msg}],
    }


def call_api(request, key, opener=urllib.request.urlopen):
    req = urllib.request.Request(
        API_URL,
        data=json.dumps(request).encode(),
        method="POST",
        headers={"content-type": "application/json", "x-api-key": key, "anthropic-version": "2023-06-01"},
    )
    try:
        with opener(req, timeout=600) as resp:
            body = json.load(resp)
    except urllib.error.HTTPError as e:
        raise SystemExit("release_notes: API error %d: %s" % (e.code, e.read().decode(errors="replace")[:500]))
    if body.get("stop_reason") in ("refusal", "max_tokens"):
        raise SystemExit("release_notes: no notes (stop_reason %s)" % body["stop_reason"])
    text = "".join(b.get("text", "") for b in body.get("content", []) if b.get("type") == "text").strip()
    if not text:
        raise SystemExit("release_notes: the API returned no text")
    return text + "\n"


def main(argv):
    if len(argv) != 3:
        raise SystemExit(__doc__)
    key = os.environ.get("ANTHROPIC_API_KEY")
    notes = None
    if key:
        try:
            notes = call_api(build_request(argv[1]), key)
        except (Exception, SystemExit) as e: # any API failure still gives a release its commit-subject notes
            print("release_notes: warning: %s; using the commit subjects" % (e or type(e).__name__), file=sys.stderr)
    if notes is None:
        notes = fallback_notes(argv[1])
    with open(argv[2], "w") as f:
        f.write(notes)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
