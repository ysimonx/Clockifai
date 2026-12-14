import 'package:clockifai/core/widgets/common.dart';
import 'package:clockifai/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bouton Facturable des fenêtres d'entrée : l'état s'écrit en toutes lettres, sans coche.
void main() {
  testWidgets('« Facturable » ou « Non facturable », basculé d’un geste ; lecture seule sans action', (tester) async {
    var billable = true;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => Column(children: [
            BillableChip(value: billable, onChanged: (v) => setState(() => billable = v)),
            const BillableChip(value: false),
          ]),
        ),
      ),
    ));
    expect(find.text('Facturable'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing, reason: 'plus de coche');
    expect(tester.widget<FilterChip>(find.byType(FilterChip).first).selected, isTrue);

    await tester.tap(find.text('Facturable'));
    await tester.pumpAndSettle();
    expect(billable, isFalse);
    expect(find.text('Facturable'), findsNothing);
    expect(find.text('Non facturable'), findsNWidgets(2));
    expect(find.byIcon(Icons.money_off), findsNWidgets(2));
    expect(tester.widget<FilterChip>(find.byType(FilterChip).last).onSelected, isNull, reason: 'lecture seule');
  });
}
