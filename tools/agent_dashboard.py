"""Read-only dashboard: what Claude Code and Codex are doing, side by side.

    python tools/agent_dashboard.py            # http://127.0.0.1:8770, Ctrl+C to stop

It only reads: git state of the main checkout and of every extra git worktree (Codex works in
its own, see docs/AI_TEAM.md), the handoff briefs in docs/handoff/, the newest Codex run logs in
.agent-logs/ (codex exec output is written there), and whether a `codex exec` / `codex review`
process is running. Nothing is written, nothing leaves this machine. The page refreshes itself.
"""
import json
import pathlib
import re
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOGS = ROOT / ".agent-logs"
HANDOFF = ROOT / "docs" / "handoff"
PORT = 8770
RECENT_SECONDS = 15 * 60  # files touched this recently count as "being worked on"
LOG_TAIL_LINES = 40


def git(cwd: pathlib.Path, *args: str) -> str:
    try:
        out = subprocess.run(
            ["git", *args], cwd=cwd, capture_output=True, text=True, encoding="utf-8",
            errors="replace", timeout=10,
        )
        return out.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return ""


def worktrees() -> list[dict]:
    """[{path, branch}] for every worktree, main checkout first."""
    trees, cur = [], {}
    for line in git(ROOT, "worktree", "list", "--porcelain").splitlines():
        if line.startswith("worktree "):
            if cur:
                trees.append(cur)
            cur = {"path": line[9:], "branch": "(detached)"}
        elif line.startswith("branch "):
            cur["branch"] = line[7:].removeprefix("refs/heads/")
    if cur:
        trees.append(cur)
    return trees


def recent_files(path: pathlib.Path, status: str) -> list[dict]:
    """Changed files (from git status) with how long ago each was last written."""
    now = time.time()
    files = []
    for line in status.splitlines():
        name = line[3:].strip().strip('"')
        if " -> " in name:
            name = name.split(" -> ", 1)[1]
        p = path / name
        try:
            age = now - p.stat().st_mtime
        except OSError:
            age = None
        files.append({"code": line[:2], "name": name, "age": age})
    files.sort(key=lambda f: f["age"] if f["age"] is not None else 1e12)
    return files


def tree_state(t: dict, base_branch: str) -> dict:
    path = pathlib.Path(t["path"])
    status = git(path, "status", "--short", "--untracked-files=all")
    state = {
        "path": t["path"],
        "branch": t["branch"],
        "head": git(path, "log", "-1", "--format=%h %s (%cr)"),
        "files": recent_files(path, status),
        "commits": git(path, "log", "-8", "--format=%h|%an|%cr|%s").splitlines(),
    }
    if base_branch and t["branch"] != base_branch:
        state["ahead"] = git(path, "rev-list", "--count", f"{base_branch}..HEAD")
    else:
        upstream = git(path, "rev-list", "--left-right", "--count", "@{upstream}...HEAD")
        if upstream:
            behind, ahead = upstream.split()
            state["vsRemote"] = f"{ahead} ahead, {behind} behind origin"
    return state


def handoffs() -> list[dict]:
    out = []
    for f in sorted(HANDOFF.glob("*.md"), key=lambda p: p.stat().st_mtime, reverse=True):
        text = f.read_text(encoding="utf-8", errors="replace")
        first = next((l for l in text.splitlines() if l.startswith("Task:")), "")
        out.append({
            "name": f.name,
            "task": first.removeprefix("Task:").strip(),
            "reported": "## Codex report" in text,
            "age": time.time() - f.stat().st_mtime,
        })
    return out


def logs() -> list[dict]:
    if not LOGS.exists():
        return []
    out = []
    for f in sorted(LOGS.glob("*.log"), key=lambda p: p.stat().st_mtime, reverse=True)[:3]:
        lines = f.read_text(encoding="utf-8", errors="replace").splitlines()
        out.append({"name": f.name, "age": time.time() - f.stat().st_mtime, "tail": lines[-LOG_TAIL_LINES:]})
    return out


_proc_cache = {"t": 0.0, "value": []}
JOB_RE = re.compile(r"codex(?:\.exe|\.js)?\"?\s+(?:-\S+\s+(?:\"[^\"]*\"|\S+)\s+)*(exec|review)(?=\s|$)", re.IGNORECASE)


def scan_codex_jobs() -> list[str]:
    """Command lines of running `codex exec` / `codex review` jobs (slow: a process listing)."""
    jobs = []
    if sys.platform == "win32":
        ps = (
            "Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'codex*' -or $_.Name -eq 'node.exe' } | "
            "ForEach-Object { $_.CommandLine }"
        )
        try:
            out = subprocess.run(
                ["powershell.exe", "-NoProfile", "-Command", ps], capture_output=True, text=True,
                encoding="utf-8", errors="replace", timeout=10,
            ).stdout
        except (OSError, subprocess.TimeoutExpired):
            out = ""
        for line in out.splitlines():
            # A task run is `codex exec ...` / `codex review ...`; the desktop app's own
            # background services (`exec-server`, `app-server`) are not jobs.
            m = JOB_RE.search(line)
            if m:
                jobs.append(f"codex {m.group(1)}{line[m.end():][:240]}")
    return jobs


def watch_codex_jobs():
    """Background thread: refresh the job list every few seconds, so page loads stay fast."""
    while True:
        _proc_cache.update(t=time.time(), value=scan_codex_jobs())
        time.sleep(4)


def codex_jobs() -> list[str]:
    return _proc_cache["value"]


def snapshot() -> dict:
    trees = worktrees()
    main = trees[0] if trees else {"path": str(ROOT), "branch": ""}
    return {
        "time": time.strftime("%H:%M:%S"),
        "claude": tree_state(main, ""),
        "codex": [tree_state(t, main["branch"]) for t in trees[1:]],
        "codexJobs": codex_jobs(),
        "handoffs": handoffs(),
        "logs": logs(),
    }


PAGE = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Agent dashboard: Bomb Rush</title>
<style>
:root { color-scheme: light dark; --bg:#f6f5f2; --card:#fff; --ink:#1d2430; --muted:#6b7280; --line:#e3e0da;
  --claude:#c2672c; --codex:#2563eb; --ok:#15803d; --warn:#b45309; }
@media (prefers-color-scheme: dark) { :root { --bg:#16191f; --card:#1f232b; --ink:#e6e8ec; --muted:#9aa3af; --line:#2e333d; } }
* { box-sizing:border-box } body { margin:0; font:14px/1.45 system-ui, sans-serif; background:var(--bg); color:var(--ink) }
header { display:flex; gap:12px; align-items:baseline; padding:14px 20px; border-bottom:1px solid var(--line) }
header h1 { font-size:17px; margin:0 } header .t { color:var(--muted); font-size:12px }
main { display:grid; grid-template-columns:1fr 1fr; gap:16px; padding:16px 20px }
@media (max-width:900px) { main { grid-template-columns:1fr } }
section { background:var(--card); border:1px solid var(--line); border-radius:10px; padding:14px 16px; min-width:0 }
h2 { font-size:15px; margin:0 0 4px; display:flex; gap:8px; align-items:center }
h2 .dot { width:10px; height:10px; border-radius:50% } .claude .dot { background:var(--claude) } .codex .dot { background:var(--codex) }
h3 { font-size:12px; text-transform:uppercase; letter-spacing:.04em; color:var(--muted); margin:14px 0 6px }
.sub { color:var(--muted); font-size:12px; overflow-wrap:anywhere }
.pill { font-size:12px; padding:1px 8px; border-radius:999px; border:1px solid var(--line) }
.run { color:var(--ok); border-color:var(--ok) } .idle { color:var(--muted) } .wait { color:var(--warn); border-color:var(--warn) }
ul { list-style:none; margin:0; padding:0 } li { padding:3px 0; border-bottom:1px dashed var(--line); overflow-wrap:anywhere }
li:last-child { border-bottom:0 } code, pre { font:12px/1.4 ui-monospace, Consolas, monospace }
.age { color:var(--muted); font-size:12px; float:right; margin-left:8px } .fresh { color:var(--ok) }
pre { background:var(--bg); border:1px solid var(--line); border-radius:6px; padding:8px; max-height:320px; overflow:auto; white-space:pre-wrap; margin:0 }
.empty { color:var(--muted); font-style:italic }
</style></head><body>
<header><h1>Agent dashboard</h1><span class="t" id="t">loading...</span></header>
<main><section class="claude" id="claude"></section><section class="codex" id="codex"></section></main>
<script>
const esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const ago = s => s == null ? "" : s < 60 ? Math.round(s) + "s ago" : s < 3600 ? Math.round(s/60) + "m ago" : Math.round(s/3600) + "h ago";
const files = list => list.length ? "<ul>" + list.slice(0, 15).map(f =>
  `<li><code>${esc(f.code)}</code> ${esc(f.name)}<span class="age ${f.age != null && f.age < 900 ? "fresh" : ""}">${ago(f.age)}</span></li>`).join("") + "</ul>"
  : '<p class="empty">No uncommitted changes.</p>';
const commits = list => list.length ? "<ul>" + list.map(c => { const [h, a, w, ...s] = c.split("|");
  return `<li><code>${esc(h)}</code> ${esc(s.join("|"))}<span class="age">${esc(a)}, ${esc(w)}</span></li>`; }).join("") + "</ul>" : '<p class="empty">None.</p>';
function render(d) {
  document.getElementById("t").textContent = "updated " + d.time + " (every 3 s; read-only)";
  const c = d.claude;
  const recentClaude = c.files.filter(f => f.age != null && f.age < 900).length;
  document.getElementById("claude").innerHTML =
    `<h2><span class="dot"></span>Claude Code <span class="pill ${recentClaude ? "run" : "idle"}">${recentClaude ? "editing" : "no recent edits"}</span></h2>
     <div class="sub">${esc(c.path)} on <b>${esc(c.branch)}</b>${c.vsRemote ? " | " + esc(c.vsRemote) : ""}</div>
     <h3>Uncommitted changes (newest first)</h3>${files(c.files)}
     <h3>Recent commits</h3>${commits(c.commits)}
     <h3>Handoff briefs</h3>${d.handoffs.length ? "<ul>" + d.handoffs.map(h =>
       `<li><b>${esc(h.name)}</b> <span class="pill ${h.reported ? "run" : "wait"}">${h.reported ? "Codex reported" : "waiting for Codex"}</span><span class="age">${ago(h.age)}</span><div class="sub">${esc(h.task)}</div></li>`).join("") + "</ul>"
       : '<p class="empty">No briefs.</p>'}`;
  const jobs = d.codexJobs;
  let html = `<h2><span class="dot"></span>Codex <span class="pill ${jobs.length ? "run" : "idle"}">${jobs.length ? jobs.length + " job running" : "idle"}</span></h2>`;
  if (jobs.length) html += "<h3>Running</h3><ul>" + jobs.map(j => `<li><code>${esc(j)}</code></li>`).join("") + "</ul>";
  if (!d.codex.length) html += '<p class="empty">No Codex worktree right now (Claude creates one per task: ../robloxgame-codex).</p>';
  for (const w of d.codex) html +=
    `<h3>Worktree</h3><div class="sub">${esc(w.path)} on <b>${esc(w.branch)}</b>${w.ahead ? " | " + esc(w.ahead) + " commits ahead of the working branch" : ""}</div>
     <h3>Uncommitted changes</h3>${files(w.files)}<h3>Branch commits</h3>${commits(w.commits.slice(0, 5))}`;
  html += "<h3>Latest Codex logs (.agent-logs)</h3>" + (d.logs.length ? d.logs.map(l =>
    `<div class="sub"><b>${esc(l.name)}</b>, written ${ago(l.age)}</div><pre>${esc(l.tail.join("\\n"))}</pre>`).join("") : '<p class="empty">No logs yet.</p>');
  document.getElementById("codex").innerHTML = html;
}
async function tick() {
  try { render(await (await fetch("/api/state")).json()); }
  catch (e) { document.getElementById("t").textContent = "dashboard server not reachable"; }
}
tick(); setInterval(tick, 3000);
</script></body></html>"""


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/api/state":
            body = json.dumps(snapshot()).encode("utf-8")
            ctype = "application/json"
        elif self.path in ("/", "/index.html"):
            body = PAGE.encode("utf-8")
            ctype = "text/html; charset=utf-8"
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def main():
    threading.Thread(target=watch_codex_jobs, daemon=True).start()
    server = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    print(f"agent dashboard on http://127.0.0.1:{PORT} (read-only; Ctrl+C to stop)", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
