import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/catalog.dart';
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/services_api.dart';
import '../../core/session.dart';
import '../../core/widgets/common.dart';
import '../../data/drift/database.dart' show Project;

/// Rapports partagés (plans/18-rapports-presence-alertes-partage.md, lot 3) : un rapport enregistré par un manager,
/// avec un lien public en lecture seule. Gérés par Flask (`/api/reports/saved`), donc en ligne seulement. Un suivi de
/// budget (`kind = budget`, plans/24-suivi-de-budget.md) est le même objet, lié à un client.

/// Période et filtres du rapport affiché, à enregistrer tels quels.
class ReportDraft {
  const ReportDraft({required this.period, this.from, this.to, this.filters = const {}, this.rounding = false});

  /// `today`, `yesterday`, `this_week`, `last_week`, `this_month`, `last_month`, `this_year` ou `custom` (avec [from] et [to], inclus).
  final String period;
  final DateTime? from;
  final DateTime? to;

  /// client_id, project_id (`none` : sans client, sans projet), user_id, billable (« true » / « false »),
  /// member_kind (« human » / « agent »).
  final Map<String, String> filters;
  final bool rounding;
}

class SavedReport {
  SavedReport.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        kind = j['kind'] as String? ?? 'report',
        filters = {for (final e in (j['filters'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'},
        name = j['name'] as String,
        period = j['period'] as String,
        from = j['date_from'] == null ? null : DateTime.parse(j['date_from'] as String),
        to = j['date_to'] == null ? null : DateTime.parse(j['date_to'] as String),
        detailed = j['detailed'] as bool,
        showAmounts = j['show_amounts'] as bool,
        showOffered = j['show_offered'] as bool? ?? false,
        publicPath = j['public_path'] as String?,
        schedule = j['schedule'] as String?,
        recipients = [for (final e in j['recipients'] as List? ?? const []) e as String];
  final String id;

  /// `report`, ou `budget` : le suivi de budget du client `filters['client_id']`.
  final String kind;
  final Map<String, String> filters;
  final String name;
  final String period;
  final DateTime? from;
  final DateTime? to;
  final bool detailed;
  final bool showAmounts;

  /// Suivi d'un client : son temps non facturable, « offert », à part et sans montant (plan 24, lot 5).
  final bool showOffered;
  final String? publicPath;

  /// Envoi par email (lot 4) : `weekly`, `monthly` ou null ; et ses destinataires.
  final String? schedule;
  final List<String> recipients;

  /// Adresse complète du lien public, avec l'adresse de l'instance que l'app connaît.
  String? get publicUrl => publicPath == null ? null : '${ServicesApi.baseUrl}$publicPath';
}

Future<void> showSavedReports(BuildContext context, ReportDraft current) =>
    showDialog<void>(context: context, builder: (_) => _SavedReportsDialog(current: current));

/// Suivis de budget partagés d'un client (Projets et clients › Clients, menu du client). Sans projet budgété (facturé
/// au temps passé), le suivi s'appelle « Suivi du temps passé » : la page montre alors le temps mois par mois.
Future<void> showBudgetReports(BuildContext context, {required String clientId, required String clientName}) {
  final timeOnly = !hasBudget(context.read<CatalogController>().projects, clientId);
  return showDialog<void>(
      context: context,
      builder: (_) => _SavedReportsDialog(
          current: ReportDraft(period: 'this_month', filters: {'client_id': clientId}),
          budgetClient: (id: clientId, name: clientName, timeOnly: timeOnly)));
}

/// Un projet actif du client a un budget (comme `budget_lines` du serveur) : un carnet d'heures, ou des heures ou un
/// montant pour l'enveloppe ou le forfait mensuel.
bool hasBudget(Iterable<Project> projects, String clientId) => projects.any((p) =>
    p.clientId == clientId &&
    !p.archived &&
    (p.budgetPeriod == 'prepaid' || (p.budgetHours ?? 0) > 0 || (p.budgetAmountCents ?? 0) > 0));

typedef BudgetClient = ({String id, String name, bool timeOnly});

String _trackingName(AppLocalizations l, BudgetClient c) => c.timeOnly ? l.timeReportName(c.name) : l.budgetReportName(c.name);

class _SavedReportsDialog extends StatefulWidget {
  const _SavedReportsDialog({required this.current, this.budgetClient});
  final ReportDraft current;

  /// Suivis de budget de ce client seulement ; null : tous les rapports partagés.
  final BudgetClient? budgetClient;

  @override
  State<_SavedReportsDialog> createState() => _SavedReportsDialogState();
}

class _SavedReportsDialogState extends State<_SavedReportsDialog> {
  late Future<({List<SavedReport> reports, bool mail})> _reports = _load();
  bool _busy = false;

  /// Un serveur d'envoi d'emails est configuré (sinon, pas d'envoi planifié).
  bool _mail = false;

  String get _wid => context.read<SessionController>().workspaceId!;

  Future<({List<SavedReport> reports, bool mail})> _load() async {
    final wid = context.read<SessionController>().workspaceId!;
    final res = await ServicesApi.get('/api/reports/saved', {'workspace_id': wid});
    _mail = res['mail'] == true;
    return (
      reports: [for (final r in res['reports'] as List) SavedReport.fromJson(r as Map<String, dynamic>)],
      mail: _mail,
    );
  }

  /// Un appel au serveur, puis la liste relue ; une erreur (hors ligne…) s'affiche.
  Future<void> _call(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      setState(() {
        _reports = _load();
      });
    } catch (e) {
      if (mounted) showSnack(context, e is ServicesException ? e.message : context.l10n.onlineOnly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(SavedReport r) async {
    await Clipboard.setData(ClipboardData(text: r.publicUrl!));
    if (mounted) showSnack(context, context.l10n.linkCopied);
  }

  Future<void> _create() async {
    final draft = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _NewSharedReport(current: widget.current, mail: _mail, budgetClient: widget.budgetClient));
    if (draft == null) return;
    await _call(() => ServicesApi.post('/api/reports/saved', {'workspace_id': _wid, ...draft}));
  }

  Future<void> _update(SavedReport r, Map<String, dynamic> body) =>
      _call(() => ServicesApi.put('/api/reports/saved/${r.id}', {'workspace_id': _wid, ...body}));

  Future<void> _editSchedule(SavedReport r) async {
    final body = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _ScheduleDialog(report: r, mail: _mail));
    if (body != null) await _update(r, body);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final client = widget.budgetClient;
    return AlertDialog(
      title: Text(client == null ? l.sharedReports : _trackingName(l, client)),
      content: SizedBox(
        width: 560,
        child: FutureBuilder<({List<SavedReport> reports, bool mail})>(
          future: _reports,
          builder: (context, snap) {
            if (snap.hasError) return Text(l.onlineOnly);
            if (!snap.hasData) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            final reports = [
              for (final r in snap.data!.reports)
                if (client == null || (r.kind == 'budget' && r.filters['client_id'] == client.id)) r,
            ];
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(client == null ? l.sharedReportsHelp : l.budgetReportsHelp,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
              const SizedBox(height: 8),
              if (reports.isEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(client == null ? l.noSharedReports : l.noBudgetReports))
              else
                Flexible(
                  child: ListView(shrinkWrap: true, children: [
                    for (final r in reports)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(r.publicPath == null ? Icons.link_off : Icons.link),
                        title: Text(r.name),
                        subtitle: Text([
                          if (r.kind == 'budget' && client == null) l.budgetTracking,
                          periodLabel(context, r.period, r.from, r.to),
                          if (r.detailed) l.sharedDetailedShort,
                          if (r.showOffered) l.budgetOfferedShort,
                          if (r.publicPath == null) l.sharedLinkOff,
                          if (r.schedule != null)
                            '${r.schedule == 'weekly' ? l.sharedWeeklyShort : l.sharedMonthlyShort} → ${l.sharedRecipientsCount(r.recipients.length)}',
                        ].join(' · ')),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (r.publicUrl != null) ...[
                            IconButton(tooltip: l.copyLink, icon: const Icon(Icons.copy), onPressed: () => _copy(r)),
                            IconButton(
                              tooltip: l.open,
                              icon: const Icon(Icons.open_in_new),
                              onPressed: () => launchUrl(Uri.parse(r.publicUrl!), webOnlyWindowName: '_blank'),
                            ),
                          ],
                          PopupMenuButton<String>(
                            enabled: !_busy,
                            onSelected: (v) async {
                              switch (v) {
                                case 'public':
                                  await _update(r, {'public': r.publicPath == null});
                                case 'newLink':
                                  await _update(r, {'new_link': true});
                                case 'offered':
                                  await _update(r, {'show_offered': !r.showOffered});
                                case 'schedule':
                                  await _editSchedule(r);
                                case 'delete':
                                  final ok = await confirm(context,
                                      title: l.deleteSharedReport, message: l.deleteSharedReportMessage, confirmLabel: l.delete);
                                  if (ok) await _call(() => ServicesApi.delete('/api/reports/saved/${r.id}', {'workspace_id': _wid}));
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'public', child: Text(r.publicPath == null ? l.sharedLinkOpen : l.sharedLinkClose)),
                              if (r.publicPath != null) PopupMenuItem(value: 'newLink', child: Text(l.sharedNewLink)),
                              if (r.kind == 'budget')
                                PopupMenuItem(
                                    value: 'offered', child: Text(r.showOffered ? l.budgetOfferedHide : l.budgetOffered)),
                              PopupMenuItem(value: 'schedule', child: Text(l.sharedEditSchedule)),
                              PopupMenuItem(value: 'delete', child: Text(l.delete)),
                            ],
                          ),
                        ]),
                      ),
                  ]),
                ),
            ]);
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
        FilledButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add_link),
            label: Text(client == null ? l.shareThisReport : l.shareBudget)),
      ],
    );
  }
}

/// « Cette semaine », « Mois dernier »…, ou les dates d'une période fixe.
String periodLabel(BuildContext context, String period, DateTime? from, DateTime? to) {
  final l = context.l10n;
  final fmt = DateFormat.yMMMd(context.localeTag);
  return switch (period) {
    'today' => l.today,
    'yesterday' => l.yesterday,
    'this_week' => l.thisWeek,
    'last_week' => l.lastWeek,
    'this_month' => l.thisMonth,
    'last_month' => l.lastMonth,
    'this_year' => l.thisYear,
    _ => from == null || to == null ? l.customRange : '${fmt.format(from)} – ${fmt.format(to)}',
  };
}

/// Nom et options d'un nouveau rapport partagé ; renvoie le corps de la requête, ou null.
class _NewSharedReport extends StatefulWidget {
  const _NewSharedReport({required this.current, required this.mail, this.budgetClient});
  final ReportDraft current;
  final bool mail;

  /// Suivi de budget de ce client : la période (détail des entrées) se choisit ici.
  final BudgetClient? budgetClient;

  @override
  State<_NewSharedReport> createState() => _NewSharedReportState();
}

class _NewSharedReportState extends State<_NewSharedReport> {
  late final _name = TextEditingController(
      text: widget.budgetClient == null ? '' : _trackingName(context.l10n, widget.budgetClient!));
  late String _period = widget.current.period;
  bool _detailed = false;
  bool _amounts = true;
  bool _offered = false;
  bool _public = true;
  String? _schedule;
  final _recipients = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _recipients.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final recipients = splitRecipients(_recipients.text);
    if (name.isEmpty || (_schedule != null && recipients.isEmpty)) return;
    final c = widget.current;
    Navigator.pop(context, <String, dynamic>{
      if (widget.budgetClient != null) 'kind': 'budget',
      'name': name,
      'period': _period,
      if (_period == 'custom') 'date_from': dayKey(c.from!),
      if (_period == 'custom') 'date_to': dayKey(c.to!),
      'filters': c.filters,
      'rounding': c.rounding,
      'detailed': _detailed,
      'show_amounts': _amounts,
      if (widget.budgetClient != null) 'show_offered': _offered,
      'public': _public,
      'schedule': _schedule,
      'recipients': _schedule == null ? const <String>[] : recipients,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = widget.current;
    final budget = widget.budgetClient != null;
    return AlertDialog(
      title: Text(budget ? l.shareBudget : l.shareThisReport),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: InputDecoration(labelText: l.sharedReportName, hintText: l.sharedReportNameHint),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 8),
          if (budget)
            DropdownButtonFormField<String>(
              initialValue: _period,
              decoration: InputDecoration(labelText: l.budgetReportPeriod),
              items: [
                for (final p in const ['this_week', 'last_week', 'this_month', 'last_month', 'this_year'])
                  DropdownMenuItem(value: p, child: Text(periodLabel(context, p, null, null))),
              ],
              onChanged: (v) => setState(() => _period = v ?? _period),
            )
          else
            Text(l.sharedReportPeriod(periodLabel(context, c.period, c.from, c.to)), style: Theme.of(context).textTheme.bodySmall),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _detailed,
            onChanged: (v) => setState(() => _detailed = v!),
            title: Text(budget ? l.budgetDetailed : l.sharedDetailed),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _amounts,
            onChanged: (v) => setState(() => _amounts = v!),
            title: Text(l.sharedAmounts),
          ),
          if (budget)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _offered,
              onChanged: (v) => setState(() => _offered = v!),
              title: Text(l.budgetOffered),
              subtitle: Text(l.budgetOfferedHelp),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _public,
            onChanged: (v) => setState(() => _public = v),
            title: Text(l.sharedPublicLink),
            subtitle: Text(l.sharedPublicLinkHelp),
          ),
          _ScheduleFields(
            mail: widget.mail,
            schedule: _schedule,
            recipients: _recipients,
            onSchedule: (v) => setState(() => _schedule = v),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(onPressed: _submit, child: Text(l.save)),
      ],
    );
  }
}

/// Adresses tapées, séparées par des virgules, des points-virgules, des espaces ou des retours à la ligne.
List<String> splitRecipients(String text) =>
    [for (final part in text.split(RegExp(r'[\s,;]+'))) if (part.trim().isNotEmpty) part.trim()];

/// Fréquence et destinataires d'un envoi par email ; grisés sans serveur d'envoi.
class _ScheduleFields extends StatelessWidget {
  const _ScheduleFields({required this.mail, required this.schedule, required this.recipients, required this.onSchedule});
  final bool mail;
  final String? schedule;
  final TextEditingController recipients;
  final ValueChanged<String?> onSchedule;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 8),
      DropdownButtonFormField<String?>(
        initialValue: schedule,
        decoration: InputDecoration(
          labelText: l.sharedSchedule,
          helperText: mail ? l.sharedScheduleHelp : l.sharedNoMail,
          helperMaxLines: 2,
        ),
        items: [
          DropdownMenuItem(value: null, child: Text(l.sharedScheduleNone)),
          DropdownMenuItem(value: 'weekly', child: Text(l.sharedScheduleWeekly)),
          DropdownMenuItem(value: 'monthly', child: Text(l.sharedScheduleMonthly)),
        ],
        onChanged: mail ? onSchedule : null,
      ),
      if (schedule != null) ...[
        const SizedBox(height: 12),
        TextField(
          controller: recipients,
          keyboardType: TextInputType.emailAddress,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(labelText: l.sharedRecipients, hintText: l.sharedRecipientsHint),
        ),
      ],
    ]);
  }
}

/// Envoi par email d'un rapport déjà partagé ; renvoie le corps de la modification, ou null.
class _ScheduleDialog extends StatefulWidget {
  const _ScheduleDialog({required this.report, required this.mail});
  final SavedReport report;
  final bool mail;

  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  late String? _schedule = widget.report.schedule;
  late final _recipients = TextEditingController(text: widget.report.recipients.join(', '));

  @override
  void dispose() {
    _recipients.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(widget.report.name),
      content: SizedBox(
        width: 420,
        child: _ScheduleFields(
          mail: widget.mail,
          schedule: _schedule,
          recipients: _recipients,
          onSchedule: (v) => setState(() => _schedule = v),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: () {
            final recipients = splitRecipients(_recipients.text);
            if (_schedule != null && recipients.isEmpty) return;
            Navigator.pop(context, <String, dynamic>{
              'schedule': _schedule,
              'recipients': _schedule == null ? const <String>[] : recipients,
            });
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}
