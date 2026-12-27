#!/usr/bin/env python3
"""A simulated GitHub for testing ci/aes-flow.sh (AES 2.20.0).

Invoked as `gh` (a symlink on PATH) it answers the subset of `gh` that the flow, aes-train.sh and agent-gh.sh
use, against a JSON state and a real bare git repository. Invoked as `sim.py <command>` it is the test's hand:
open a PR, approve it, set CI, and `tick` (what GitHub does by itself: auto-merge, marking PRs merged).

Identities come from GH_TOKEN: wf = github-actions[bot] (the workflow's own token), app = aes-agent[bot],
human = owner. Environment: GHSIM (the simulation's folder: state.json, origin.git, simwork/).
"""
import json, os, re, subprocess, sys

SIM = os.environ["GHSIM"]
STATE = os.path.join(SIM, "state.json")
ORIGIN = os.path.join(SIM, "origin.git")
WORK = os.path.join(SIM, "simwork")
USERS = {"wf": "github-actions[bot]", "app": "aes-agent[bot]", "human": "owner", "stranger": "passer-by"}


def load():
    with open(STATE) as f:
        return json.load(f)


def save(s):
    with open(STATE, "w") as f:
        json.dump(s, f, indent=1)


def git(*a, cwd=None, check=True):
    r = subprocess.run(["git", *a], cwd=cwd or ORIGIN, capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit(f"sim git {' '.join(a)}: {r.stderr}")
    return r.stdout.strip()


def tip(ref):
    r = subprocess.run(["git", "rev-parse", "-q", "--verify", f"refs/heads/{ref}"], cwd=ORIGIN, capture_output=True, text=True)
    return r.stdout.strip()


def log(s, line):
    s["log"].append(line)


def actor():
    return USERS.get(os.environ.get("GH_TOKEN", ""), "unknown")


def sync_pull_refs(s):
    for n, p in s["prs"].items():
        if p["state"] == "open" and tip(p["head"]):
            git("update-ref", f"refs/pull/{n}/head", tip(p["head"]))


def approved(p):
    last = {}
    for r in p["reviews"]:
        if r["user"] != "passer-by" and r["state"] in ("APPROVED", "CHANGES_REQUESTED", "DISMISSED"):
            last[r["user"]] = r["state"]
    v = list(last.values())
    return "APPROVED" in v and "CHANGES_REQUESTED" not in v


def statuses(s, sha):
    return s["statuses"].get(sha, [])


def verifier(s, sha):
    for st in statuses(s, sha):
        if st["context"] == "aes/verifier":
            return st["state"]
    return ""


def ci_green(s, sha):
    runs = s["checks"].get(sha, [])
    return bool(runs) and all(r["status"] == "completed" and r["conclusion"] == "success" for r in runs)


def conflicts(base, head):
    r = subprocess.run(["git", "merge-tree", "--write-tree", f"refs/heads/{base}", f"refs/heads/{head}"], cwd=ORIGIN, capture_output=True, text=True)
    return r.returncode == 1


def owned(base, files):
    """The files that need their owner's review: the base's CODEOWNERS, where the last line that matches wins."""
    r = subprocess.run(["git", "show", f"refs/heads/{base}:.github/CODEOWNERS"], cwd=ORIGIN, capture_output=True, text=True)
    rules = []
    for l in r.stdout.splitlines():
        parts = l.split("#")[0].split()
        if parts:
            pat = "^" + re.escape(parts[0].lstrip("/")).replace(r"\*", "[^/]*") + ("" if parts[0].endswith("/") else "(/|$)")
            rules.append((re.compile(pat), parts[1:]))
    return [f for f in files if next((o for rx, o in reversed(rules) if rx.search(f)), [])]


def changed(p):
    h = tip(p["head"]); mb = git("merge-base", f"refs/heads/{p['base']}", h)
    return [f for f in git("diff", "--name-only", mb, h).split("\n") if f]


def mergeable(s, p):
    h = tip(p["head"])
    why = []
    if not approved(p): why.append("not approved")
    # GitHub Actions is nobody's code owner: its approval never covers a file that has one (2.26.0).
    last = {r["user"]: r["state"] for r in p["reviews"] if r["state"] != "COMMENTED"}
    if last.get("owner") != "APPROVED" and p["user"] != "owner" and owned(p["base"], changed(p)): why.append("its code owner has not approved")
    if not ci_green(s, h): why.append("CI not green")
    if verifier(s, h) != "success": why.append("aes/verifier not success")
    if conflicts(p["base"], p["head"]): why.append("conflicts")
    return why


def do_merge(s, n, p, by):
    subprocess.run(["git", "fetch", "-q", "origin", "+refs/heads/*:refs/remotes/origin/*", "--prune"], cwd=WORK, check=True)
    git("checkout", "-q", "-f", "-B", p["base"], f"origin/{p['base']}", cwd=WORK)
    r = subprocess.run(["git", "merge", "--no-ff", "-q", "-m", f"Merge pull request #{n} from test/{p['head']}", f"origin/{p['head']}"], cwd=WORK, capture_output=True, text=True)
    if r.returncode != 0:
        git("merge", "--abort", cwd=WORK, check=False)
        return False
    git("push", "-q", "origin", f"HEAD:refs/heads/{p['base']}", cwd=WORK)
    p.update(state="closed", merged=True, auto=False)
    log(s, f"MERGED #{n} {p['head']} by {by}")
    mark_merged(s)
    return True


def mark_merged(s):
    # GitHub marks a PR merged when its head reaches its base by any push (a train's cars).
    for n, p in s["prs"].items():
        if p["state"] == "open" and tip(p["head"]) and tip(p["base"]):
            r = subprocess.run(["git", "merge-base", "--is-ancestor", tip(p["head"]), tip(p["base"])], cwd=ORIGIN)
            if r.returncode == 0 and tip(p["head"]) != tip(p["base"]):
                p.update(state="closed", merged=True, auto=False)
                log(s, f"MERGED #{n} {p['head']} (its commits reached {p['base']})")


def pr_json(s, n, p):
    h = tip(p["head"]) or p.get("last_sha", "")
    return {"number": int(n), "head": {"sha": h, "ref": p["head"], "repo": {"full_name": p.get("repo", "test/repo")}}, "base": {"ref": p["base"]},
            "state": p["state"], "merged": p["merged"], "auto_merge": ({"merge_method": "merge"} if p["auto"] else None),
            "labels": [{"name": l} for l in p["labels"]], "draft": p.get("draft", False), "user": {"login": p["user"]},
            "title": p.get("title", ""), "body": p.get("body", "")}


def out(data, jq):
    text = json.dumps(data)
    if jq:
        r = subprocess.run(["jq", "-r", jq], input=text, capture_output=True, text=True)
        if r.returncode != 0:
            sys.stderr.write(f"sim jq error: {r.stderr} for {jq}\n"); sys.exit(1)
        sys.stdout.write(r.stdout)
    else:
        print(text)


def fail(msg, code=1):
    sys.stderr.write(msg + "\n"); sys.exit(code)


# ---------------------------------------------------------------- gh api
def gh_api(s, args):
    method, fields, jq, silent, path = None, {}, None, False, None
    i = 0
    while i < len(args):
        a = args[i]
        if a in ("-X", "--method"): method = args[i + 1]; i += 2; continue
        if a in ("-f", "-F", "--raw-field", "--field"):
            k, _, v = args[i + 1].partition("=")
            if a in ("-F", "--field") and v.startswith("@"):   # like gh: -F key=@file reads the file
                with open(v[1:]) as fh: v = fh.read()
            fields[k] = v; i += 2; continue
        if a == "--jq": jq = args[i + 1]; i += 2; continue
        if a == "--silent": silent = True; i += 1; continue
        if a == "--paginate": i += 1; continue
        if path is None: path = a
        i += 1
    method = method or ("POST" if fields else "GET")
    if path.startswith("repos//"): rest = path[len("repos//"):]
    else:
        m = re.match(r"repos/[^/]+/[^/]+/(.*)", path)
        rest = m.group(1) if m else path
    rest, _, query = rest.partition("?")
    seg = rest.split("/")
    who = actor()
    res = None
    if seg[0] == "pulls" and len(seg) == 1:
        st = re.search(r"state=(\w+)", query)
        res = [pr_json(s, n, p) for n, p in sorted(s["prs"].items(), key=lambda x: int(x[0]))
               if not st or st.group(1) == "all" or p["state"] == st.group(1)]
    elif seg[0] == "pulls":
        n = seg[1]; p = s["prs"].get(n) or fail(f"HTTP 404: no PR {n}")
        if len(seg) == 2:
            res = pr_json(s, n, p)
        elif seg[2] == "reviews" and len(seg) == 3:
            res = [{"id": r["id"], "user": {"login": r["user"]}, "state": r["state"],
                    "author_association": "OWNER" if r["user"] == "owner" else "NONE"} for r in p["reviews"]]
        elif seg[2] == "reviews" and seg[4] == "dismissals":
            for r in p["reviews"]:
                if str(r["id"]) == seg[3]: r["state"] = "DISMISSED"; log(s, f"DISMISS #{n} review {r['id']} by {who}")
            res = {}
        elif seg[2] == "commits":
            h = tip(p["head"])
            shas = git("rev-list", "--reverse", f"refs/heads/{p['base']}..{h}").split() if h else []
            res = [{"sha": x} for x in shas]
        elif seg[2] == "files":
            res = [{"filename": f} for f in changed(p)]
        elif seg[2] == "update-branch":
            if s.get("fail", {}).pop("update", None): save(s); fail("HTTP 422: refusing to allow a GitHub App to create or update workflow")
            if conflicts(p["base"], p["head"]): fail("HTTP 422: merge conflict between base and head")
            subprocess.run(["git", "fetch", "-q", "origin", "+refs/heads/*:refs/remotes/origin/*"], cwd=WORK, check=True)
            git("checkout", "-q", "-f", "-B", p["head"], f"origin/{p['head']}", cwd=WORK)
            git("merge", "-q", "--no-ff", "-m", f"Merge branch '{p['base']}' into {p['head']}", f"origin/{p['base']}", cwd=WORK)
            git("push", "-q", "origin", f"HEAD:refs/heads/{p['head']}", cwd=WORK)
            log(s, f"UPDATE-BRANCH #{n} by {who}")
            res = {}
    elif seg[0] == "commits":
        sha = seg[1]
        if seg[2] == "status":
            res = {"statuses": statuses(s, sha)}
        elif seg[2] == "check-runs":
            res = {"check_runs": s["checks"].get(sha, [])}
        elif seg[2] == "pulls":
            res = [pr_json(s, n, p) for n, p in s["prs"].items() if tip(p["head"]) == sha]
    elif seg[0] == "statuses":
        sha = seg[1]
        lst = [x for x in statuses(s, sha) if x["context"] != fields["context"]]
        s["statuses"][sha] = [{"context": fields["context"], "state": fields["state"], "description": fields.get("description", "")}] + lst
        log(s, f"STATUS {sha[:7]} {fields['context']}={fields['state']} by {who}")
        res = {}
    elif seg[0] == "issues" and seg[1] == "comments":
        for p in s["prs"].values():
            for c in p["comments"]:
                if str(c["id"]) == seg[2]: c["body"] = fields["body"]; log(s, f"EDIT-COMMENT {c['id']}")
        res = {}
    elif seg[0] == "issues" and method == "POST":
        p = s["prs"][seg[1]]; s["next_id"] += 1
        p["comments"].append({"id": s["next_id"], "body": fields["body"]}); log(s, f"COMMENT #{seg[1]} by {who}")
        res = {"id": s["next_id"]}
    elif seg[0] == "issues":
        p = s["prs"][seg[1]]
        res = [{"id": c["id"], "body": c["body"]} for c in p["comments"]]
    elif seg[0] == "actions" and seg[1] == "runs":
        res = {"workflow_runs": []}     # no workflow is queued: only the check runs count
    elif rest == "installation/repositories":   # what the app is installed on (gh-app-token.sh --reaches)
        res = {"repositories": [{"full_name": x} for x in s.get("installed", ["test/repo"])]}
    elif re.fullmatch(r"repos/[^/]+/[^/]+", rest): res = {"default_branch": s.get("default_branch", "dev")}
    elif rest == "actions/permissions/workflow":
        if s.get("not_admin"): fail("HTTP 403: Must have admin rights to Repository.")
        s["actions_can_approve"] = fields.get("can_approve_pull_request_reviews") == "true"; log(s, f"ACTIONS-CAN-APPROVE by {who}"); res = {}
    elif seg[0] == "rules":
        res = [{"type": "merge_queue"}] if s.get("merge_queue") else []
    elif seg[0] == "git" and seg[1] == "refs" and method == "DELETE":
        ref = "/".join(seg[3:])
        git("update-ref", "-d", f"refs/heads/{ref}")
        log(s, f"DELETE-BRANCH {ref} by {who}")
        res = {}
    else:
        fail(f"sim: unknown api path {path}")
    save(s)
    if not silent: out(res, jq)


# ---------------------------------------------------------------- gh pr …
def opt(args, name, default=None):
    return args[args.index(name) + 1] if name in args else default


def gh_pr(s, args):
    sub = args[0]; who = actor()
    if sub == "list":
        base, state, label, head = opt(args, "--base"), opt(args, "--state", "open"), opt(args, "--label"), opt(args, "--head")
        res = []
        for n, p in sorted(s["prs"].items(), key=lambda x: int(x[0])):
            pst = "merged" if p["merged"] else p["state"]
            if base and p["base"] != base: continue
            if state != "all" and pst != state: continue
            if label and label not in p["labels"]: continue
            if head and p["head"] != head: continue
            res.append({"number": int(n), "headRefName": p["head"], "headRefOid": tip(p["head"]) or p.get("last_sha", ""),
                        "labels": [{"name": l} for l in p["labels"]], "autoMergeRequest": ({} if p["auto"] else None),
                        "state": pst.upper(), "url": f"https://github.com/test/repo/pull/{n}"})
        out(res, opt(args, "--jq"))
        return
    if sub == "create":
        n = str(s["next"]); s["next"] += 1
        s["prs"][n] = new_pr(opt(args, "--head"), opt(args, "--base"), who, opt(args, "--title", ""))
        log(s, f"CREATE #{n} {opt(args, '--head')} by {who}")
        save(s); print(f"https://github.com/test/repo/pull/{n}"); return
    n = args[1]; p = s["prs"].get(n) or fail(f"no PR {n}")
    if sub == "merge":
        if "--disable-auto" in args:
            if p["auto"]: log(s, f"AUTO-OFF #{n} by {who}")
            p["auto"] = False; save(s); return
        f = s.get("fail", {}).pop("merge", None)
        if f: save(s); fail(f)
        if p["state"] != "open": fail("pull request is closed")
        why = mergeable(s, p)
        if "--auto" in args:
            if not why: fail("GraphQL: Pull request is in clean status (enablePullRequestAutoMerge)")
            if not p["auto"]: log(s, f"AUTO-ON #{n} by {who}")
            p["auto"] = True; save(s); return
        if why: fail(f"cannot merge #{n}: {', '.join(why)}")
        do_merge(s, n, p, who); save(s); return
    if sub == "edit":
        for a, b in zip(args, args[1:]):
            if a == "--add-label" and b not in p["labels"]: p["labels"].append(b); log(s, f"LABEL+ #{n} {b} by {who}")
            if a == "--remove-label" and b in p["labels"]: p["labels"].remove(b); log(s, f"LABEL- #{n} {b}")
            if a == "--body": p["body"] = b
        save(s); return
    if sub == "comment":
        s["next_id"] += 1
        p["comments"].append({"id": s["next_id"], "body": opt(args, "--body")})
        log(s, f"COMMENT #{n} by {who}: {opt(args, '--body')[:70]!r}")
        save(s); return
    if sub == "review":
        if who == p["user"]: fail("GraphQL: Can not approve your own pull request")
        if who == "github-actions[bot]" and not s.get("actions_can_approve", True): fail("GraphQL: GitHub Actions is not permitted to approve pull requests.")
        s["next_id"] += 1
        p["reviews"].append({"id": s["next_id"], "user": who, "state": "APPROVED"})
        log(s, f"APPROVE #{n} by {who}")
        save(s); return
    if sub == "close":
        p["state"] = "closed"; p["last_sha"] = tip(p["head"])
        log(s, f"CLOSE #{n} by {who}")
        if "--delete-branch" in args: git("update-ref", "-d", f"refs/heads/{p['head']}", check=False)
        save(s); return
    if sub == "view" and "--json" in args:   # gh's own words: OPEN, CLOSED, MERGED
        out({**pr_json(s, n, p), "state": "MERGED" if p["merged"] else p["state"].upper()}, opt(args, "--jq")); return
    if sub == "view":
        out(pr_json(s, n, p), opt(args, "--jq")); return
    fail(f"sim: gh pr {sub} not simulated")


def new_pr(head, base, user, title=""):
    return {"head": head, "base": base, "state": "open", "merged": False, "auto": False, "labels": [], "reviews": [],
            "comments": [], "user": user, "title": title}


def gh_main(argv):
    s = load(); sync_pull_refs(s); save(s)
    if not argv: fail("gh: no command")
    c = argv[0]
    if c == "api": gh_api(s, argv[1:])
    elif c == "pr": gh_pr(s, argv[1:])
    elif c == "label": return
    elif c == "auth":   # the person's own session
        if argv[1] == "token": print("human")
    elif c == "variable": print(s.get("variables", {}).get(argv[2]) or fail("variable not found"))
    elif c == "issue":
        n = argv[2]; p = s["prs"][n]
        for a, b in zip(argv, argv[1:]):
            if a == "--add-label" and b not in p["labels"]: p["labels"].append(b); log(s, f"LABEL+ #{n} {b}")
            if a == "--remove-label" and b in p["labels"]: p["labels"].remove(b); log(s, f"LABEL- #{n} {b}")
        save(s)
    elif c == "workflow": log(s, f"WORKFLOW {' '.join(argv[1:])}"); save(s)
    else: fail(f"sim: gh {c} not simulated")


# ---------------------------------------------------------------- the test's hand
def admin(argv):
    s = load(); c = argv[0]
    if c == "open":      # open <head> <base> [user]
        n = str(s["next"]); s["next"] += 1
        s["prs"][n] = new_pr(argv[1], argv[2], USERS.get(argv[3] if len(argv) > 3 else "app"))
        sync_pull_refs(s); save(s); print(n); return
    if c == "approve":   # approve <N> [who]
        p = s["prs"][argv[1]]; s["next_id"] += 1
        p["reviews"].append({"id": s["next_id"], "user": USERS[argv[2] if len(argv) > 2 else "human"], "state": "APPROVED"})
        save(s); return
    if c == "review":    # review <N> <APPROVED|CHANGES_REQUESTED|COMMENTED> [who]
        p = s["prs"][argv[1]]; s["next_id"] += 1
        p["reviews"].append({"id": s["next_id"], "user": USERS[argv[3] if len(argv) > 3 else "human"], "state": argv[2]})
        save(s); return
    if c == "label":     # label <N> <name> | -<name>
        p = s["prs"][argv[1]]
        if argv[2].startswith("-"): p["labels"] = [l for l in p["labels"] if l != argv[2][1:]]
        else: p["labels"].append(argv[2])
        save(s); return
    if c == "ci":        # ci <branch|sha> success|failure|running [name]
        sha = tip(argv[1]) or argv[1]
        name = argv[3] if len(argv) > 3 else "aes"
        runs = [r for r in s["checks"].get(sha, []) if r["name"] != name]
        st = argv[2]
        runs.append({"id": s["next_id"], "name": name, "status": "in_progress" if st == "running" else "completed", "conclusion": None if st == "running" else st,
                     "html_url": f"https://github.com/test/repo/runs/{s['next_id']}"}); s["next_id"] += 1
        s["checks"][sha] = runs; save(s); print(sha); return
    if c == "pass":      # pass <branch|sha>: the verifier's PASS (aes-verified.sh)
        sha = tip(argv[1]) or argv[1]
        s["statuses"][sha] = [{"context": "aes/verifier", "state": "success", "description": "PASS"}] + [x for x in statuses(s, sha) if x["context"] != "aes/verifier"]
        save(s); print(sha); return
    if c == "tick":      # GitHub by itself: auto-merge when mergeable
        sync_pull_refs(s)
        for n, p in sorted(s["prs"].items(), key=lambda x: int(x[0])):
            if p["state"] == "open" and p["auto"] and not mergeable(s, p):
                do_merge(s, n, p, "auto-merge")
        mark_merged(s); save(s); return
    if c == "set":       # set <key> <json>
        s[argv[1]] = json.loads(argv[2]); save(s); return
    if c == "fail":      # fail <merge|update> <message>
        s.setdefault("fail", {})[argv[1]] = argv[2]; save(s); return
    if c == "get":       # get <jq> over the state
        out(s, argv[1]); return
    fail(f"sim: unknown command {c}")


if __name__ == "__main__":
    if os.path.basename(sys.argv[0]) == "gh":
        gh_main(sys.argv[1:])
    else:
        admin(sys.argv[1:])
