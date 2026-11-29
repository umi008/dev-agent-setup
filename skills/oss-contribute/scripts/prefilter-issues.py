#!/usr/bin/env python3
"""Cheap bulk prefilter before per-issue gating.

Reads lines of `OWNER/REPO NUMBER` on stdin (blank lines and # comments ignored), asks GitHub
GraphQL about ~20 issues per request, and prints one tab-separated line per issue:

    verdict  owner/repo#N  author_association  open_prs  merged_prs  assignees  claims  maint_comment  title

verdict is `free` when the issue is open, unassigned, has no OPEN linked PR and no claim comment
among its last 10 comments; otherwise it names the first reason (closed, assigned, open-pr, claimed).
A `free` issue still needs issue-status.sh and the full gates in references/triage.md: this only
drops the obvious losers so the expensive gating runs on fewer candidates.

Usage: prefilter-issues.py < candidates.txt > prefiltered.tsv
"""
import json
import re
import subprocess
import sys

BATCH = 20
CLAIM = re.compile(
    r"(i'?d like to (work|take)|can i (work|take|get)|may i (work|take)|i('?ll| will) (work|take|pick|open)"
    r"|working on (this|it)|assign (it |this )?(to )?me|please assign|i('?ve| have) (opened|raised) a pr"
    r"|pr (is )?(open|up)|happy to (open|send|submit) a pr)",
    re.I,
)
MAINT = {"MEMBER", "OWNER", "COLLABORATOR"}
ME = subprocess.run(["gh", "api", "user", "--jq", ".login"], capture_output=True, text=True).stdout.strip()


def query(chunk):
    parts = []
    for j, (repo, num) in enumerate(chunk):
        owner, name = repo.split("/", 1)
        parts.append(
            f'i{j}: repository(owner:"{owner}",name:"{name}"){{ issue(number:{num}){{ title state authorAssociation '
            "assignees(first:5){totalCount} "
            "timelineItems(first:60,itemTypes:[CROSS_REFERENCED_EVENT,CONNECTED_EVENT]){nodes{"
            "... on CrossReferencedEvent{source{... on PullRequest{state}}} "
            "... on ConnectedEvent{subject{... on PullRequest{state}}}}} "
            "comments(last:10){nodes{authorAssociation author{login} body}} } }"
        )
    q = "query{" + "\n".join(parts) + "}"
    r = subprocess.run(["gh", "api", "graphql", "-f", f"query={q}"], capture_output=True, text=True)
    try:
        resp = json.loads(r.stdout)
    except json.JSONDecodeError:
        print(f"graphql error: {r.stderr.strip()[:300]}", file=sys.stderr)
        return {}
    for err in resp.get("errors") or []:
        print(f"graphql error: {err.get('message', err)}"[:300], file=sys.stderr)
    return resp.get("data") or {}


def main():
    items = []
    for line in sys.stdin:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        repo, num = line.split()[:2]
        items.append((repo, int(num.lstrip("#"))))
    for s in range(0, len(items), BATCH):
        chunk = items[s : s + BATCH]
        data = query(chunk)
        for j, (repo, num) in enumerate(chunk):
            node = ((data.get(f"i{j}") or {}).get("issue")) or None
            if node is None:
                print(f"missing\t{repo}#{num}\t-\t-\t-\t-\t-\t-\t(not found or not an issue)")
                continue
            states = []
            for t in node["timelineItems"]["nodes"]:
                pr = t.get("source") or t.get("subject") or {}
                if pr.get("state"):
                    states.append(pr["state"])
            comments = node["comments"]["nodes"]
            # The user's own claim comments do not make an issue taken.
            claims = sum(
                1
                for c in comments
                if c["authorAssociation"] not in MAINT
                and ((c.get("author") or {}).get("login") or "") != ME
                and CLAIM.search(c["body"] or "")
            )
            maint = any(c["authorAssociation"] in MAINT for c in comments)
            open_prs, merged = states.count("OPEN"), states.count("MERGED")
            assignees = node["assignees"]["totalCount"]
            if node["state"] != "OPEN":
                verdict = "closed"
            elif assignees:
                verdict = "assigned"
            elif open_prs:
                verdict = "open-pr"
            elif claims:
                verdict = "claimed"
            else:
                verdict = "free"
            title = (node["title"] or "").replace("\t", " ")[:100]
            print(
                f"{verdict}\t{repo}#{num}\t{node['authorAssociation']}\t{open_prs}\t{merged}\t{assignees}"
                f"\t{claims}\t{int(maint)}\t{title}"
            )
        sys.stdout.flush()


if __name__ == "__main__":
    main()
