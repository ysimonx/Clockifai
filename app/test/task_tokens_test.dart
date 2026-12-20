import 'package:clockifai/features/integrations/task_tokens.dart';
import 'package:clockifai/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  test('portées d’un jeton : une liste ; sans « scopes » (serveur plus ancien), un jeton est celui d’un poste', () {
    final tokens = [
      {'id': 'poste', 'scopes': ['full']},
      {'id': 'ancien'},
      {'id': 'tableau', 'scopes': ['tasks:read']},
      {'id': 'plus-tard', 'scopes': ['tasks:read', 'tasks:write']},
    ];
    expect(tokensOfScope(tokens, 'full').map((t) => t['id']), ['poste', 'ancien']);
    expect(tokensOfScope(tokens, taskReadScope).map((t) => t['id']), ['tableau', 'plus-tard']);
    final l = lookupAppLocalizations(const Locale('fr'));
    expect(scopesLabel(l, ['tasks:read']), 'Lecture des tâches seulement');
    expect(scopesLabel(l, ['tasks:read', 'tasks:write']), 'Lecture des tâches seulement · tasks:write',
        reason: 'une portée inconnue de l’app s’affiche telle quelle');
  });

  test('dernière utilisation d’un jeton de lecture', () async {
    await initializeDateFormatting('fr');
    final l = lookupAppLocalizations(const Locale('fr'));
    expect(tokenUseLabel(l, 'fr', null), 'Jamais utilisé');
    expect(tokenUseLabel(l, 'fr', DateTime(2026, 12, 20, 18, 5)), startsWith('Dernière utilisation le 20 déc. 2026'));
  });
}
