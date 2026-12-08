#!/usr/bin/env python3
"""Hook Claude Code → Clockifai (plans/10-suivi-claude-code.md, §6.1, D6, D7, D13, D17).

Lit l'événement du hook sur stdin et n'en garde que la liste blanche (D6) : session, dépôt, branche, dossier,
durée de l'outil. Jamais le prompt, les entrées ou sorties des outils, ni la transcription, sauf l'objectif, l'étape
et le ticket du client que Claude passe à l'outil `set_current_task` du plugin (D18, plans 16 et 19), et le fichier du
plan qu'il désigne par l'outil `save_plan` (plans/23-fiche-de-tache.md, lot 3) : ce fichier seulement, lu sur le poste
et envoyé si le workspace accepte les plans de Claude (le hook le demande au serveur juste avant). La commande d'un
outil Bash est lue sur le poste pour y repérer un `git commit` (D13), jamais envoyée. La transcription est lue sur le
poste pour en tirer l'usage de l'API (D17) : seuls partent des totaux par modèle, effort et vitesse, jamais le texte
des messages.

N'écrit sur stdout (que Claude Code ajoute au contexte) qu'au démarrage d'une session : sur un projet facturé par
ticket, quand le serveur le demande, la consigne de demander le ticket (plans/19-tickets-clients.md), un texte fixe du
plugin où seul le nom du projet vient du serveur ; sur un poste pas encore connecté, le lien qui le connecte
(plans/21-installation-simple-du-plugin.md), dans un texte fixe lui aussi. Sort toujours avec le code 0.
Adresse : celle que l'instance écrit dans plugin.json (metadata.url). Jeton : le fichier `token` du dossier du plugin,
retiré une fois le lien validé. CLAUDE_PLUGIN_OPTION_* (postes réglés avant le plan 21) et CLOCKIFAI_URL,
CLOCKIFAI_TOKEN restent lus.
Python 3.9 et bibliothèque standard seulement : c'est le python3 livré avec macOS.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path

try:
    import fcntl
except ImportError:  # Windows : pas de verrou, au mieux
    fcntl = None

HTTP_TIMEOUT = 2                 # secondes par requête : SessionStart, synchrone, retarde la première réponse
TOOL_EVERY = 60                  # un agent_tool par minute et par session (D7.3)
LONG_TOOL_MS = 60_000            # un outil long part toujours : il peut prolonger l'entrée (D7.6)
UNCLAIMED_AFTER = 600            # commits que nulle session ne revendique : envoyés sans session (D13)
CLAIM_SLACK = 5                  # secondes : horloge du commit arrondie, début de commande estimé
COMMITS_MAX = 20
SPOOL_MAX = 5000                 # lignes
SPOOL_MAX_AGE = 6.5 * 86400      # le serveur refuse au-delà de 7 jours
SPOOL_WAITING_MAX = 5_000_000    # octets de file locale pour un poste pas encore connecté
LINK_REUSE = 120                 # secondes : un lien sur le point d'expirer est remplacé
BATCH = 200
COMMIT_NS = uuid.NAMESPACE_URL   # id d'un commit : uuid5(NAMESPACE_URL, "clockifai:commit:<remote_key>:<sha>")
USAGE_SLOT = 300                 # usage IA cumulé par tranche de 5 minutes de la transcription (D17)
USAGE_SEEN_MAX = 200             # derniers message.id comptés, par transcription : une réponse tient sur plusieurs lignes
USAGE_READ_MAX = 50_000_000      # octets lus au plus par appel (première lecture d'une longue session)
USAGE_HOOKS = ("Stop", "SubagentStop", "SessionEnd")

# Outil du serveur MCP du plugin (clockifai_mcp.py) : Claude y nomme la tâche du sujet en cours (D18).
# Claude Code le nomme mcp__plugin_<plugin>_<serveur>__set_current_task.
TASK_TOOL = re.compile(r"^mcp__plugin_clockifai_[\w-]+__set_current_task$")
# Plan validé (plans/23-fiche-de-tache.md, lot 3) : Claude ne passe que le chemin, le hook lit le fichier.
PLAN_TOOL = re.compile(r"^mcp__plugin_clockifai_[\w-]+__save_plan$")
PLAN_MAX = 200_000               # octets, comme le serveur
PLAN_TITLE_MAX = 120
PLAN_PATH_MAX = 1000
TASK_NAME_MAX = 80
TICKET_MAX = 500                 # URL d'un ticket client (plans/19-tickets-clients.md)
PROJECT_NAME_MAX = 80
ASK_TICKET = (
    "Clockifai : ce dépôt est rattaché au projet « {project} », facturé par ticket. Si le premier message de "
    "l'utilisateur ne donne pas le ticket du client (adresse Jira, Linear ou GitHub, ou clé comme ENG-123), "
    "demande-le-lui en une phrase avant de commencer ; s'il n'y en a pas, continue sans. Passe le ticket à l'outil "
    "set_current_task (`ticket`, et `ticket_title`, un titre court tiré de son message ou du ticket)."
)

# Poste pas encore connecté : le lien va à l'utilisateur, et à Claude qui le lui donne si ce message ne s'affiche pas.
CONNECT_MESSAGE = "Clockifai : ouvrez ce lien pour connecter ce poste (valable 10 minutes) : {link}"
CONNECT_CONTEXT = (
    "Clockifai n'est pas encore connecté sur ce poste : le temps de cette session n'y sera enregistré qu'une fois le "
    "lien validé. Au début de ta prochaine réponse, donne ce lien à l'utilisateur en une phrase, puis réponds "
    "normalement : {link} (valable 10 minutes)."
)
LINK_URL = re.compile(r"""^https?://[^\s<>"'`]{1,300}$""")

KINDS = {"SessionStart": "session_start", "UserPromptSubmit": "prompt", "PostToolUse": "agent_tool",
         "Stop": "agent_stop", "SubagentStop": "agent_stop", "Notification": "agent_wait",
         "SessionEnd": "session_end"}

# git [options] commit|merge|cherry-pick|revert|am|rebase : les commandes qui créent des commits (D13).
_GIT_OPT = r"""(?:\s+(?:-C\s+(?:"[^"]*"|'[^']*'|\S+)|-c\s+\S+|--[\w-]+(?:=\S+)?|-[A-Za-z]))"""
GIT_WRITE = re.compile(r"(?:^|[\s;&|(`/])git(" + _GIT_OPT + r"*)\s+(?:commit|merge|cherry-pick|revert|am|rebase)(?![\w-])")
_GIT_DIR = re.compile(r"""-C\s+("[^"]*"|'[^']*'|\S+)""")
_SCP = re.compile(r"^(?:[^@/:]+@)?([^/:]+):(?!//)(.+)$")


def cache_dir() -> Path:
    return Path(os.environ.get("CLOCKIFAI_CACHE_DIR") or Path.home() / ".cache" / "clockifai")


def log_error(message: str) -> None:
    """Journal local des échecs (jamais le contenu des événements)."""
    try:
        path = cache_dir() / "hook.log"
        path.parent.mkdir(parents=True, exist_ok=True)
        if path.exists() and path.stat().st_size > 100_000:
            path.write_text("")
        with path.open("a", encoding="utf-8") as f:
            f.write(f"{datetime.now(timezone.utc).isoformat(timespec='seconds')} {message}\n")
    except OSError:
        pass


def default_url() -> str | None:
    """Adresse de l'instance, qu'elle écrit dans le plugin.json qu'elle distribue."""
    root = os.environ.get("CLAUDE_PLUGIN_ROOT")
    base = Path(root) if root else Path(__file__).resolve().parent.parent
    try:
        manifest = json.loads((base / ".claude-plugin" / "plugin.json").read_text(encoding="utf-8"))
        return manifest["metadata"]["url"] or None
    except (OSError, ValueError, KeyError, TypeError):
        return None


def iso(ts: float) -> str:
    return datetime.fromtimestamp(ts, timezone.utc).isoformat(timespec="milliseconds")


def _key(text: str) -> str:
    return hashlib.sha1(text.encode()).hexdigest()[:20]


class _Locked:
    """Fichier JSON d'état, verrouillé le temps de le lire et de le réécrire."""

    def __init__(self, path: Path):
        self.path = path

    def __enter__(self) -> dict:
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self.f = open(self.path, "a+", encoding="utf-8")
        if fcntl:
            fcntl.flock(self.f, fcntl.LOCK_EX)
        self.f.seek(0)
        try:
            self.state = json.loads(self.f.read() or "{}")
        except ValueError:
            self.state = {}
        return self.state

    def __exit__(self, *exc) -> None:
        if exc[0] is None:
            self.f.seek(0)
            self.f.truncate()
            self.f.write(json.dumps(self.state))
            self.f.flush()
        self.f.close()


# ---------------------------------------------------------------- git
def git(cwd: str, *args: str) -> str | None:
    env = dict(os.environ, GIT_OPTIONAL_LOCKS="0", GIT_TERMINAL_PROMPT="0", LC_ALL="C")
    try:
        out = subprocess.run(["git", "-C", cwd, *args], check=False, capture_output=True, encoding="utf-8",
                             errors="replace", timeout=3, env=env)
    except (OSError, subprocess.SubprocessError):
        return None
    return out.stdout.strip() if out.returncode == 0 else None


def normalize_remote(url: str | None) -> str | None:
    """URL distante → `hôte/chemin` sans protocole, utilisateur, port ni `.git`, en minuscules (D9, plan 09 P3)."""
    url = (url or "").strip()
    if not url:
        return None
    if "://" in url:
        parts = urllib.parse.urlsplit(url)
        if parts.scheme == "file" or not parts.hostname:
            return None
        host, path = parts.hostname, parts.path
    else:
        m = _SCP.match(url)
        if not m or len(m.group(1)) == 1:  # chemin local, ou lecteur Windows « C: »
            return None
        host, path = m.group(1), m.group(2)
    path = path.strip("/")
    if path.endswith(".git"):
        path = path[:-4].rstrip("/")
    return f"{host}/{path}".lower() if path else None


def repo_info(cwd: str) -> dict:
    """Racine du dossier de travail, clé du dépôt et branche. Les worktrees d'un dépôt partagent la clé."""
    out = git(cwd, "rev-parse", "--show-toplevel", "--git-common-dir")
    if not out or len(out.splitlines()) < 2:
        return {"root": None, "remote_key": "local:" + (Path(cwd).name or "racine"), "branch": None}
    root, common = out.splitlines()[:2]
    common = os.path.normpath(os.path.join(cwd, common))
    main = Path(common).parent.name if Path(common).name == ".git" else Path(common).name.removesuffix(".git")
    remote = git(cwd, "config", "--get", "remote.origin.url")
    if remote is None:
        first = (git(cwd, "remote") or "").splitlines()
        remote = git(cwd, "config", "--get", f"remote.{first[0]}.url") if first else None
    return {"root": root, "remote_key": normalize_remote(remote) or f"local:{main}",
            "branch": git(cwd, "symbolic-ref", "--short", "-q", "HEAD")}


def git_write_dirs(command: str, cwd: str) -> list[str]:
    """Dossiers où la commande crée des commits (`git -C …` compris) ; liste vide si elle n'en crée pas."""
    dirs = []
    for m in GIT_WRITE.finditer(command or ""):
        targets = [t.strip("'\"") for t in _GIT_DIR.findall(m.group(1))]
        path = cwd
        for t in targets:
            path = os.path.join(path, os.path.expanduser(t))
        dirs.append(os.path.normpath(path))
    return list(dict.fromkeys(dirs))


def _log_commits(root: str, since_head: str | None) -> list[dict]:
    fmt = "--format=%H%x1f%ct%x1f%aI%x1f%ae%x1f%s%x1e"
    out = git(root, "log", fmt, "-n", "100", f"{since_head}..HEAD") if since_head else None
    if out is None:  # premier commit vu, ou dernier HEAD disparu (gc) : on s'en remet au filtre de date
        out = git(root, "log", fmt, "-n", "100", "HEAD")
    commits = []
    for record in (out or "").split("\x1e"):
        fields = record.strip("\n").split("\x1f")
        if len(fields) == 5 and fields[0]:
            commits.append({"sha": fields[0], "ct": int(fields[1]), "authored_at": fields[2],
                            "email": fields[3], "subject": fields[4][:200]})
    return commits


def commit_events(cwd: str, info: dict, session_id: str | None, claim: bool, cmd_started: float | None,
                  now: float) -> list[dict]:
    """Commits nouveaux du dossier de travail (D13).

    Seule une session dont la commande crée des commits (claim) les revendique : ceux faits pendant sa commande.
    Les autres restent « non revendiqués » et partent sans session après UNCLAIMED_AFTER. Le dernier HEAD vu
    est conservé par dossier de travail (un par worktree).
    """
    root = info["root"]
    if not root:
        return []
    head = git(root, "rev-parse", "-q", "--verify", "HEAD")
    email = (git(root, "config", "--get", "user.email") or "").lower()
    events = []
    with _Locked(cache_dir() / "heads" / f"{_key(root)}.json") as st:
        if "checked_at" not in st:
            if not claim:  # premier passage : point de départ, rien à envoyer
                st.update(head=head, checked_at=now, unclaimed={})
                return []
            # dossier jamais vu, et une commande qui vient d'y commiter : on part du début de la commande
            st.update(head=None, checked_at=(cmd_started or now) - CLAIM_SLACK, unclaimed={})
        unclaimed = st.setdefault("unclaimed", {})
        if head != st.get("head") and email:
            for c in reversed(_log_commits(root, st.get("head"))):  # du plus ancien au plus récent
                if c["email"].lower() == email and c["ct"] >= st["checked_at"] - 60 and c["sha"] not in unclaimed:
                    unclaimed[c["sha"]] = dict(c, first_seen=now, branch=info["branch"])
            if len(unclaimed) > COMMITS_MAX * 5:  # garde-fou : on garde les plus récents
                keep = sorted(unclaimed.items(), key=lambda kv: kv[1]["ct"])[-COMMITS_MAX * 5:]
                st["unclaimed"] = unclaimed = dict(keep)
        st["head"], st["checked_at"] = head, now

        for sha, c in sorted(unclaimed.items(), key=lambda kv: kv[1]["ct"]):
            mine = claim and (cmd_started is None or c["ct"] >= cmd_started - CLAIM_SLACK)
            if mine or now - c["first_seen"] >= UNCLAIMED_AFTER:
                events.append(_commit_event(info, c, session_id if mine else None, cwd, now))
                del unclaimed[sha]
    return events[-COMMITS_MAX:]


def _commit_event(info: dict, c: dict, session_id: str | None, cwd: str, now: float) -> dict:
    return {"id": str(uuid.uuid5(COMMIT_NS, f"clockifai:commit:{info['remote_key']}:{c['sha']}")),
            "kind": "commit", "occurred_at": iso(now), "session_id": session_id, "remote_key": info["remote_key"],
            "git_branch": c.get("branch"), "cwd": cwd, "sha": c["sha"], "subject": c["subject"],
            "author_email": c["email"], "authored_at": c["authored_at"]}


# ---------------------------------------------------------------- usage IA (D17)
def _count(value) -> int:
    return value if isinstance(value, int) and not isinstance(value, bool) and value >= 0 else 0


def _usage_counts(usage: dict) -> dict | None:
    """Compteurs d'un `message.usage` ; l'écriture en cache se répartit entre 5 minutes et 1 heure (tarifs différents)."""
    written = _count(usage.get("cache_creation_input_tokens"))
    detail = usage.get("cache_creation")
    if isinstance(detail, dict):
        w5, w1h = _count(detail.get("ephemeral_5m_input_tokens")), _count(detail.get("ephemeral_1h_input_tokens"))
        w5 += max(0, written - w5 - w1h)  # détail incomplet : le reste au tarif de 5 minutes
    else:
        w5, w1h = written, 0
    counts = {"input_tokens": _count(usage.get("input_tokens")), "output_tokens": _count(usage.get("output_tokens")),
              "cache_write_5m_tokens": w5, "cache_write_1h_tokens": w1h,
              "cache_read_tokens": _count(usage.get("cache_read_input_tokens"))}
    return counts if any(counts.values()) else None


def _timestamp(value) -> float | None:
    if not isinstance(value, str):
        return None
    try:
        dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    return dt.timestamp() if dt.tzinfo else None


def read_usage(path: Path, now: float) -> dict:
    """Nouveaux appels à l'API d'une transcription (JSONL), cumulés par (tranche, modèle, effort, vitesse).

    Reprend au dernier octet lu (position gardée par transcription) et s'arrête à la dernière ligne complète.
    Une réponse occupe plusieurs lignes au même `usage` : comptée une fois par `message.id`. Lecture tolérante :
    une ligne inconnue est ignorée. Seuls les champs d'usage sont lus, jamais le texte des messages.
    """
    buckets: dict = {}
    with _Locked(cache_dir() / "usage" / f"{_key(str(path))}.json") as st:
        try:
            size = path.stat().st_size
        except OSError:
            return buckets
        offset = st.get("offset", 0)
        if not isinstance(offset, int) or offset > size:
            offset = size  # transcription réécrite : on repart de sa fin plutôt que de recompter
        if offset == size:
            st["offset"] = offset
            return buckets
        with path.open("rb") as f:
            f.seek(offset)
            data = f.read(min(size - offset, USAGE_READ_MAX))
        end = data.rfind(b"\n")
        if end < 0:
            return buckets  # ligne en cours d'écriture
        data = data[:end + 1]
        st["offset"] = offset + len(data)
        seen = [i for i in st.get("seen", []) if isinstance(i, str)]
        known = set(seen)
        for raw in data.splitlines():
            if b'"assistant"' not in raw or b'"usage"' not in raw:
                continue
            try:
                line = json.loads(raw)
            except ValueError:
                continue
            message = line.get("message") if isinstance(line, dict) and line.get("type") == "assistant" else None
            if not isinstance(message, dict) or not isinstance(message.get("usage"), dict):
                continue
            model, message_id = message.get("model"), message.get("id")
            if not isinstance(model, str) or not model.startswith("claude"):
                continue  # « <synthetic> » : message écrit par Claude Code, pas un appel à l'API
            if isinstance(message_id, str):
                if message_id in known:
                    continue
                known.add(message_id)
                seen.append(message_id)
            counts = _usage_counts(message["usage"])
            if counts is None:
                continue
            at = _timestamp(line.get("timestamp")) or now
            effort = line.get("effort") if isinstance(line.get("effort"), str) else None
            speed = message["usage"].get("speed")
            key = (int(at // USAGE_SLOT), model[:100], effort[:20] if effort else None,
                   speed[:20] if isinstance(speed, str) and speed else "standard")
            bucket = buckets.setdefault(key, dict(dict.fromkeys(counts, 0), requests=0, at=at, last=None))
            for name, value in counts.items():
                bucket[name] += value
            bucket["requests"] += 1
            bucket["at"] = max(bucket["at"], at)
            bucket["last"] = message_id if isinstance(message_id, str) else bucket["last"]
        st["seen"] = seen[-USAGE_SEEN_MAX:]
    return buckets


def transcripts(data: dict, hook: str, session_id: str) -> list[Path]:
    """Transcriptions à relire : celle de la session au Stop et à la fin, celle du sous-agent qui s'arrête, et celles
    de tous les sous-agents de la session (`<dossier>/<session>/subagents/*.jsonl`, Claude Code 2.1)."""
    paths = []
    main = data.get("transcript_path")
    main = Path(main) if isinstance(main, str) and main else None
    agent = data.get("agent_transcript_path")
    if hook == "SubagentStop" and isinstance(agent, str) and agent:
        paths.append(Path(agent))
    elif main:
        paths.append(main)
    if main:
        try:
            paths += sorted((main.parent / session_id / "subagents").glob("*.jsonl"))
        except OSError:
            pass
    return list(dict.fromkeys(paths))


def usage_events(data: dict, hook: str, base: dict, now: float) -> list[dict]:
    events = []
    for path in transcripts(data, hook, base["session_id"]):
        for (_, model, effort, speed), b in sorted(read_usage(path, now).items(), key=lambda kv: kv[1]["at"]):
            counts = {k: v for k, v in b.items() if k not in ("at", "last")}
            # Même contenu, même id : un renvoi depuis la file locale n'est compté qu'une fois par le serveur.
            event_id = (uuid.uuid5(COMMIT_NS, f"clockifai:usage:{base['session_id']}:{b['last']}:{model}:{effort}:{speed}")
                        if b["last"] else uuid.uuid4())
            events.append(dict(base, id=str(event_id), kind="agent_usage", occurred_at=iso(b["at"]),
                               payload=dict(counts, model=model, effort=effort, speed=speed)))
    return events


# ---------------------------------------------------------------- événements
def _tool_due(session_id: str, duration_ms, now: float) -> bool:
    """Au plus un agent_tool par minute et par session, sauf un outil long (D7.3, D7.6)."""
    path = cache_dir() / "tools" / _key(session_id)
    try:
        last = float(path.read_text())
    except (OSError, ValueError):
        last = 0.0
    if now - last < TOOL_EVERY and not (isinstance(duration_ms, int) and duration_ms >= LONG_TOOL_MS):
        return False
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(str(now))
    except OSError:
        pass
    return True


def collect(data: dict, now: float) -> list[dict]:
    """Événements à envoyer pour cet appel du hook."""
    hook = data.get("hook_event_name")
    session_id = data.get("session_id")
    kind = KINDS.get(hook)
    if not kind or not session_id:
        return []
    if hook == "Notification" and data.get("notification_type") != "permission_prompt":
        return []
    duration_ms = data.get("duration_ms")
    if not isinstance(duration_ms, (int, float)) or isinstance(duration_ms, bool) or duration_ms < 0:
        duration_ms = None
    else:
        duration_ms = int(duration_ms)
    tool_due = hook == "PostToolUse" and _tool_due(session_id, duration_ms, now)
    task_tool = hook == "PostToolUse" and isinstance(data.get("tool_name"), str) and bool(
        TASK_TOOL.match(data["tool_name"]))
    if hook == "PostToolUse" and not tool_due and not task_tool and data.get("tool_name") != "Bash":
        return []  # outil fréquent (Read, Edit…) déjà signalé dans la minute : pas même un appel à git

    cwd = data.get("cwd") or os.getcwd()
    info = repo_info(cwd)
    base = {"session_id": session_id, "remote_key": info["remote_key"], "git_branch": info["branch"], "cwd": cwd}
    events = []
    if hook == "PostToolUse":
        if tool_due:
            event = dict(base, id=str(uuid.uuid4()), kind=kind, occurred_at=iso(now))
            if duration_ms is not None:
                event["duration_ms"] = duration_ms
            events.append(event)
        if task_tool:
            # Seule exception à la liste blanche pour tool_input : l'objectif et l'étape que Claude a choisi d'envoyer.
            tool_input = data.get("tool_input")
            tool_input = tool_input if isinstance(tool_input, dict) else {}
            name = " ".join(str(tool_input.get("name") or "").split())[:TASK_NAME_MAX]
            step = " ".join(str(tool_input.get("step") or "").split())[:TASK_NAME_MAX]
            ticket = "".join(str(tool_input.get("ticket") or "").split())[:TICKET_MAX]
            title = " ".join(str(tool_input.get("ticket_title") or "").split())[:TASK_NAME_MAX]
            if name:
                payload = {"task_name": name, "step_name": step} if step else {"task_name": name}
                if ticket:
                    payload["ticket"] = ticket
                    if title:
                        payload["ticket_title"] = title
                events.append(dict(base, id=str(uuid.uuid4()), kind="session_task", occurred_at=iso(now),
                                   payload=payload))
    else:
        event = dict(base, id=str(uuid.uuid4()), kind=kind, occurred_at=iso(now))
        if hook == "SessionStart" and data.get("source"):
            event["payload"] = {"source": str(data["source"])[:20]}
        elif hook == "SessionEnd" and data.get("reason"):
            event["payload"] = {"reason": str(data["reason"])[:40]}
        events.append(event)
        if hook in USAGE_HOOKS:
            try:
                events += usage_events(data, hook, base, now)
            except Exception as e:  # noqa: BLE001 - un format méconnaissable omet l'usage, jamais le reste
                log_error(f"usage : {type(e).__name__}")

    # Commits (D13) : après une commande Bash et au Stop. Une commande git qui en crée les revendique.
    # SessionStart pose le point de départ du dossier.
    if hook in ("SessionStart", "Stop") or (hook == "PostToolUse" and data.get("tool_name") == "Bash"):
        tool_input = data.get("tool_input") if hook == "PostToolUse" else None
        command = tool_input.get("command") if isinstance(tool_input, dict) else None
        claimed = git_write_dirs(command, cwd) if isinstance(command, str) else []
        started = now - duration_ms / 1000 if duration_ms is not None else None
        here = os.path.normpath(cwd)
        for path in claimed:
            target = info if path == here else repo_info(path)
            events += commit_events(path, target, session_id, True, started, now)
        if here not in claimed:
            events += commit_events(cwd, info, session_id, False, None, now)
    return events


# ---------------------------------------------------------------- plans de Claude (plan 23, lot 3)
def plan_dirs() -> list[Path]:
    """Dossiers des plans de Claude Code (mode plan) : ~/.claude/plans, et celui de CLAUDE_CONFIG_DIR."""
    dirs = [Path.home() / ".claude" / "plans"]
    if os.environ.get("CLAUDE_CONFIG_DIR"):
        dirs.append(Path(os.environ["CLAUDE_CONFIG_DIR"]).expanduser() / "plans")
    return dirs


def plan_request(data: dict) -> dict | None:
    """Appel de l'outil `save_plan` : {path, title, cwd} ; None pour tout autre événement."""
    name = data.get("tool_name")
    if data.get("hook_event_name") != "PostToolUse" or not data.get("session_id") or not isinstance(name, str) \
            or not PLAN_TOOL.match(name):
        return None
    tool_input = data.get("tool_input")
    tool_input = tool_input if isinstance(tool_input, dict) else {}
    path = str(tool_input.get("path") or "").strip()
    if not path or len(path) > PLAN_PATH_MAX:
        return None
    title = " ".join(str(tool_input.get("title") or "").split())[:PLAN_TITLE_MAX]
    return {"path": path, "title": title, "cwd": data.get("cwd") or os.getcwd()}


def read_plan(path: str, cwd: str) -> tuple[str, str] | None:
    """(nom, texte) du fichier d'un plan : un vrai fichier .md, de 200 Ko au plus, en UTF-8, sous le dossier de la
    session ou un dossier de plans de Claude Code, liens symboliques résolus. None sinon : rien ne part."""
    try:
        target = Path(path).expanduser()
        if not target.is_absolute():
            target = Path(cwd) / target
        real = target.resolve(strict=True)
        roots = [Path(cwd).resolve()] + [d.resolve() for d in plan_dirs()]
        if real.suffix.lower() != ".md" or not real.is_file() or not any(real.is_relative_to(r) for r in roots):
            return None
        with real.open("rb") as f:
            raw = f.read(PLAN_MAX + 1)
        if len(raw) > PLAN_MAX:
            return None
        content = raw.decode("utf-8")
    except (OSError, ValueError, RuntimeError):
        return None
    return (real.name, content) if content.strip() and "\x00" not in content else None


def plan_event(data: dict, request: dict, now: float) -> dict | None:
    """Événement `session_plan` : le nom du fichier (sans son dossier), son texte et le titre donné par Claude."""
    found = read_plan(request["path"], request["cwd"])
    if found is None:
        log_error("plan non joint : fichier refusé (.md de 200 Ko au plus, dans le dossier de la session ou des plans)")
        return None
    payload = {"file_name": found[0], "content": found[1]}
    if request["title"]:
        payload["title"] = request["title"]
    return {"id": str(uuid.uuid4()), "kind": "session_plan", "occurred_at": iso(now),
            "session_id": data["session_id"], "payload": payload}


# ---------------------------------------------------------------- envoi
class _NoRedirect(urllib.request.HTTPRedirectHandler):
    """Une redirection ne doit pas emporter le jeton ailleurs : elle est traitée comme une erreur."""

    def redirect_request(self, *args, **kwargs):
        return None


_OPENER = urllib.request.build_opener(_NoRedirect)


def post(url: str, token: str, events: list[dict], answer: dict | None = None) -> bool | None:
    """True : reçu. False : à réessayer (réseau, 5xx, 429, adresse erronée). None : refusé (400, 401, 403).
    [answer] reçoit la réponse du serveur (JSON), si on la demande."""
    request = urllib.request.Request(
        url.rstrip("/") + "/api/activity/events", data=json.dumps({"events": events}).encode(), method="POST",
        headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json",
                 "User-Agent": "clockifai-claude-code"})
    try:
        with _OPENER.open(request, timeout=HTTP_TIMEOUT) as response:
            if answer is not None:
                try:
                    body = json.loads(response.read(100_000))
                    answer.update(body if isinstance(body, dict) else {})
                except ValueError:
                    pass
            return True
    except urllib.error.HTTPError as e:
        hint = " : vérifier l'adresse (https://…, sans /api)" if e.code < 400 or e.code in (404, 405) else ""
        log_error(f"HTTP {e.code} sur {len(events)} événement(s){hint}")
        if e.code == 401:
            refuse_token(token)
        # Une adresse erronée se corrige : les événements attendent dans la file locale. Un refus est définitif.
        return None if e.code in (400, 401, 403, 413, 422) else False
    except (urllib.error.URLError, OSError, ValueError) as e:
        log_error(f"réseau : {type(e).__name__}")
        return False


def _spool_path() -> Path:
    return cache_dir() / "spool.jsonl"


def spool(events: list[dict]) -> None:
    path = _spool_path()
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("a", encoding="utf-8") as f:
            if fcntl:
                fcntl.flock(f, fcntl.LOCK_EX)
            for e in events:
                f.write(json.dumps(e) + "\n")
    except OSError as e:
        log_error(f"file locale : {type(e).__name__}")


def take_spool(now: float) -> list[dict]:
    """Vide la file locale (sans attendre si un autre hook la vide déjà). Événements trop vieux écartés."""
    path = _spool_path()
    if not path.exists():
        return []
    try:
        with path.open("r+", encoding="utf-8") as f:
            if fcntl:
                try:
                    fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
                except OSError:
                    return []
            lines = f.read().splitlines()
            f.seek(0)
            f.truncate()
    except OSError:
        return []
    events = []
    for line in lines[-SPOOL_MAX:]:
        try:
            e = json.loads(line)
            if now - datetime.fromisoformat(e["occurred_at"]).timestamp() < SPOOL_MAX_AGE:
                events.append(e)
        except (ValueError, KeyError, TypeError):
            continue
    return events


def deliver(url: str, token: str, events: list[dict], now: float, answer: dict | None = None) -> None:
    """Envoie les événements, puis la file locale ; [answer] : la réponse du serveur au premier lot (demandée même sans
    événement). Au démarrage d'une session ([answer] demandé), la file attend le hook suivant : Claude attend ce
    hook-ci."""
    if answer is not None and not events:
        post(url, token, [], answer)
        return
    for i in range(0, len(events), BATCH):  # la première lecture d'une longue transcription peut dépasser un lot
        if post(url, token, events[i:i + BATCH], answer if i == 0 else None) is False:
            spool(events[i:])
            return
    if answer is not None:
        return
    pending = take_spool(now)
    for i in range(0, len(pending), BATCH):
        if post(url, token, pending[i:i + BATCH]) is False:
            spool(pending[i:])
            return


# ---------------------------------------------------------------- connexion du poste (plan 21)
def data_dir() -> Path:
    """Dossier du plugin : il suit ses mises à jour et disparaît à sa désinstallation."""
    return Path(os.environ.get("CLAUDE_PLUGIN_DATA") or cache_dir())


def write_private(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f"{path.name}.{os.getpid()}")
    with os.fdopen(os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as f:
        f.write(text)
    os.replace(temporary, path)


def read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8").strip()
    except (OSError, ValueError):
        return ""


def fingerprint(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def current_token() -> str | None:
    """Le jeton du fichier d'abord : il remplace celui d'un poste réglé avant le plan 21, s'il a été refusé."""
    refused = read_text(data_dir() / "refused")
    candidates = (read_text(data_dir() / "token"), os.environ.get("CLAUDE_PLUGIN_OPTION_TOKEN"),
                  os.environ.get("CLOCKIFAI_TOKEN"))
    return next((t for t in candidates if t and fingerprint(t) != refused), None)


def refuse_token(token: str) -> None:
    """Poste révoqué : la session suivante redonne un lien."""
    try:
        write_private(data_dir() / "refused", fingerprint(token))
        if read_text(data_dir() / "token") == token:
            (data_dir() / "token").unlink()
    except OSError as e:
        log_error(f"jeton refusé : {type(e).__name__}")


def machine_name() -> str:
    """Nom proposé pour le poste : sur Mac, celui des Réglages plutôt que le nom réseau."""
    try:
        name = subprocess.run(["scutil", "--get", "ComputerName"], check=False, capture_output=True, text=True,
                              timeout=1).stdout
    except (OSError, subprocess.SubprocessError):
        name = ""
    return name.strip() or socket.gethostname().split(".")[0]


def call(url: str, path: str, body: dict) -> tuple[int, dict]:
    """POST sans jeton, puisque le poste n'en a pas encore. Statut 0 : injoignable."""
    request = urllib.request.Request(
        url.rstrip("/") + path, data=json.dumps(body).encode(), method="POST",
        headers={"Content-Type": "application/json", "User-Agent": "clockifai-claude-code"})
    try:
        with _OPENER.open(request, timeout=HTTP_TIMEOUT) as response:
            answer = json.loads(response.read(10_000))
            return response.status, answer if isinstance(answer, dict) else {}
    except urllib.error.HTTPError as e:
        return e.code, {}
    except (urllib.error.URLError, OSError, ValueError) as e:
        log_error(f"lien : {type(e).__name__}")
        return 0, {}


def read_link() -> dict | None:
    try:
        link = json.loads(read_text(data_dir() / "link.json") or "null")
    except ValueError:
        return None
    return link if isinstance(link, dict) else None


def drop_link() -> None:
    try:
        (data_dir() / "link.json").unlink()
    except OSError:
        pass


def fetch_token(url: str) -> str | None:
    """Retire le jeton si le lien a été validé. Un lien expiré, ou retiré par un hook voisin, s'oublie."""
    link = read_link()
    if link is None:
        return None
    status, answer = call(url, "/api/claude/link/poll", {"poll": link.get("poll")})
    token = answer.get("token")
    if status == 200 and isinstance(token, str) and token.startswith("clk_"):
        write_private(data_dir() / "token", token + "\n")
        drop_link()
        return token
    if status in (400, 404):
        drop_link()
    return None


@contextmanager
def locked(path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a") as f:
        if fcntl:
            fcntl.flock(f, fcntl.LOCK_EX)
        yield


def connection_link(url: str, now: float) -> str | None:
    """Le lien en cours ou un nouveau. Le verrou donne le même lien aux sessions qui démarrent ensemble : VSCode en
    rouvre plusieurs à la fois."""
    with locked(data_dir() / "link.lock"):
        link = read_link()
        if link and isinstance(link.get("expires_at"), (int, float)) and link["expires_at"] - now > LINK_REUSE:
            return link.get("url")
        status, answer = call(url, "/api/claude/link", {"machine": machine_name()})
        address, poll, expires_in = answer.get("url"), answer.get("poll"), answer.get("expires_in")
        valid = isinstance(address, str) and LINK_URL.match(address) and isinstance(poll, str)
        if status != 201 or not valid or not isinstance(expires_in, (int, float)):
            log_error(f"lien : réponse {status}")
            return None
        write_private(data_dir() / "link.json", json.dumps({"url": address, "poll": poll, "expires_at": now + expires_in}))
        return address


def say(output: dict) -> None:
    """Seule écriture sur stdout : \\u… dans le JSON, sûr quelle que soit la locale."""
    sys.stdout.buffer.write((json.dumps(output) + "\n").encode("ascii"))
    sys.stdout.buffer.flush()


def wait_for_connection(url: str, data: dict, now: float, starting: bool) -> None:
    """Poste sans jeton : les événements attendent le jeton dans la file, pour compter la session depuis son début."""
    path = _spool_path()
    events = collect(data, now)
    if not path.exists() or path.stat().st_size < SPOOL_WAITING_MAX:
        spool(events)
    link = connection_link(url, now) if starting else None
    if link:
        say({"systemMessage": CONNECT_MESSAGE.format(link=link),
             "hookSpecificOutput": {"hookEventName": "SessionStart",
                                    "additionalContext": CONNECT_CONTEXT.format(link=link)}})


def main() -> None:
    try:
        data = json.loads(sys.stdin.buffer.read())  # octets : un prompt accentué ne dépend pas de la locale
    except ValueError:
        return
    url = os.environ.get("CLAUDE_PLUGIN_OPTION_URL") or os.environ.get("CLOCKIFAI_URL") or default_url()
    if not isinstance(data, dict):
        return
    if not url:
        log_error("adresse de l'instance manquante")
        return
    now = time.time()
    starting = data.get("hook_event_name") == "SessionStart" and data.get("source") != "compact"
    token = current_token() or fetch_token(url)
    if not token:
        wait_for_connection(url, data, now, starting)
        return
    plan = plan_request(data)
    answer: dict | None = {} if starting or plan else None
    deliver(url, token, collect(data, now), now, answer)
    if plan and answer.get("agent_plans") is True:
        # Le workspace accepte les plans de Claude : alors seulement, le fichier est lu et part.
        event = plan_event(data, plan, now)
        if event:
            deliver(url, token, [event], now)
    asked = answer.get("ask_ticket") if answer else None
    project = asked.get(data.get("session_id")) if isinstance(asked, dict) else None
    if isinstance(project, str) and project.strip():
        # La consigne fixe du plugin, avec le nom du projet (une ligne, bornée).
        name = " ".join(project.split())[:PROJECT_NAME_MAX].replace("»", "")
        say({"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": ASK_TICKET.format(project=name)}})


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # noqa: BLE001 - un hook ne doit jamais gêner Claude
        log_error(f"erreur : {type(e).__name__}")
    sys.exit(0)
