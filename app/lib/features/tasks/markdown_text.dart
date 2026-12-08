import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart' show monoFont;
import '../../core/widgets/common.dart';

/// Texte Markdown d'une tâche (description, plans/23-fiche-de-tache.md) : sélectionnable ; les liens http(s)
/// s'ouvrent dans le navigateur ; les images ne sont jamais chargées (une adresse externe saurait qui ouvre la
/// fiche) : leur texte de remplacement s'affiche à la place.
class MarkdownText extends StatelessWidget {
  const MarkdownText(this.data, {super.key});
  final String data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MarkdownBody(
      data: data,
      selectable: true,
      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
        code: theme.textTheme.bodyMedium?.copyWith(fontFamily: monoFont, backgroundColor: theme.colorScheme.surfaceContainerHighest),
      ),
      imageBuilder: (uri, title, alt) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.image_outlined, size: 16, color: theme.colorScheme.outline),
        const SizedBox(width: 4),
        Flexible(child: Text(alt?.isNotEmpty == true ? alt! : uri.toString(), style: TextStyle(color: theme.colorScheme.outline))),
      ]),
      onTapLink: (text, href, title) async {
        final uri = href == null ? null : Uri.tryParse(href);
        if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) return;
        var opened = false;
        try {
          opened = await launchUrl(uri, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
        } catch (_) {
          // Pas de navigateur disponible : signalé ci-dessous.
        }
        if (!opened && context.mounted) showSnack(context, context.l10n.cannotOpenLink(href!));
      },
    );
  }
}
