/// Clés de tâche « CLK-42 » (plans/04-tickets.md §3, plans/23-fiche-de-tache.md) : préfixe du workspace et numéro
/// posé par le serveur. Même analyse que `services/app/services/task_keys.py` (mêmes cas de test).
library;

import '../data/drift/database.dart' show Task, Workspace;
import 'text_search.dart' show fold;

/// Préfixe par défaut, tant que la ligne du workspace n'a pas été répliquée.
const defaultTaskKeyPrefix = 'CLK';

/// Préfixe valide : 2 à 10 lettres majuscules ou chiffres, commençant par une lettre (contrainte de la base).
final taskKeyPrefixPattern = RegExp(r'^[A-Z][A-Z0-9]{1,9}$');

String taskKeyPrefixOf(Workspace? ws) => ws?.taskKeyPrefix ?? defaultTaskKeyPrefix;

/// « CLK-42 », ou null tant que la tâche créée hors ligne n'a pas reçu son numéro.
String? taskKey(Task? task, Workspace? ws) =>
    task?.number == null ? null : '${taskKeyPrefixOf(ws)}-${task!.number}';

RegExp _pattern(String prefix) =>
    RegExp('(?<![A-Za-z0-9])${RegExp.escape(prefix)}-(\\d{1,9})(?!\\d)', caseSensitive: false);

/// Numéros des clés citées dans [text] (message de commit, nom de branche, titre), sans doublon, dans l'ordre.
List<int> taskNumbers(String? text, String prefix) {
  final seen = <int>[];
  for (final m in _pattern(prefix).allMatches(text ?? '')) {
    final n = int.parse(m.group(1)!);
    if (!seen.contains(n)) seen.add(n);
  }
  return seen;
}

/// Numéro d'une clé donnée seule (« CLK-42 », « clk-42 ») ; null pour toute autre chose.
int? taskNumber(String? key, String prefix) {
  final m = RegExp('^${RegExp.escape(prefix)}-(\\d{1,9})\$', caseSensitive: false).firstMatch((key ?? '').trim());
  return m == null ? null : int.parse(m.group(1)!);
}

/// Nom de branche proposé : `clk-42-<titre en minuscules, sans accents, mots séparés par des tirets>`, au plus
/// 60 caractères ; null sans numéro.
String? branchName(Task task, Workspace? ws) {
  final key = taskKey(task, ws);
  if (key == null) return null;
  final words = fold(task.name).split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty);
  var name = key.toLowerCase();
  for (final w in words) {
    if (name.length + 1 + w.length > 60) break;
    name = '$name-$w';
  }
  return name;
}
