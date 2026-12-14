import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n.dart';
import '../../core/session.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pickers.dart';
import '../today/traces.dart';

/// Dossiers des enregistrements (plans/26-enregistrements-plaud.md) : le projet où ranger les réunions et les appels de
/// chaque dossier, proposés dans « Aujourd'hui ». Propre à chacun ; cachée tant qu'aucun enregistrement n'est arrivé.
class RecordingFoldersTile extends StatefulWidget {
  const RecordingFoldersTile({super.key});

  /// Remplace la lecture (tests, sans serveur).
  static Future<List<RecordingFolder>> Function(String workspaceId)? loader;

  @override
  State<RecordingFoldersTile> createState() => _RecordingFoldersTileState();
}

class _RecordingFoldersTileState extends State<RecordingFoldersTile> {
  late Future<List<RecordingFolder>> _folders = _load();

  Future<List<RecordingFolder>> _load() {
    final ws = context.read<SessionController>().workspaceId!;
    return (RecordingFoldersTile.loader ?? RecordingsApi.folders)(ws);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FutureBuilder<List<RecordingFolder>>(
      future: _folders,
      builder: (context, snap) {
        final folders = snap.data ?? const <RecordingFolder>[];
        if (folders.isEmpty) return const SizedBox.shrink(); // hors ligne, ou pas d'enregistreur
        final filed = folders.where((f) => f.projectId != null).length;
        return ListTile(
          leading: const Icon(Icons.mic_none),
          title: Text(l.recordingFoldersTitle),
          subtitle: Text(l.recordingFoldersSummary(folders.length, filed)),
          onTap: () async {
            await showDialog<void>(context: context, builder: (_) => _FoldersDialog(folders: folders));
            if (mounted) setState(() => _folders = _load());
          },
        );
      },
    );
  }
}

class _FoldersDialog extends StatefulWidget {
  const _FoldersDialog({required this.folders});
  final List<RecordingFolder> folders;

  @override
  State<_FoldersDialog> createState() => _FoldersDialogState();
}

class _FoldersDialogState extends State<_FoldersDialog> {
  late List<RecordingFolder> _folders = widget.folders;
  bool _busy = false;

  Future<void> _run(Future<void> Function(String ws) action) async {
    final l = context.l10n;
    final ws = context.read<SessionController>().workspaceId!;
    setState(() => _busy = true);
    try {
      await action(ws);
      final next = await (RecordingFoldersTile.loader ?? RecordingsApi.folders)(ws);
      if (mounted) setState(() => _folders = next);
    } catch (e) {
      if (mounted) showSnack(context, RecordingsApi.errorText(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _file(RecordingFolder f) async {
    final pick = await showProjectPicker(context, projectId: f.projectId, taskId: f.taskId);
    final projectId = pick?.projectId;
    if (pick == null || projectId == null || !mounted) return;
    await _run((ws) => RecordingsApi.setFolder(ws, f.folder, projectId, pick.taskId, source: f.source));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l.recordingFoldersTitle),
      content: SizedBox(
        width: 520,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.recordingFoldersHelp, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final f in _folders)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(f.folder),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (f.projectId == null)
                      Text(l.recordingFolderUnfiled, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline))
                    else
                      ProjectLabel(projectId: f.projectId, taskId: f.taskId),
                    if (f.projectId != null && !f.ownMapping)
                      Text(l.recordingFolderInherited(f.mappedFolder!), style: theme.textTheme.bodySmall),
                  ]),
                  onTap: _busy ? null : () => _file(f),
                  trailing: f.ownMapping
                      ? IconButton(
                          tooltip: l.recordingFolderRemove,
                          icon: const Icon(Icons.link_off),
                          onPressed: _busy ? null : () => _run((ws) => RecordingsApi.removeFolder(ws, f.folder, source: f.source)),
                        )
                      : null,
                ),
            ]),
          ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close))],
    );
  }
}
