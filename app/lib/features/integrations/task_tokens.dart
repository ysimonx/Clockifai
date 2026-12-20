import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/services_api.dart';
import '../../core/session.dart';
import '../../core/widgets/common.dart';
import 'claude_code.dart' show CommandBox;

/// Portée des jetons d'un outil qui ne fait que lire les tâches (ticket #4) ; les jetons des postes ont `full`.
const taskReadScope = 'tasks:read';

/// Portées d'un jeton (une liste) ; un serveur plus ancien ne les renvoie pas : c'est alors un jeton de poste.
List<String> scopesOf(Map<String, dynamic> token) =>
    [for (final s in token['scopes'] as List? ?? const ['full']) s as String];

/// Les jetons qui portent [scope].
List<Map<String, dynamic>> tokensOfScope(List<Map<String, dynamic>> tokens, String scope) =>
    [for (final t in tokens) if (scopesOf(t).contains(scope)) t];

/// Libellé des portées d'un jeton ; une portée que l'app ne connaît pas encore s'affiche telle quelle.
String scopesLabel(AppLocalizations l, List<String> scopes) =>
    scopes.map((s) => s == taskReadScope ? l.taskTokenReadOnly : s).join(' · ');

String tokenUseLabel(AppLocalizations l, String locale, DateTime? at) =>
    at == null ? l.tokenNeverUsed : l.tokenUsedOn(DateFormat.yMMMd(locale).add_Hm().format(at.toLocal()));

/// Entrée des paramètres (Intégrations) : les jetons en lecture des tâches, pour un outil externe.
class TaskTokensTile extends StatelessWidget {
  const TaskTokensTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final session = context.watch<SessionController>();
    return ListTile(
      leading: const Icon(Icons.key_outlined),
      title: Text(l.taskTokens),
      subtitle: Text(l.taskTokensHelp),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showDialog<void>(context: context, builder: (_) => TaskTokensDialog(workspaceId: session.workspaceId!)),
    );
  }
}

class TaskTokensDialog extends StatefulWidget {
  const TaskTokensDialog({super.key, required this.workspaceId});
  final String workspaceId;

  @override
  State<TaskTokensDialog> createState() => _TaskTokensDialogState();
}

class _TaskTokensDialogState extends State<TaskTokensDialog> {
  List<Map<String, dynamic>>? _tokens;
  String? _error;
  bool _busy = false;

  /// Le jeton qui vient d'être créé, montré une seule fois.
  String? _created;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ServicesApi.get('/api/tokens', {'workspace_id': widget.workspaceId});
      final all = (res['tokens'] as List).cast<Map<String, dynamic>>();
      if (mounted) {
        setState(() {
          _tokens = tokensOfScope(all, taskReadScope);
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.onlineOnly);
    }
  }

  Future<void> _create() async {
    final l = context.l10n;
    final name = await _askName(context);
    if (name == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await ServicesApi.post(
          '/api/tokens', {'workspace_id': widget.workspaceId, 'name': name, 'scopes': [taskReadScope]});
      if (mounted) setState(() => _created = res['token'] as String);
      await _load();
    } catch (_) {
      if (mounted) showSnack(context, l.onlineOnly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke(Map<String, dynamic> t) async {
    final l = context.l10n;
    if (!await confirm(context,
        title: l.revoke, message: l.revokeTaskTokenConfirm(t['name'] as String), confirmLabel: l.revoke)) {
      return;
    }
    try {
      await ServicesApi.delete('/api/tokens/${t['id']}', {'workspace_id': widget.workspaceId});
      await _load();
    } catch (_) {
      if (mounted) showSnack(context, l.onlineOnly);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final me = context.watch<SessionController>().userId;
    return AlertDialog(
      title: Text(l.taskTokens),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l.taskTokensIntro),
            const SizedBox(height: 8),
            Text(l.taskTokenUsage, style: theme.textTheme.bodySmall),
            CommandBox('curl -H "Authorization: Bearer clk_…" ${ServicesApi.baseUrl}/api/tasks'),
            if (_created != null)
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.taskTokenCreated),
                    CommandBox(_created!),
                  ]),
                ),
              ),
            if (_error != null) Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            if (_tokens == null && _error == null) const Center(child: CircularProgressIndicator()),
            if (_tokens != null && _tokens!.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l.noTaskTokens, style: theme.textTheme.bodySmall),
              ),
            for (final t in _tokens ?? const <Map<String, dynamic>>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.key_outlined),
                title: Text(t['user_id'] == me ? t['name'] as String : '${t['name']} · ${t['user_name'] ?? ''}'),
                subtitle: Text('${scopesLabel(l, scopesOf(t))} · '
                    '${tokenUseLabel(l, context.localeTag, DateTime.tryParse(t['last_used_at'] as String? ?? ''))}'),
                trailing: IconButton(tooltip: l.revoke, icon: const Icon(Icons.delete_outline), onPressed: () => _revoke(t)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton.icon(icon: const Icon(Icons.add), label: Text(l.newTaskToken), onPressed: _busy ? null : _create),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
      ],
    );
  }
}

/// Nom de l'outil qui recevra le jeton.
Future<String?> _askName(BuildContext context) => showDialog<String>(context: context, builder: (_) => const _NameDialog());

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _name.text.trim();
    if (text.isNotEmpty) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.newTaskToken),
      content: TextField(
        controller: _name,
        autofocus: true,
        decoration: InputDecoration(labelText: l.taskTokenName, hintText: l.taskTokenNameHint),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(onPressed: _submit, child: Text(l.createTaskToken)),
      ],
    );
  }
}
