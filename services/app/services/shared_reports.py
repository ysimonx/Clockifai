"""Rapports enregistrés et lien public (plans/18-rapports-presence-alertes-partage.md, lot 3).

Un rapport enregistré garde une période (relative ou fixe), des filtres et des options ; sa page publique est
calculée à l'ouverture, dans le fuseau et la langue de son créateur. La même page HTML sert au navigateur et, par
WeasyPrint, au PDF. Les descriptions n'y paraissent qu'avec l'option « détail des entrées ».
"""

from __future__ import annotations

import re
import secrets
import uuid
from collections import defaultdict
from collections.abc import Callable
from datetime import date, datetime, time, timedelta, tzinfo

import psycopg
from flask import render_template_string

from ..auth import MANAGER_ROLES
from .billing_time import rule_note
from .exporters import PARALLEL_NOTE, entry_amount
from .profiles import zone
from .report_rows import NONE, billed_rows

PERIODS = ("today", "yesterday", "this_week", "last_week", "this_month", "last_month", "this_year", "custom")
KINDS = ("report", "budget")  # rapport, ou suivi de budget d'un client (plans/24-suivi-de-budget.md)
FILTER_KEYS = ("client_id", "project_id", "user_id", "billable", "member_kind")
SCHEDULES = ("weekly", "monthly")
MAX_RECIPIENTS = 20
SEND_HOUR = 8
_EMAIL = re.compile(r"^[^@\s,;]+@[^@\s,;]+\.[^@\s,;]+$")


def new_token() -> str:
    return secrets.token_urlsafe(32)


def clean_filters(raw) -> dict | None:
    """Filtres admis (identifiants au format UUID, `none` pour « Sans client » ou « Sans projet », facturable, humains ou
    agents), ou None si l'un est invalide."""
    if raw is None:
        return {}
    if not isinstance(raw, dict) or set(raw) - set(FILTER_KEYS):
        return None
    out = {}
    for key, value in raw.items():
        if value in (None, ""):
            continue
        if key in ("client_id", "project_id") and value == NONE:
            out[key] = NONE
        elif key in ("client_id", "project_id", "user_id"):
            try:
                out[key] = str(uuid.UUID(str(value)))
            except ValueError:
                return None
        elif key == "billable" and value in ("true", "false", True, False):
            out[key] = str(value).lower()
        elif key == "member_kind" and value in ("human", "agent"):
            out[key] = value
        else:
            return None
    return out


def period_range(period: str, today: date, week_start: int, date_from: date | None = None,
                 date_to: date | None = None) -> tuple[date, date]:
    """Premier et dernier jour (inclus) de la période ; [week_start] ISO, 1 = lundi."""
    monday = today - timedelta(days=(today.isoweekday() - week_start) % 7)
    month = today.replace(day=1)
    match period:
        case "today":
            return today, today
        case "yesterday":
            return today - timedelta(days=1), today - timedelta(days=1)
        case "this_week":
            return monday, monday + timedelta(days=6)
        case "last_week":
            return monday - timedelta(days=7), monday - timedelta(days=1)
        case "this_month":
            return month, (month + timedelta(days=32)).replace(day=1) - timedelta(days=1)
        case "last_month":
            return (month - timedelta(days=1)).replace(day=1), month - timedelta(days=1)
        case "this_year":
            return today.replace(month=1, day=1), today.replace(month=12, day=31)
        case _:
            return date_from or today, date_to or today


def clean_recipients(raw) -> list[str] | None:
    """Adresses distinctes (minuscules), au plus [MAX_RECIPIENTS] ; None si l'une est invalide."""
    if raw is None:
        return []
    if not isinstance(raw, list) or len(raw) > MAX_RECIPIENTS:
        return None
    out: list[str] = []
    for value in raw:
        email = str(value).strip().lower()
        if not _EMAIL.match(email):
            return None
        if email not in out:
            out.append(email)
    return out


def scheduled_period(schedule: str, today: date, week_start: int) -> tuple[date, date]:
    """Période d'un envoi : la dernière semaine ou le dernier mois terminés à [today]."""
    return period_range("last_week" if schedule == "weekly" else "last_month", today, week_start)


def is_due(schedule: str, now_local: datetime, week_start: int, last_sent: date | None) -> bool:
    """Vrai si la dernière période terminée n'est pas encore partie et qu'il est au moins 8 h le premier jour de la
    période suivante (un envoi manqué, serveur arrêté, part au passage suivant du job)."""
    start, end = scheduled_period(schedule, now_local.date(), week_start)
    opens = datetime.combine(end + timedelta(days=1), time(SEND_HOUR), now_local.tzinfo)
    return (last_sent is None or last_sent < start) and now_local >= opens


_MONTHS = {
    "fr": ("janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."),
    "en": ("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"),
}
_SYMBOLS = {"EUR": "€", "USD": "$", "GBP": "£"}

_TEXTS = {
    "fr": {
        "period": "Du {start} au {end}", "total": "Temps total", "billable": "Temps facturable", "amount": "Montant",
        "by_project": "Par projet et tâche", "project": "Projet", "duration": "Durée", "no_project": "(sans projet)",
        "no_task": "(sans tâche)", "detail": "Détail des entrées", "date": "Date", "person": "Personne",
        "description": "Description", "pdf": "Télécharger le PDF", "empty": "Aucune entrée sur cette période.",
        "footer": "Rapport Clockifai en lecture seule, calculé le {at}.",
        "mail_subject": "Clockifai · {name} · {period}",
        "mail_intro": "Bonjour,\n\nVoici le rapport « {name} » de {workspace}, {period} :\n\n",
        "mail_pdf": "Le détail est dans le PDF joint.",
        "mail_link": "En ligne : {url}",
        "mail_footer": "Envoyé par Clockifai à la demande de {creator}.",
        "period_lower": "du {start} au {end}",
    },
    "en": {
        "period": "From {start} to {end}", "total": "Total time", "billable": "Billable time", "amount": "Amount",
        "by_project": "By project and task", "project": "Project", "duration": "Duration", "no_project": "(no project)",
        "no_task": "(no task)", "detail": "Entries", "date": "Date", "person": "Person",
        "description": "Description", "pdf": "Download PDF", "empty": "No entries in this period.",
        "footer": "Read-only Clockifai report, computed on {at}.",
        "mail_subject": "Clockifai · {name} · {period}",
        "mail_intro": "Hello,\n\nHere is the “{name}” report from {workspace}, {period}:\n\n",
        "mail_pdf": "Details are in the attached PDF.",
        "mail_link": "Online: {url}",
        "mail_footer": "Sent by Clockifai on behalf of {creator}.",
        "period_lower": "from {start} to {end}",
    },
}


def _day(d: date, lang: str) -> str:
    month = _MONTHS[lang][d.month - 1]
    return f"{d.day} {month} {d.year}" if lang == "fr" else f"{month} {d.day}, {d.year}"


def _hm(seconds: int) -> str:
    """h:mm à la minute la plus proche ; « < 1 min » pour une séance de quelques secondes (une session courte de
    Claude), qui afficherait 0:00 ou 0:01 alors qu'elle est facturée."""
    if 0 < seconds < 60:
        return "< 1 min"
    minutes = round(seconds / 60)
    return f"{minutes // 60}:{minutes % 60:02d}"


def _money(value: float, currency: str, lang: str) -> str:
    symbol = _SYMBOLS.get(currency, currency)
    if lang == "fr":
        return f"{value:,.2f}".replace(",", " ").replace(".", ",") + f" {symbol}"
    return f"{symbol}{value:,.2f}" if symbol in _SYMBOLS.values() else f"{value:,.2f} {symbol}"


def summarize(rows: list[dict]) -> list[dict]:
    """Projets (les plus longs d'abord), chacun avec ses tâches ; une sous-tâche compte dans sa tâche. Une tâche de
    ticket client garde l'adresse du ticket (plans/19-tickets-clients.md)."""
    projects: dict = defaultdict(lambda: {"seconds": 0, "amount": 0.0, "tasks": defaultdict(lambda: [0, 0.0, None])})
    for r in rows:
        p = projects[(r["project_name"], r["client_name"])]
        seconds, amount = r["duration_seconds"] or 0, entry_amount(r)
        p["seconds"] += seconds
        p["amount"] += amount
        t = p["tasks"][r["task_name"]]
        t[0] += seconds
        t[1] += amount
        t[2] = t[2] or r.get("ticket_url")
    out = []
    for (name, client), p in sorted(projects.items(), key=lambda kv: -kv[1]["seconds"]):
        tasks = [{"name": t, "seconds": v[0], "amount": v[1], "url": v[2]}
                 for t, v in sorted(p["tasks"].items(), key=lambda kv: -kv[1][0])]
        if len(tasks) == 1 and tasks[0]["name"] is None:
            tasks = []  # projet sans tâches : rien à détailler
        out.append({"name": name, "client": client, "seconds": p["seconds"], "amount": p["amount"], "tasks": tasks})
    return out


def render(report: dict, rows: list[dict], start: date, end: date, *, workspace: str, currency: str, lang: str,
           tz: tzinfo, rounding_minutes: int, now: datetime, pdf: bool = False, rounding_mode: str | None = None) -> str:
    """La page du rapport (ou le HTML de son PDF). [rows] : `report_rows.billed_rows`, règle de durée déjà appliquée
    si le rapport la demande ; la page l'énonce."""
    lang = lang if lang in _TEXTS else "fr"
    t = _TEXTS[lang]
    total = sum(r["duration_seconds"] or 0 for r in rows)
    billable = sum(r["duration_seconds"] or 0 for r in rows if r["billable"])
    amount = sum(entry_amount(r) for r in rows)
    local_now = now.astimezone(tz)
    return render_template_string(
        _TEMPLATE, t=t, lang=lang, pdf=pdf, name=report["name"], workspace=workspace,
        period=t["period"].format(start=_day(start, lang), end=_day(end, lang)),
        rounding=rule_note(lang, rounding_minutes, rounding_mode) if report["rounding"] else None,
        parallel=PARALLEL_NOTE[lang], amounts=report["show_amounts"], detailed=report["detailed"], rows=rows, projects=summarize(rows),
        total=_hm(total), billable=_hm(billable), amount=_money(amount, currency, lang),
        hm=_hm, money=lambda v: _money(v, currency, lang), day=lambda d: _day(d.astimezone(tz).date(), lang),
        clock=lambda d: d.astimezone(tz).strftime("%H:%M"), amount_of=entry_amount,
        footer=t["footer"].format(at=f"{_day(local_now.date(), lang)} {local_now:%H:%M}"),
    )


def compose_email(report: dict, rows: list[dict], start: date, end: date, *, workspace: str, currency: str, lang: str,
                  creator: str, public_url: str | None) -> tuple[str, str]:
    """Sujet et texte de l'email d'un rapport planifié : totaux, temps par projet, lien public s'il y en a un."""
    lang = lang if lang in _TEXTS else "fr"
    t = _TEXTS[lang]
    period = t["period_lower"].format(start=_day(start, lang), end=_day(end, lang))
    sep = " : " if lang == "fr" else ": "

    def money(v: float) -> str:
        return _money(v, currency, lang)

    lines = [f"{t['total']}{sep}{_hm(sum(r['duration_seconds'] or 0 for r in rows))}",
             f"{t['billable']}{sep}{_hm(sum(r['duration_seconds'] or 0 for r in rows if r['billable']))}"]
    if report["show_amounts"]:
        lines.append(f"{t['amount']}{sep}{money(sum(entry_amount(r) for r in rows))}")
    projects = summarize(rows)
    if projects:
        lines += ["", f"{t['by_project']}{sep.rstrip()}"]
        for p in projects:
            amount = f" ({money(p['amount'])})" if report["show_amounts"] and p["amount"] else ""
            lines.append(f"- {p['name'] or t['no_project']}{sep}{_hm(p['seconds'])}{amount}")
    else:
        lines.append(t["empty"])
    text = (t["mail_intro"].format(name=report["name"], workspace=workspace, period=period) + "\n".join(lines)
            + "\n\n" + t["mail_pdf"] + ("\n" + t["mail_link"].format(url=public_url) if public_url else "")
            + "\n\n" + t["mail_footer"].format(creator=creator) + "\n")
    return t["mail_subject"].format(name=report["name"], period=period), text


Sender = Callable[[str, str, str, list[tuple[str, bytes, str]]], bool]


def html_to_pdf(html: str) -> bytes:
    from weasyprint import HTML  # import tardif : lib lourde

    return HTML(string=html).write_pdf()


def send_due_reports(conn: psycopg.Connection, now: datetime, app_url: str, send: Sender,
                     pdf: Callable[[str], bytes] = html_to_pdf) -> int:
    """Envoie les rapports planifiés dont la période vient de se terminer (créateur encore manager actif) et note la
    période envoyée dès qu'un destinataire l'a reçue. Renvoie le nombre de rapports envoyés. [send] : `send_mail` ;
    [pdf] : rendu du HTML en PDF."""

    reports = conn.execute(
        """
        select r.*, w.name as workspace, w.currency, w.week_start, w.rounding_minutes, w.rounding_mode, pr.timezone,
               coalesce(pr.locale, 'fr') as locale, coalesce(nullif(m.display_name, ''), u.email) as creator
          from clockifai_private.saved_reports r
          join public.workspaces w on w.id = r.workspace_id and w.deleted_at is null
          join public.workspace_members m on m.workspace_id = r.workspace_id and m.user_id = r.created_by
               and m.status = 'active' and m.deleted_at is null and m.role = any(%s)
          join auth.users u on u.id = r.created_by
          left join public.profiles pr on pr.id = r.created_by
         where r.schedule is not null and cardinality(r.recipients) > 0 and r.deleted_at is null
        """,
        (list(MANAGER_ROLES),),
    ).fetchall()
    sent = 0
    for rep in reports:
        tz = zone(rep["timezone"])
        local = now.astimezone(tz)
        if not is_due(rep["schedule"], local, rep["week_start"], rep["last_sent_period"]):
            continue
        start, end = scheduled_period(rep["schedule"], local.date(), rep["week_start"])
        common = {"workspace": rep["workspace"], "currency": rep["currency"], "lang": rep["locale"]}
        public_url = f"{app_url.rstrip('/')}/api/reports/public/{rep['public_token']}" if rep["public_token"] else None
        if rep["kind"] == "budget":
            from . import client_budgets  # import tardif : client_budgets s'appuie sur ce module

            page = client_budgets.page(conn, rep, now, pdf=True, period=(start, end))
            document = pdf(page.html)
            subject, text = client_budgets.compose_email(rep, page.budgets, creator=rep["creator"], now=now, tz=tz,
                                                         public_url=public_url, months=page.months, **common)
        else:
            rows = billed_rows(conn, str(rep["workspace_id"]), start, end, tz, dict(rep["filters"]),
                               minutes=rep["rounding_minutes"] if rep["rounding"] else 0, mode=rep["rounding_mode"])
            document = pdf(render(rep, rows, start, end, tz=tz, rounding_minutes=rep["rounding_minutes"], now=now,
                                  pdf=True, rounding_mode=rep["rounding_mode"], **common))
            subject, text = compose_email(rep, rows, start, end, creator=rep["creator"], public_url=public_url,
                                          **common)
        attachment = [(f"clockifai-{start.isoformat()}_{end.isoformat()}.pdf", document, "application/pdf")]
        delivered = [send(to, subject, text, attachment) for to in rep["recipients"]]
        if any(delivered):
            conn.execute("update clockifai_private.saved_reports set last_sent_period = %s, last_sent_at = %s "
                         "where id = %s", (start, now, rep["id"]))
            conn.commit()
            sent += 1
    return sent


_TEMPLATE = """<!doctype html>
<html lang="{{ lang }}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>{{ name }} · {{ workspace }}</title>
<style>
  @page { size: A4; margin: 14mm; }
  body { margin: 0; background: {{ '#ffffff' if pdf else '#f6f7f9' }}; color: #111827;
         font-family: -apple-system, "Segoe UI", Roboto, "DejaVu Sans", sans-serif; font-size: 14px; line-height: 1.4; }
  main { max-width: 960px; margin: 0 auto; padding: {{ '0' if pdf else '28px 16px 48px' }}; }
  .ws { color: #6b7280; font-size: 13px; }
  h1 { font-size: 24px; margin: 2px 0 4px; }
  h2 { font-size: 15px; margin: 24px 0 8px; }
  .period, .note { color: #4b5563; }
  .note { font-size: 12px; }
  .pdf { display: inline-block; margin-top: 12px; padding: 7px 14px; border-radius: 8px; background: #111827;
         color: #ffffff; text-decoration: none; font-size: 13px; font-weight: 600; }
  .cards { display: flex; flex-wrap: wrap; gap: 12px; margin-top: 20px; }
  .card { background: #ffffff; border: 1px solid #e5e7eb; border-radius: 10px; padding: 10px 16px; min-width: 140px; }
  .card .label { color: #6b7280; font-size: 12px; }
  .card .value { font-size: 20px; font-weight: 600; font-variant-numeric: tabular-nums; }
  .scroll { overflow-x: auto; }
  table { width: 100%; border-collapse: collapse; background: #ffffff; border: 1px solid #e5e7eb; }
  th { text-align: left; font-size: 12px; color: #6b7280; font-weight: 600; padding: 8px 12px; background: #f3f4f6; }
  td { padding: 7px 12px; border-top: 1px solid #f0f1f3; vertical-align: top; }
  .num { text-align: right; white-space: nowrap; font-variant-numeric: tabular-nums; }
  tr.project td { font-weight: 600; }
  tr.task td:first-child { padding-left: 28px; color: #374151; }
  .client { color: #6b7280; font-weight: 400; }
  footer { color: #9ca3af; font-size: 12px; margin-top: 28px; }
</style></head>
<body><main>
  <div class="ws">{{ workspace }}</div>
  <h1>{{ name }}</h1>
  <div class="period">{{ period }}</div>
  {% if rounding %}<div class="note">{{ rounding }}</div>{% endif %}
  <div class="note">{{ parallel }}</div>
  {% if not pdf %}<a class="pdf" href="?format=pdf">{{ t.pdf }}</a>{% endif %}

  <div class="cards">
    <div class="card"><div class="label">{{ t.total }}</div><div class="value">{{ total }}</div></div>
    <div class="card"><div class="label">{{ t.billable }}</div><div class="value">{{ billable }}</div></div>
    {% if amounts %}<div class="card"><div class="label">{{ t.amount }}</div><div class="value">{{ amount }}</div></div>{% endif %}
  </div>

  {% if not rows %}
  <p class="period">{{ t.empty }}</p>
  {% else %}
  <h2>{{ t.by_project }}</h2>
  <div class="scroll"><table>
    <tr><th>{{ t.project }}</th><th class="num">{{ t.duration }}</th>{% if amounts %}<th class="num">{{ t.amount }}</th>{% endif %}</tr>
    {% for p in projects %}
    <tr class="project"><td>{{ p.name or t.no_project }}{% if p.client %} <span class="client">· {{ p.client }}</span>{% endif %}</td>
      <td class="num">{{ hm(p.seconds) }}</td>{% if amounts %}<td class="num">{{ money(p.amount) }}</td>{% endif %}</tr>
    {% for task in p.tasks %}
    <tr class="task"><td>{% if task.url %}<a href="{{ task.url }}" rel="noopener noreferrer">{{ task.name }}</a>{% else %}{{ task.name or t.no_task }}{% endif %}</td><td class="num">{{ hm(task.seconds) }}</td>
      {% if amounts %}<td class="num">{{ money(task.amount) }}</td>{% endif %}</tr>
    {% endfor %}
    {% endfor %}
  </table></div>

  {% if detailed %}
  <h2>{{ t.detail }}</h2>
  <div class="scroll"><table>
    <tr><th>{{ t.date }}</th><th>{{ t.person }}</th><th>{{ t.project }}</th><th>{{ t.description }}</th>
      <th class="num">{{ t.duration }}</th>{% if amounts %}<th class="num">{{ t.amount }}</th>{% endif %}</tr>
    {% for r in rows %}
    <tr><td style="white-space: nowrap">{{ day(r.start_at) }}<br><span class="note">{{ clock(r.start_at) }}–{{ clock(r.end_at) }}</span></td>
      <td>{{ r.user_name or '' }}</td>
      <td>{{ r.project_name or t.no_project }}{% if r.task_name %} › {{ r.task_name }}{% endif %}{% if r.subtask_name %} › {{ r.subtask_name }}{% endif %}</td>
      <td>{{ r.description }}</td><td class="num">{{ hm(r.duration_seconds or 0) }}</td>
      {% if amounts %}<td class="num">{{ money(amount_of(r)) }}</td>{% endif %}</tr>
    {% endfor %}
  </table></div>
  {% endif %}
  {% endif %}

  <footer>{{ footer }}</footer>
</main></body></html>
"""
