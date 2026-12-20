import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @account.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get account;

  /// No description provided for @activate.
  ///
  /// In fr, this message translates to:
  /// **'Réactiver'**
  String get activate;

  /// No description provided for @addHoliday.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un jour férié'**
  String get addHoliday;

  /// No description provided for @addLine.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une ligne'**
  String get addLine;

  /// No description provided for @addManualEntry.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une entrée'**
  String get addManualEntry;

  /// No description provided for @addRow.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une ligne'**
  String get addRow;

  /// No description provided for @addTags.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des tags'**
  String get addTags;

  /// No description provided for @addTask.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une tâche'**
  String get addTask;

  /// No description provided for @addTimeForOthers.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter du temps pour d\'autres'**
  String get addTimeForOthers;

  /// No description provided for @adminOnlySettings.
  ///
  /// In fr, this message translates to:
  /// **'Seuls les administrateurs peuvent modifier ces réglages.'**
  String get adminOnlySettings;

  /// No description provided for @agentBadge.
  ///
  /// In fr, this message translates to:
  /// **'Agent'**
  String get agentBadge;

  /// No description provided for @agentBillableHelp.
  ///
  /// In fr, this message translates to:
  /// **'Pour les sessions de Claude Code rattachées à ce projet'**
  String get agentBillableHelp;

  /// No description provided for @agentBillableWorkspace.
  ///
  /// In fr, this message translates to:
  /// **'Comme le réglage du workspace'**
  String get agentBillableWorkspace;

  /// No description provided for @agentBilling.
  ///
  /// In fr, this message translates to:
  /// **'Temps des agents Claude'**
  String get agentBilling;

  /// No description provided for @agentBillingHelp.
  ///
  /// In fr, this message translates to:
  /// **'Facturable ou non quand Claude Code enregistre une session ; un projet peut faire exception. Les entrées déjà enregistrées ne changent pas'**
  String get agentBillingHelp;

  /// No description provided for @agentBillingLikeHumans.
  ///
  /// In fr, this message translates to:
  /// **'Facturable comme le temps des personnes'**
  String get agentBillingLikeHumans;

  /// No description provided for @agentBillingNever.
  ///
  /// In fr, this message translates to:
  /// **'Jamais facturable'**
  String get agentBillingNever;

  /// No description provided for @agentCardLink.
  ///
  /// In fr, this message translates to:
  /// **'Voir sa fiche dans l\'équipe'**
  String get agentCardLink;

  /// No description provided for @agentInactive.
  ///
  /// In fr, this message translates to:
  /// **'Votre agent a été désactivé ou retiré par un administrateur : vos sessions Claude Code ne produisent plus de temps.'**
  String get agentInactive;

  /// No description provided for @agentRestored.
  ///
  /// In fr, this message translates to:
  /// **'Agent restauré : les sessions Claude Code de son pilote produisent de nouveau du temps.'**
  String get agentRestored;

  /// No description provided for @agents.
  ///
  /// In fr, this message translates to:
  /// **'Agents'**
  String get agents;

  /// No description provided for @agentsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Agents Claude : leur temps est enregistré par Claude Code, un agent par personne qui a connecté un poste (Paramètres › Intégrations).'**
  String get agentsHelp;

  /// No description provided for @quickEntry.
  ///
  /// In fr, this message translates to:
  /// **'Saisie express'**
  String get quickEntry;

  /// No description provided for @quickEntryHint.
  ///
  /// In fr, this message translates to:
  /// **'Ce que vous avez fait, en clair : « 1h20 point hebdo interne »'**
  String get quickEntryHint;

  /// No description provided for @quickEntryTry.
  ///
  /// In fr, this message translates to:
  /// **'Essayer :'**
  String get quickEntryTry;

  /// No description provided for @quickEntryHelp.
  ///
  /// In fr, this message translates to:
  /// **'Durée (1h20, 45min) ou plage (9h-10h30), jour (hier, vendredi), projet ou tâche, #tag, « non facturable » : dans n’importe quel ordre. Entrée pour enregistrer, Échap pour effacer.'**
  String get quickEntryHelp;

  /// No description provided for @quickDurationMissing.
  ///
  /// In fr, this message translates to:
  /// **'durée ?'**
  String get quickDurationMissing;

  /// No description provided for @quickProjectMissing.
  ///
  /// In fr, this message translates to:
  /// **'projet ?'**
  String get quickProjectMissing;

  /// No description provided for @quickInGap.
  ///
  /// In fr, this message translates to:
  /// **'dans un créneau vide'**
  String get quickInGap;

  /// No description provided for @quickAdded.
  ///
  /// In fr, this message translates to:
  /// **'Ajouté : {description} · {day}, {range}'**
  String quickAdded(String description, String day, String range);

  /// No description provided for @appearance.
  ///
  /// In fr, this message translates to:
  /// **'Apparence'**
  String get appearance;

  /// No description provided for @appearanceSystem.
  ///
  /// In fr, this message translates to:
  /// **'Comme le système'**
  String get appearanceSystem;

  /// No description provided for @appearanceLight.
  ///
  /// In fr, this message translates to:
  /// **'Claire'**
  String get appearanceLight;

  /// No description provided for @appearanceDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get appearanceDark;

  /// No description provided for @journalHeroPending.
  ///
  /// In fr, this message translates to:
  /// **'Votre journée est presque prête'**
  String get journalHeroPending;

  /// No description provided for @journalHeroPendingText.
  ///
  /// In fr, this message translates to:
  /// **'{total} reconstituées, dont {proposed} proposées : {count, plural, =1{1 proposition à confirmer} other{{count} propositions à confirmer}}.'**
  String journalHeroPendingText(String total, String proposed, int count);

  /// No description provided for @journalHeroGaps.
  ///
  /// In fr, this message translates to:
  /// **'Il reste des créneaux vides'**
  String get journalHeroGaps;

  /// No description provided for @journalHeroGapsText.
  ///
  /// In fr, this message translates to:
  /// **'Touchez un créneau en pointillé pour le remplir, ou glissez sur la ligne « Vous ».'**
  String get journalHeroGapsText;

  /// No description provided for @journalHeroGapsClaudeText.
  ///
  /// In fr, this message translates to:
  /// **'Le temps de Claude compte déjà : il ne reste que les trous. Touchez un créneau en pointillé pour le remplir, ou glissez sur la ligne « Vous ».'**
  String get journalHeroGapsClaudeText;

  /// No description provided for @journalHeroDone.
  ///
  /// In fr, this message translates to:
  /// **'Journée complète'**
  String get journalHeroDone;

  /// No description provided for @journalHeroDoneText.
  ///
  /// In fr, this message translates to:
  /// **'{total} saisies, rien à confirmer.'**
  String journalHeroDoneText(String total);

  /// No description provided for @journalHeroDoneClaudeText.
  ///
  /// In fr, this message translates to:
  /// **'{mine} saisies et {claude} avec Claude, rien à confirmer.'**
  String journalHeroDoneClaudeText(String mine, String claude);

  /// No description provided for @journalHeroNothing.
  ///
  /// In fr, this message translates to:
  /// **'Rien à proposer pour ce jour'**
  String get journalHeroNothing;

  /// No description provided for @journalHeroNothingText.
  ///
  /// In fr, this message translates to:
  /// **'{total} saisies.'**
  String journalHeroNothingText(String total);

  /// No description provided for @journalConfirmAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout confirmer · {count}'**
  String journalConfirmAll(int count);

  /// No description provided for @journalReviewOne.
  ///
  /// In fr, this message translates to:
  /// **'Revoir une par une'**
  String get journalReviewOne;

  /// No description provided for @journalYou.
  ///
  /// In fr, this message translates to:
  /// **'Vous'**
  String get journalYou;

  /// No description provided for @journalToFill.
  ///
  /// In fr, this message translates to:
  /// **'{duration} à saisir'**
  String journalToFill(String duration);

  /// No description provided for @journalHint.
  ///
  /// In fr, this message translates to:
  /// **'Glisser sur le vide : créer · tirer un bord ou le bloc : ajuster · Entrée : confirmer · Retour arrière : ignorer · flèches : décaler'**
  String get journalHint;

  /// No description provided for @journalProposed.
  ///
  /// In fr, this message translates to:
  /// **'Proposé par Clockifai'**
  String get journalProposed;

  /// No description provided for @journalSourceHabit.
  ///
  /// In fr, this message translates to:
  /// **'Habitude'**
  String get journalSourceHabit;

  /// No description provided for @journalSourcePlanning.
  ///
  /// In fr, this message translates to:
  /// **'Planning'**
  String get journalSourcePlanning;

  /// No description provided for @journalLogged.
  ///
  /// In fr, this message translates to:
  /// **'Saisi'**
  String get journalLogged;

  /// No description provided for @journalRunning.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get journalRunning;

  /// No description provided for @journalNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle entrée'**
  String get journalNew;

  /// No description provided for @journalWhy.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi ce bloc'**
  String get journalWhy;

  /// No description provided for @journalReasonHabitWeekday.
  ///
  /// In fr, this message translates to:
  /// **'Habitude : {count} fois sur les {of} dernières semaines, le même jour, vers {time}'**
  String journalReasonHabitWeekday(int count, int of, String time);

  /// No description provided for @journalReasonHabitDaily.
  ///
  /// In fr, this message translates to:
  /// **'Habitude : {count} jours sur les {of} derniers jours travaillés, vers {time}'**
  String journalReasonHabitDaily(int count, int of, String time);

  /// No description provided for @journalReasonPlanned.
  ///
  /// In fr, this message translates to:
  /// **'Planning : {duration} prévues sur ce projet'**
  String journalReasonPlanned(String duration);

  /// No description provided for @journalReasonAlreadyLogged.
  ///
  /// In fr, this message translates to:
  /// **'Déjà saisi sur ce projet aujourd’hui : {duration}'**
  String journalReasonAlreadyLogged(String duration);

  /// No description provided for @journalReasonNew.
  ///
  /// In fr, this message translates to:
  /// **'Créé sur la frise : choisissez le projet, puis enregistrez.'**
  String get journalReasonNew;

  /// No description provided for @journalPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Rien de vos fichiers ni de vos messages : seulement des heures, vos entrées passées, le planning et les sessions de Claude.'**
  String get journalPrivacy;

  /// No description provided for @journalConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get journalConfirm;

  /// No description provided for @journalIgnore.
  ///
  /// In fr, this message translates to:
  /// **'Ignorer'**
  String get journalIgnore;

  /// No description provided for @journalEditEntry.
  ///
  /// In fr, this message translates to:
  /// **'Modifier…'**
  String get journalEditEntry;

  /// No description provided for @journalAdded.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée ajoutée} other{{count} entrées ajoutées}} · {duration}'**
  String journalAdded(int count, String duration);

  /// No description provided for @journalIgnored.
  ///
  /// In fr, this message translates to:
  /// **'Proposition ignorée'**
  String get journalIgnored;

  /// No description provided for @journalSummary.
  ///
  /// In fr, this message translates to:
  /// **'Bilan du jour'**
  String get journalSummary;

  /// No description provided for @journalConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Confirmé'**
  String get journalConfirmed;

  /// No description provided for @journalCoveredByClaude.
  ///
  /// In fr, this message translates to:
  /// **'Couvert par Claude'**
  String get journalCoveredByClaude;

  /// No description provided for @journalToConfirm.
  ///
  /// In fr, this message translates to:
  /// **'À confirmer'**
  String get journalToConfirm;

  /// No description provided for @journalTarget.
  ///
  /// In fr, this message translates to:
  /// **'sur {duration}'**
  String journalTarget(String duration);

  /// No description provided for @journalTypicalDay.
  ///
  /// In fr, this message translates to:
  /// **'Journée type : {start} – {end}, d’après vos semaines passées'**
  String journalTypicalDay(String start, String end);

  /// No description provided for @journalTypicalDefault.
  ///
  /// In fr, this message translates to:
  /// **'Journée type par défaut : {start} – {end}'**
  String journalTypicalDefault(String start, String end);

  /// No description provided for @journalDescriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'Qu’avez-vous fait ?'**
  String get journalDescriptionHint;

  /// No description provided for @journalDayRing.
  ///
  /// In fr, this message translates to:
  /// **'{day} : journée remplie à {percent} %'**
  String journalDayRing(String day, int percent);

  /// No description provided for @journalBackToToday.
  ///
  /// In fr, this message translates to:
  /// **'Revenir à aujourd’hui'**
  String get journalBackToToday;

  /// No description provided for @aiUsage.
  ///
  /// In fr, this message translates to:
  /// **'Usage IA'**
  String get aiUsage;

  /// No description provided for @aiUsageHelp.
  ///
  /// In fr, this message translates to:
  /// **'Tokens consommés par Claude et coût estimé au tarif de l\'API d\'Anthropic, en dollars US. Avec un abonnement Claude (Pro, Max), ce n\'est pas une dépense réelle.'**
  String get aiUsageHelp;

  /// No description provided for @aiTokens.
  ///
  /// In fr, this message translates to:
  /// **'{tokens} tokens'**
  String aiTokens(String tokens);

  /// No description provided for @aiCostEstimated.
  ///
  /// In fr, this message translates to:
  /// **'Coût IA estimé'**
  String get aiCostEstimated;

  /// No description provided for @aiRequests.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 appel} other{{count} appels}}'**
  String aiRequests(int count);

  /// No description provided for @aiUsageBreakdown.
  ///
  /// In fr, this message translates to:
  /// **'Entrée {input} · sortie {output} · cache écrit {written} · cache lu {read}'**
  String aiUsageBreakdown(
    String input,
    String output,
    String written,
    String read,
  );

  /// No description provided for @aiUnknownPrice.
  ///
  /// In fr, this message translates to:
  /// **'tarif inconnu'**
  String get aiUnknownPrice;

  /// No description provided for @aiFastMode.
  ///
  /// In fr, this message translates to:
  /// **'mode rapide'**
  String get aiFastMode;

  /// No description provided for @aiEffort.
  ///
  /// In fr, this message translates to:
  /// **'effort {level}'**
  String aiEffort(String level);

  /// No description provided for @agentsWorking.
  ///
  /// In fr, this message translates to:
  /// **'Claude travaille'**
  String get agentsWorking;

  /// No description provided for @agentsWorkingHelp.
  ///
  /// In fr, this message translates to:
  /// **'Sessions Claude Code en cours de votre agent. Sans activité pendant 10 minutes, une session se clôt à l\'heure de sa dernière action. Touchez une session pour changer son projet, lui créer une tâche ou changer sa description.'**
  String get agentsWorkingHelp;

  /// No description provided for @agentTimeOf.
  ///
  /// In fr, this message translates to:
  /// **'Temps de {name} : vous pouvez corriger ses entrées, pas en ajouter.'**
  String agentTimeOf(String name);

  /// No description provided for @allClients.
  ///
  /// In fr, this message translates to:
  /// **'Tous les clients'**
  String get allClients;

  /// No description provided for @allMembers.
  ///
  /// In fr, this message translates to:
  /// **'Tous les membres'**
  String get allMembers;

  /// No description provided for @allProjects.
  ///
  /// In fr, this message translates to:
  /// **'Tous les projets'**
  String get allProjects;

  /// No description provided for @allowance.
  ///
  /// In fr, this message translates to:
  /// **'Droit annuel'**
  String get allowance;

  /// No description provided for @allowanceOverrideHelp.
  ///
  /// In fr, this message translates to:
  /// **'Laisser vide pour appliquer le droit de la politique ({value}).'**
  String allowanceOverrideHelp(String value);

  /// No description provided for @alwaysAttachRepo.
  ///
  /// In fr, this message translates to:
  /// **'Toujours rattacher ce dépôt à ce projet'**
  String get alwaysAttachRepo;

  /// No description provided for @alwaysAttachRepoHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les prochaines sessions de Claude dans ce dépôt iront dans ce projet, sans tâche, et ses entrées sans projet de la semaine aussi.'**
  String get alwaysAttachRepoHelp;

  /// No description provided for @amount.
  ///
  /// In fr, this message translates to:
  /// **'Montant'**
  String get amount;

  /// No description provided for @annualAllowance.
  ///
  /// In fr, this message translates to:
  /// **'Droit annuel'**
  String get annualAllowance;

  /// No description provided for @apply.
  ///
  /// In fr, this message translates to:
  /// **'Appliquer'**
  String get apply;

  /// No description provided for @applyRateApply.
  ///
  /// In fr, this message translates to:
  /// **'Appliquer'**
  String get applyRateApply;

  /// No description provided for @applyRateBody.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée non facturée a gardé un autre taux.} other{{count} entrées non facturées ont gardé un autre taux.}} Le nouveau taux vaut pour les nouvelles entrées ; l\'appliquer aussi à celles-ci ?'**
  String applyRateBody(num count);

  /// No description provided for @applyRateKeep.
  ///
  /// In fr, this message translates to:
  /// **'Seulement les nouvelles'**
  String get applyRateKeep;

  /// No description provided for @applyRateTitle.
  ///
  /// In fr, this message translates to:
  /// **'Appliquer le nouveau taux ?'**
  String get applyRateTitle;

  /// No description provided for @applyRounding.
  ///
  /// In fr, this message translates to:
  /// **'Arrondi {minutes} min'**
  String applyRounding(int minutes);

  /// No description provided for @applyMinimum.
  ///
  /// In fr, this message translates to:
  /// **'Minimum {minutes} min par séance'**
  String applyMinimum(int minutes);

  /// No description provided for @attendance.
  ///
  /// In fr, this message translates to:
  /// **'Présence'**
  String get attendance;

  /// No description provided for @attendanceHelp.
  ///
  /// In fr, this message translates to:
  /// **'Tout le temps de chaque personne, quels que soient le projet et le client. Prévu : la capacité journalière des jours ouvrés, hors jours fériés et absences approuvées.'**
  String get attendanceHelp;

  /// No description provided for @attendanceArrival.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée'**
  String get attendanceArrival;

  /// No description provided for @attendanceDeparture.
  ///
  /// In fr, this message translates to:
  /// **'Départ'**
  String get attendanceDeparture;

  /// No description provided for @attendanceBreaks.
  ///
  /// In fr, this message translates to:
  /// **'Pauses'**
  String get attendanceBreaks;

  /// No description provided for @attendanceWorked.
  ///
  /// In fr, this message translates to:
  /// **'Travaillé'**
  String get attendanceWorked;

  /// No description provided for @attendanceExpected.
  ///
  /// In fr, this message translates to:
  /// **'Prévu'**
  String get attendanceExpected;

  /// No description provided for @attendanceDifference.
  ///
  /// In fr, this message translates to:
  /// **'Écart'**
  String get attendanceDifference;

  /// No description provided for @attendanceOvertime.
  ///
  /// In fr, this message translates to:
  /// **'Heures sup : {time}'**
  String attendanceOvertime(String time);

  /// No description provided for @attendanceMissing.
  ///
  /// In fr, this message translates to:
  /// **'Manque : {time}'**
  String attendanceMissing(String time);

  /// No description provided for @attendanceHoliday.
  ///
  /// In fr, this message translates to:
  /// **'Férié'**
  String get attendanceHoliday;

  /// No description provided for @attendanceTimeOff.
  ///
  /// In fr, this message translates to:
  /// **'Absence'**
  String get attendanceTimeOff;

  /// No description provided for @exportAttendanceCsv.
  ///
  /// In fr, this message translates to:
  /// **'Présence (CSV)'**
  String get exportAttendanceCsv;

  /// No description provided for @sharedReports.
  ///
  /// In fr, this message translates to:
  /// **'Rapports partagés'**
  String get sharedReports;

  /// No description provided for @sharedReportsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Un lien en lecture seule, sans compte, pour un client ou un comptable. La période se recalcule à chaque ouverture ; le lien cesse de fonctionner si son auteur n\'est plus manager.'**
  String get sharedReportsHelp;

  /// No description provided for @noSharedReports.
  ///
  /// In fr, this message translates to:
  /// **'Aucun rapport partagé pour l\'instant.'**
  String get noSharedReports;

  /// No description provided for @shareThisReport.
  ///
  /// In fr, this message translates to:
  /// **'Partager ce rapport'**
  String get shareThisReport;

  /// No description provided for @sharedReportName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du rapport'**
  String get sharedReportName;

  /// No description provided for @sharedReportNameHint.
  ///
  /// In fr, this message translates to:
  /// **'ex. Site vitrine — ACME'**
  String get sharedReportNameHint;

  /// No description provided for @sharedReportPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Période : {period}, avec les filtres affichés.'**
  String sharedReportPeriod(String period);

  /// No description provided for @sharedDetailed.
  ///
  /// In fr, this message translates to:
  /// **'Avec le détail des entrées (descriptions comprises)'**
  String get sharedDetailed;

  /// No description provided for @sharedDetailedShort.
  ///
  /// In fr, this message translates to:
  /// **'détail des entrées'**
  String get sharedDetailedShort;

  /// No description provided for @sharedAmounts.
  ///
  /// In fr, this message translates to:
  /// **'Avec les montants'**
  String get sharedAmounts;

  /// No description provided for @sharedPublicLink.
  ///
  /// In fr, this message translates to:
  /// **'Lien public'**
  String get sharedPublicLink;

  /// No description provided for @sharedPublicLinkHelp.
  ///
  /// In fr, this message translates to:
  /// **'Toute personne qui a le lien lit le rapport.'**
  String get sharedPublicLinkHelp;

  /// No description provided for @sharedLinkOff.
  ///
  /// In fr, this message translates to:
  /// **'lien fermé'**
  String get sharedLinkOff;

  /// No description provided for @sharedLinkOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir le lien public'**
  String get sharedLinkOpen;

  /// No description provided for @sharedLinkClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer le lien public'**
  String get sharedLinkClose;

  /// No description provided for @sharedNewLink.
  ///
  /// In fr, this message translates to:
  /// **'Changer de lien (l\'ancien ne marchera plus)'**
  String get sharedNewLink;

  /// No description provided for @deleteSharedReport.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le rapport partagé ?'**
  String get deleteSharedReport;

  /// No description provided for @deleteSharedReportMessage.
  ///
  /// In fr, this message translates to:
  /// **'Son lien ne fonctionnera plus.'**
  String get deleteSharedReportMessage;

  /// No description provided for @open.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir'**
  String get open;

  /// No description provided for @sharedSchedule.
  ///
  /// In fr, this message translates to:
  /// **'Envoi par email'**
  String get sharedSchedule;

  /// No description provided for @sharedScheduleNone.
  ///
  /// In fr, this message translates to:
  /// **'Jamais'**
  String get sharedScheduleNone;

  /// No description provided for @sharedScheduleWeekly.
  ///
  /// In fr, this message translates to:
  /// **'Chaque semaine (la semaine passée)'**
  String get sharedScheduleWeekly;

  /// No description provided for @sharedScheduleMonthly.
  ///
  /// In fr, this message translates to:
  /// **'Chaque mois (le mois passé)'**
  String get sharedScheduleMonthly;

  /// No description provided for @sharedScheduleHelp.
  ///
  /// In fr, this message translates to:
  /// **'À 8 h le premier jour de la semaine ou du mois, avec le PDF en pièce jointe. Le premier envoi couvre la période en cours, une fois finie.'**
  String get sharedScheduleHelp;

  /// No description provided for @sharedNoMail.
  ///
  /// In fr, this message translates to:
  /// **'Pas de serveur d\'envoi d\'emails sur cette installation.'**
  String get sharedNoMail;

  /// No description provided for @sharedRecipients.
  ///
  /// In fr, this message translates to:
  /// **'Destinataires'**
  String get sharedRecipients;

  /// No description provided for @sharedRecipientsHint.
  ///
  /// In fr, this message translates to:
  /// **'adresses séparées par des virgules'**
  String get sharedRecipientsHint;

  /// No description provided for @sharedWeeklyShort.
  ///
  /// In fr, this message translates to:
  /// **'chaque semaine'**
  String get sharedWeeklyShort;

  /// No description provided for @sharedMonthlyShort.
  ///
  /// In fr, this message translates to:
  /// **'chaque mois'**
  String get sharedMonthlyShort;

  /// No description provided for @sharedRecipientsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 destinataire} other{{count} destinataires}}'**
  String sharedRecipientsCount(int count);

  /// No description provided for @sharedEditSchedule.
  ///
  /// In fr, this message translates to:
  /// **'Envoi par email…'**
  String get sharedEditSchedule;

  /// No description provided for @approvals.
  ///
  /// In fr, this message translates to:
  /// **'Approbations'**
  String get approvals;

  /// No description provided for @approve.
  ///
  /// In fr, this message translates to:
  /// **'Approuver'**
  String get approve;

  /// No description provided for @approvedPeriodFor.
  ///
  /// In fr, this message translates to:
  /// **'Période déjà approuvée pour {name}.'**
  String approvedPeriodFor(String name);

  /// No description provided for @approvers.
  ///
  /// In fr, this message translates to:
  /// **'Approbateurs'**
  String get approvers;

  /// No description provided for @approversManagers.
  ///
  /// In fr, this message translates to:
  /// **'Managers'**
  String get approversManagers;

  /// No description provided for @approversManagersAndTeamManagers.
  ///
  /// In fr, this message translates to:
  /// **'Managers et chefs d\'équipe'**
  String get approversManagersAndTeamManagers;

  /// No description provided for @archive.
  ///
  /// In fr, this message translates to:
  /// **'Archiver'**
  String get archive;

  /// No description provided for @archived.
  ///
  /// In fr, this message translates to:
  /// **'Archivé'**
  String get archived;

  /// No description provided for @autoStopTimers.
  ///
  /// In fr, this message translates to:
  /// **'Arrêt automatique des chronomètres'**
  String get autoStopTimers;

  /// No description provided for @autoStopTimersHelp.
  ///
  /// In fr, this message translates to:
  /// **'Arrête les chronomètres oubliés après cette durée'**
  String get autoStopTimersHelp;

  /// No description provided for @balancesFor.
  ///
  /// In fr, this message translates to:
  /// **'Mes soldes {year}'**
  String balancesFor(int year);

  /// No description provided for @billable.
  ///
  /// In fr, this message translates to:
  /// **'Facturable'**
  String get billable;

  /// No description provided for @billableAndNot.
  ///
  /// In fr, this message translates to:
  /// **'Facturable ou non'**
  String get billableAndNot;

  /// No description provided for @billableByDefault.
  ///
  /// In fr, this message translates to:
  /// **'Facturable par défaut'**
  String get billableByDefault;

  /// No description provided for @billableRate.
  ///
  /// In fr, this message translates to:
  /// **'Taux facturable (par heure)'**
  String get billableRate;

  /// No description provided for @billableTime.
  ///
  /// In fr, this message translates to:
  /// **'Temps facturable'**
  String get billableTime;

  /// No description provided for @billing.
  ///
  /// In fr, this message translates to:
  /// **'Facturation'**
  String get billing;

  /// No description provided for @billingAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse de facturation'**
  String get billingAddress;

  /// No description provided for @billingEmail.
  ///
  /// In fr, this message translates to:
  /// **'Email de facturation'**
  String get billingEmail;

  /// No description provided for @budgetHours.
  ///
  /// In fr, this message translates to:
  /// **'Budget (heures)'**
  String get budgetHours;

  /// No description provided for @budgetAmount.
  ///
  /// In fr, this message translates to:
  /// **'Budget (montant)'**
  String get budgetAmount;

  /// No description provided for @budgetAmountUsed.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du budget de {amount}'**
  String budgetAmountUsed(int percent, String amount);

  /// No description provided for @editTask.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la tâche'**
  String get editTask;

  /// No description provided for @estimate.
  ///
  /// In fr, this message translates to:
  /// **'Estimation'**
  String get estimate;

  /// No description provided for @estimateHint.
  ///
  /// In fr, this message translates to:
  /// **'ex. 4h, 1:30, 2,5'**
  String get estimateHint;

  /// No description provided for @estimateUsed.
  ///
  /// In fr, this message translates to:
  /// **'{used} sur {estimate} estimées'**
  String estimateUsed(String used, String estimate);

  /// No description provided for @watchList.
  ///
  /// In fr, this message translates to:
  /// **'À surveiller'**
  String get watchList;

  /// No description provided for @watchListHelp.
  ///
  /// In fr, this message translates to:
  /// **'Projets et tâches à 80 % ou plus de leur budget ou de leur estimation. Les managers reçoivent aussi un email à 80 % puis à 100 %.'**
  String get watchListHelp;

  /// No description provided for @watchHours.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du budget en heures ({used} sur {budget})'**
  String watchHours(int percent, String used, String budget);

  /// No description provided for @watchAmount.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du budget en montant ({used} sur {budget})'**
  String watchAmount(int percent, String used, String budget);

  /// No description provided for @watchEstimate.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % de l\'estimation ({used} sur {budget})'**
  String watchEstimate(int percent, String used, String budget);

  /// No description provided for @budgetUsed.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du budget de {hours} h'**
  String budgetUsed(int percent, int hours);

  /// No description provided for @watchHoursMonth.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du forfait du mois en heures ({used} sur {budget})'**
  String watchHoursMonth(int percent, String used, String budget);

  /// No description provided for @watchAmountMonth.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du forfait du mois en montant ({used} sur {budget})'**
  String watchAmountMonth(int percent, String used, String budget);

  /// No description provided for @watchPrepaid.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du carnet d\'heures ({used} sur {budget})'**
  String watchPrepaid(int percent, String used, String budget);

  /// No description provided for @budgetMonthUsed.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du forfait mensuel de {hours} h'**
  String budgetMonthUsed(int percent, int hours);

  /// No description provided for @budgetMonthAmountUsed.
  ///
  /// In fr, this message translates to:
  /// **'{percent} % du forfait mensuel de {amount}'**
  String budgetMonthAmountUsed(int percent, String amount);

  /// No description provided for @prepaidLeft.
  ///
  /// In fr, this message translates to:
  /// **'Carnet : {used} sur {bought}, reste {left}'**
  String prepaidLeft(String used, String bought, String left);

  /// No description provided for @prepaidOver.
  ///
  /// In fr, this message translates to:
  /// **'Carnet dépassé de {over} ({used} sur {bought})'**
  String prepaidOver(String over, String used, String bought);

  /// No description provided for @prepaidEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Carnet d\'heures sans recharge'**
  String get prepaidEmpty;

  /// No description provided for @budgetPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Budget'**
  String get budgetPeriod;

  /// No description provided for @budgetPeriodTotal.
  ///
  /// In fr, this message translates to:
  /// **'Enveloppe du projet'**
  String get budgetPeriodTotal;

  /// No description provided for @budgetPeriodMonth.
  ///
  /// In fr, this message translates to:
  /// **'Forfait mensuel'**
  String get budgetPeriodMonth;

  /// No description provided for @budgetPeriodPrepaid.
  ///
  /// In fr, this message translates to:
  /// **'Carnet d\'heures'**
  String get budgetPeriodPrepaid;

  /// No description provided for @budgetPeriodTotalHelp.
  ///
  /// In fr, this message translates to:
  /// **'Heures et montant pour toute la durée du projet.'**
  String get budgetPeriodTotalHelp;

  /// No description provided for @budgetPeriodMonthHelp.
  ///
  /// In fr, this message translates to:
  /// **'Heures et montant pour chaque mois civil, sans report.'**
  String get budgetPeriodMonthHelp;

  /// No description provided for @budgetPeriodPrepaidHelp.
  ///
  /// In fr, this message translates to:
  /// **'Le budget est la somme des recharges ; le solde peut passer sous zéro.'**
  String get budgetPeriodPrepaidHelp;

  /// No description provided for @budgetCountsBillable.
  ///
  /// In fr, this message translates to:
  /// **'Seul le temps facturable compte, arrondi selon la règle du workspace.'**
  String get budgetCountsBillable;

  /// No description provided for @budgetHoursMonth.
  ///
  /// In fr, this message translates to:
  /// **'Heures par mois'**
  String get budgetHoursMonth;

  /// No description provided for @budgetAmountMonth.
  ///
  /// In fr, this message translates to:
  /// **'Montant par mois'**
  String get budgetAmountMonth;

  /// No description provided for @budgetCredits.
  ///
  /// In fr, this message translates to:
  /// **'Recharges'**
  String get budgetCredits;

  /// No description provided for @budgetCreditsTotal.
  ///
  /// In fr, this message translates to:
  /// **'{hours} achetées'**
  String budgetCreditsTotal(String hours);

  /// No description provided for @noBudgetCredits.
  ///
  /// In fr, this message translates to:
  /// **'Aucune recharge pour l\'instant.'**
  String get noBudgetCredits;

  /// No description provided for @addBudgetCredit.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une recharge'**
  String get addBudgetCredit;

  /// No description provided for @budgetCreditHours.
  ///
  /// In fr, this message translates to:
  /// **'Heures achetées'**
  String get budgetCreditHours;

  /// No description provided for @budgetCreditAmount.
  ///
  /// In fr, this message translates to:
  /// **'Prix payé (facultatif)'**
  String get budgetCreditAmount;

  /// No description provided for @budgetTracking.
  ///
  /// In fr, this message translates to:
  /// **'Suivi de budget'**
  String get budgetTracking;

  /// No description provided for @budgetReportName.
  ///
  /// In fr, this message translates to:
  /// **'Suivi de budget · {client}'**
  String budgetReportName(String client);

  /// No description provided for @timeReportName.
  ///
  /// In fr, this message translates to:
  /// **'Suivi du temps passé · {client}'**
  String timeReportName(String client);

  /// No description provided for @budgetReportsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Un lien en lecture seule pour le client, sans compte : les budgets de ses projets (enveloppe, forfait du mois, carnet d\'heures) ou, sans budget, son temps passé mois par mois, ses tickets et, en option, le détail des entrées. Seul le temps facturable compte, arrondi selon la règle du workspace, sans nom de personne.'**
  String get budgetReportsHelp;

  /// No description provided for @noBudgetReports.
  ///
  /// In fr, this message translates to:
  /// **'Aucun suivi partagé pour ce client.'**
  String get noBudgetReports;

  /// No description provided for @shareBudget.
  ///
  /// In fr, this message translates to:
  /// **'Partager le suivi'**
  String get shareBudget;

  /// No description provided for @budgetReportPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Période du détail des entrées'**
  String get budgetReportPeriod;

  /// No description provided for @budgetDetailed.
  ///
  /// In fr, this message translates to:
  /// **'Détail des entrées de la période (descriptions comprises)'**
  String get budgetDetailed;

  /// No description provided for @budgetOffered.
  ///
  /// In fr, this message translates to:
  /// **'Montrer le temps offert'**
  String get budgetOffered;

  /// No description provided for @budgetOfferedHelp.
  ///
  /// In fr, this message translates to:
  /// **'Le temps non facturable du client, à part et sans montant'**
  String get budgetOfferedHelp;

  /// No description provided for @budgetOfferedHide.
  ///
  /// In fr, this message translates to:
  /// **'Cacher le temps offert'**
  String get budgetOfferedHide;

  /// No description provided for @budgetOfferedShort.
  ///
  /// In fr, this message translates to:
  /// **'temps offert'**
  String get budgetOfferedShort;

  /// No description provided for @calendar.
  ///
  /// In fr, this message translates to:
  /// **'Calendrier'**
  String get calendar;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @cancelRequest.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la demande'**
  String get cancelRequest;

  /// No description provided for @cannotOpenLink.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'ouvrir {url}'**
  String cannotOpenLink(String url);

  /// No description provided for @changeRejected.
  ///
  /// In fr, this message translates to:
  /// **'Modification refusée par le serveur : {message}'**
  String changeRejected(String message);

  /// No description provided for @changeRejectedPermission.
  ///
  /// In fr, this message translates to:
  /// **'Modification refusée : droits insuffisants ou période verrouillée. Elle a été annulée.'**
  String get changeRejectedPermission;

  /// No description provided for @checkYourEmail.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez votre boîte mail pour confirmer votre compte.'**
  String get checkYourEmail;

  /// No description provided for @claudeCodeHelp.
  ///
  /// In fr, this message translates to:
  /// **'Le temps de vos sessions Claude Code, au nom de votre agent « {agent} »'**
  String claudeCodeHelp(String agent);

  /// No description provided for @claudeCodeIntro.
  ///
  /// In fr, this message translates to:
  /// **'Chaque session de Claude Code devient du temps de votre agent « {agent} », membre de l\'équipe : un chronomètre démarre au premier prompt et s\'arrête après 10 minutes sans activité, à l\'heure de la dernière activité. Connectez chaque poste où vous utilisez Claude Code (terminal, VSCode, app de bureau).'**
  String claudeCodeIntro(String agent);

  /// No description provided for @claudeCodeLocalInstance.
  ///
  /// In fr, this message translates to:
  /// **'Instance locale : Claude Code n\'accepte une marketplace qu\'en https, celle-ci est donc le dossier integrations/ de votre copie du dépôt.'**
  String get claudeCodeLocalInstance;

  /// No description provided for @claudeCodeRequirements.
  ///
  /// In fr, this message translates to:
  /// **'Il faut aussi python3 (sur Mac, les outils de développement : xcode-select --install).'**
  String get claudeCodeRequirements;

  /// No description provided for @claudeCodeStepCli.
  ///
  /// In fr, this message translates to:
  /// **'Si la commande claude est introuvable, installez-la d\'abord (l\'extension VSCode embarque sa propre copie, absente du terminal), puis ouvrez un nouveau terminal :'**
  String get claudeCodeStepCli;

  /// No description provided for @claudeCodeStepInstall.
  ///
  /// In fr, this message translates to:
  /// **'1. Installez le plugin Clockifai, une fois par ordinateur :'**
  String get claudeCodeStepInstall;

  /// No description provided for @openInVscode.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir dans VSCode'**
  String get openInVscode;

  /// No description provided for @claudeCodeOrTerminal.
  ///
  /// In fr, this message translates to:
  /// **'Ou dans un terminal, pour la ligne de commande et l\'app de bureau :'**
  String get claudeCodeOrTerminal;

  /// No description provided for @claudeCodeWaiting.
  ///
  /// In fr, this message translates to:
  /// **'En attente de ce poste…'**
  String get claudeCodeWaiting;

  /// No description provided for @claudeCodeConnected.
  ///
  /// In fr, this message translates to:
  /// **'« {name} » est connecté : le temps de Claude y est enregistré.'**
  String claudeCodeConnected(String name);

  /// No description provided for @claudeCodeStepStart.
  ///
  /// In fr, this message translates to:
  /// **'2. Ouvrez une nouvelle conversation Claude Code et envoyez un message : Claude vous donne le lien qui connecte ce poste.'**
  String get claudeCodeStepStart;

  /// No description provided for @claudeCodeStepLink.
  ///
  /// In fr, this message translates to:
  /// **'3. Ouvrez ce lien et touchez Connecter : le temps de Claude compte depuis le début de la session. Claude nomme la tâche de chaque sujet : à la première demande, autorisez l\'outil Clockifai.'**
  String get claudeCodeStepLink;

  /// No description provided for @connectTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connecter ce poste à Clockifai ?'**
  String get connectTitle;

  /// No description provided for @connectHelp.
  ///
  /// In fr, this message translates to:
  /// **'Le temps des sessions de Claude Code sur cet ordinateur sera enregistré au nom de votre agent.'**
  String get connectHelp;

  /// No description provided for @connectWarning.
  ///
  /// In fr, this message translates to:
  /// **'Ne continuez que si vous venez de lancer Claude Code sur cet ordinateur.'**
  String get connectWarning;

  /// No description provided for @connectAction.
  ///
  /// In fr, this message translates to:
  /// **'Connecter'**
  String get connectAction;

  /// No description provided for @connectGone.
  ///
  /// In fr, this message translates to:
  /// **'Ce lien a expiré ou a déjà servi. Ouvrez une nouvelle conversation Claude Code pour en obtenir un autre.'**
  String get connectGone;

  /// No description provided for @openClockifai.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir Clockifai'**
  String get openClockifai;

  /// No description provided for @connectDone.
  ///
  /// In fr, this message translates to:
  /// **'« {name} » est connecté. Vous pouvez retourner dans Claude Code.'**
  String connectDone(String name);

  /// No description provided for @claudeTasks.
  ///
  /// In fr, this message translates to:
  /// **'Tâches de Claude'**
  String get claudeTasks;

  /// No description provided for @claudeTasksHelp.
  ///
  /// In fr, this message translates to:
  /// **'Claude nomme l\'objectif de son travail (une tâche, par exemple le plan en cours) et chaque étape (une sous-tâche) : le temps de vos sessions y est rangé, dans le projet du dépôt. Un nom plus précis renomme au lieu d\'en créer un autre ; une tâche que vous choisissez reste.'**
  String get claudeTasksHelp;

  /// No description provided for @claudeTasksOff.
  ///
  /// In fr, this message translates to:
  /// **'Pas de tâche : le projet seulement'**
  String get claudeTasksOff;

  /// No description provided for @claudeTasksSession.
  ///
  /// In fr, this message translates to:
  /// **'Une tâche par session Claude Code'**
  String get claudeTasksSession;

  /// No description provided for @claudeTasksSubject.
  ///
  /// In fr, this message translates to:
  /// **'Une tâche par objectif, une sous-tâche par étape'**
  String get claudeTasksSubject;

  /// No description provided for @client.
  ///
  /// In fr, this message translates to:
  /// **'Client'**
  String get client;

  /// No description provided for @clients.
  ///
  /// In fr, this message translates to:
  /// **'Clients'**
  String get clients;

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @color.
  ///
  /// In fr, this message translates to:
  /// **'Couleur'**
  String get color;

  /// No description provided for @companyDetails.
  ///
  /// In fr, this message translates to:
  /// **'Coordonnées (adresse, SIRET, TVA…)'**
  String get companyDetails;

  /// No description provided for @companyDetailsHint.
  ///
  /// In fr, this message translates to:
  /// **'Affichées en en-tête des factures'**
  String get companyDetailsHint;

  /// No description provided for @companyName.
  ///
  /// In fr, this message translates to:
  /// **'Raison sociale'**
  String get companyName;

  /// No description provided for @computerName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du poste'**
  String get computerName;

  /// No description provided for @confirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirm;

  /// No description provided for @connectComputer.
  ///
  /// In fr, this message translates to:
  /// **'Connecter un poste'**
  String get connectComputer;

  /// No description provided for @connectedComputers.
  ///
  /// In fr, this message translates to:
  /// **'Postes connectés'**
  String get connectedComputers;

  /// No description provided for @connection.
  ///
  /// In fr, this message translates to:
  /// **'Connexion'**
  String get connection;

  /// No description provided for @continueEntry.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get continueEntry;

  /// No description provided for @copied.
  ///
  /// In fr, this message translates to:
  /// **'Copié.'**
  String get copied;

  /// No description provided for @copy.
  ///
  /// In fr, this message translates to:
  /// **'Copier'**
  String get copy;

  /// No description provided for @costRate.
  ///
  /// In fr, this message translates to:
  /// **'Coût (par heure)'**
  String get costRate;

  /// No description provided for @createAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer mon compte'**
  String get createAccount;

  /// No description provided for @createEntries.
  ///
  /// In fr, this message translates to:
  /// **'Créer les entrées'**
  String get createEntries;

  /// No description provided for @createProject.
  ///
  /// In fr, this message translates to:
  /// **'Créer un projet'**
  String get createProject;

  /// No description provided for @createTagNamed.
  ///
  /// In fr, this message translates to:
  /// **'Créer le tag « {name} »'**
  String createTagNamed(String name);

  /// No description provided for @createTask.
  ///
  /// In fr, this message translates to:
  /// **'Créer une tâche'**
  String get createTask;

  /// No description provided for @createTaskIn.
  ///
  /// In fr, this message translates to:
  /// **'Créer la tâche « {name} » dans :'**
  String createTaskIn(String name);

  /// No description provided for @createWorkspace.
  ///
  /// In fr, this message translates to:
  /// **'Créer un workspace'**
  String get createWorkspace;

  /// No description provided for @currency.
  ///
  /// In fr, this message translates to:
  /// **'Devise'**
  String get currency;

  /// No description provided for @currencyOverride.
  ///
  /// In fr, this message translates to:
  /// **'Devise spécifique (facultatif)'**
  String get currencyOverride;

  /// No description provided for @customRange.
  ///
  /// In fr, this message translates to:
  /// **'Période personnalisée'**
  String get customRange;

  /// No description provided for @date.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @day.
  ///
  /// In fr, this message translates to:
  /// **'Jour'**
  String get day;

  /// No description provided for @days.
  ///
  /// In fr, this message translates to:
  /// **'Jours'**
  String get days;

  /// No description provided for @daysRequested.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de jours'**
  String get daysRequested;

  /// No description provided for @daysShort.
  ///
  /// In fr, this message translates to:
  /// **'j'**
  String get daysShort;

  /// No description provided for @deactivate.
  ///
  /// In fr, this message translates to:
  /// **'Désactiver'**
  String get deactivate;

  /// No description provided for @decision.
  ///
  /// In fr, this message translates to:
  /// **'Décision'**
  String get decision;

  /// No description provided for @defaultHours.
  ///
  /// In fr, this message translates to:
  /// **'Horaires par défaut'**
  String get defaultHours;

  /// No description provided for @delete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get delete;

  /// No description provided for @deleteGroup.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le groupe'**
  String get deleteGroup;

  /// No description provided for @deleteGroupMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les membres restent dans le workspace ; les chefs d\'équipe n\'encadrent plus ce groupe.'**
  String get deleteGroupMessage;

  /// No description provided for @deleteInvoice.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la facture ?'**
  String get deleteInvoice;

  /// No description provided for @deleteInvoiceMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les entrées de temps redeviennent facturables.'**
  String get deleteInvoiceMessage;

  /// No description provided for @deletePolicy.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la politique ?'**
  String get deletePolicy;

  /// No description provided for @deleteSimilarEntries.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer les {count} entrées'**
  String deleteSimilarEntries(int count);

  /// No description provided for @undo.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get undo;

  /// No description provided for @presenceTitle.
  ///
  /// In fr, this message translates to:
  /// **'Présence chantier'**
  String get presenceTitle;

  /// No description provided for @presenceHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ce téléphone note votre arrivée et votre départ sur les chantiers ; Aujourd\'hui vous les propose, à confirmer. Votre position reste sur le téléphone : seules les heures servent.'**
  String get presenceHelp;

  /// No description provided for @presenceOn.
  ///
  /// In fr, this message translates to:
  /// **'Présence chantier activée sur ce téléphone.'**
  String get presenceOn;

  /// No description provided for @presenceDenied.
  ///
  /// In fr, this message translates to:
  /// **'Accès à la position refusé : autorisez-le dans les réglages du téléphone.'**
  String get presenceDenied;

  /// No description provided for @presenceServiceOff.
  ///
  /// In fr, this message translates to:
  /// **'Localisation indisponible : activez-la sur l\'appareil.'**
  String get presenceServiceOff;

  /// No description provided for @presenceForget.
  ///
  /// In fr, this message translates to:
  /// **'Oublier les heures notées'**
  String get presenceForget;

  /// No description provided for @presenceForgotten.
  ///
  /// In fr, this message translates to:
  /// **'Heures de présence effacées de ce téléphone.'**
  String get presenceForgotten;

  /// No description provided for @presenceNotification.
  ///
  /// In fr, this message translates to:
  /// **'Présence chantier : arrivée et départ notés sur ce téléphone'**
  String get presenceNotification;

  /// No description provided for @presenceRounding.
  ///
  /// In fr, this message translates to:
  /// **'Heures de présence chantier'**
  String get presenceRounding;

  /// No description provided for @presenceRoundingHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ce que proposent les téléphones des personnes qui ont activé la présence chantier.'**
  String get presenceRoundingHelp;

  /// No description provided for @presenceRoundingActual.
  ///
  /// In fr, this message translates to:
  /// **'Telles que détectées (à 5 minutes près)'**
  String get presenceRoundingActual;

  /// No description provided for @presenceRoundingPlanning.
  ///
  /// In fr, this message translates to:
  /// **'Calées sur la journée type, à moins de 30 minutes'**
  String get presenceRoundingPlanning;

  /// No description provided for @sitePosition.
  ///
  /// In fr, this message translates to:
  /// **'Position du chantier'**
  String get sitePosition;

  /// No description provided for @sitePositionHelp.
  ///
  /// In fr, this message translates to:
  /// **'Latitude et longitude, copiées d\'une carte, ou « Ici » sur place. Sert à la présence chantier.'**
  String get sitePositionHelp;

  /// No description provided for @sitePositionInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Attendu : latitude, longitude (48.8566, 2.3522)'**
  String get sitePositionInvalid;

  /// No description provided for @siteOnMap.
  ///
  /// In fr, this message translates to:
  /// **'Voir sur la carte'**
  String get siteOnMap;

  /// No description provided for @siteRadius.
  ///
  /// In fr, this message translates to:
  /// **'Rayon'**
  String get siteRadius;

  /// No description provided for @siteHere.
  ///
  /// In fr, this message translates to:
  /// **'Ici'**
  String get siteHere;

  /// No description provided for @journalSourcePresence.
  ///
  /// In fr, this message translates to:
  /// **'Chantier'**
  String get journalSourcePresence;

  /// No description provided for @journalSourceRecording.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrement'**
  String get journalSourceRecording;

  /// No description provided for @journalReasonRecording.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré de {start} à {end}'**
  String journalReasonRecording(String start, String end);

  /// No description provided for @journalReasonRecordingFolder.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré de {start} à {end}, dossier « {folder} »'**
  String journalReasonRecordingFolder(String start, String end, String folder);

  /// No description provided for @recordingFileFolder.
  ///
  /// In fr, this message translates to:
  /// **'Ranger le dossier « {folder} »…'**
  String recordingFileFolder(String folder);

  /// No description provided for @recordingFolderFiled.
  ///
  /// In fr, this message translates to:
  /// **'Dossier « {folder} » rangé dans {project}'**
  String recordingFolderFiled(String folder, String project);

  /// No description provided for @recordingFolderOffline.
  ///
  /// In fr, this message translates to:
  /// **'Clockifai est injoignable : réessayez une fois en ligne.'**
  String get recordingFolderOffline;

  /// No description provided for @recordingFolderNotSynced.
  ///
  /// In fr, this message translates to:
  /// **'Ce projet ou cette tâche n\'est pas encore arrivé sur le serveur : réessayez dans un instant.'**
  String get recordingFolderNotSynced;

  /// No description provided for @recordingFoldersTitle.
  ///
  /// In fr, this message translates to:
  /// **'Dossiers des enregistrements'**
  String get recordingFoldersTitle;

  /// No description provided for @recordingFoldersSummary.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 dossier} other{{count} dossiers}}, {filed, plural, =0{aucun rangé} =1{1 rangé} other{{filed} rangés}}'**
  String recordingFoldersSummary(int count, int filed);

  /// No description provided for @recordingFoldersHelp.
  ///
  /// In fr, this message translates to:
  /// **'Vos réunions et appels enregistrés (Plaud) sont proposés dans « Aujourd\'hui » avec le projet de leur dossier. Un dossier sans projet prend celui de son dossier parent ; sinon, rien n\'est deviné. Vous seul voyez ces dossiers et ces titres.'**
  String get recordingFoldersHelp;

  /// No description provided for @recordingFolderUnfiled.
  ///
  /// In fr, this message translates to:
  /// **'Non rangé : proposé sans projet'**
  String get recordingFolderUnfiled;

  /// No description provided for @recordingFolderInherited.
  ///
  /// In fr, this message translates to:
  /// **'Par le dossier « {folder} »'**
  String recordingFolderInherited(String folder);

  /// No description provided for @recordingFolderRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer le rangement'**
  String get recordingFolderRemove;

  /// No description provided for @entryFromRecording.
  ///
  /// In fr, this message translates to:
  /// **'D\'un enregistrement (réunion ou appel)'**
  String get entryFromRecording;

  /// No description provided for @journalReasonPresence.
  ///
  /// In fr, this message translates to:
  /// **'Sur le chantier de {from} à {to}, d\'après ce téléphone'**
  String journalReasonPresence(String from, String to);

  /// No description provided for @journalReasonPresenceSince.
  ///
  /// In fr, this message translates to:
  /// **'Sur le chantier depuis {from}, d\'après ce téléphone'**
  String journalReasonPresenceSince(String from);

  /// No description provided for @journalReasonPresenceRounded.
  ///
  /// In fr, this message translates to:
  /// **'Heures calées sur votre journée type (règle de l\'entreprise)'**
  String get journalReasonPresenceRounded;

  /// No description provided for @pendingCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 modification en attente} other{{count} modifications en attente}}'**
  String pendingCount(int count);

  /// No description provided for @dayNothingToCopy.
  ///
  /// In fr, this message translates to:
  /// **'Rien à copier de ce jour-là.'**
  String get dayNothingToCopy;

  /// No description provided for @likeYesterday.
  ///
  /// In fr, this message translates to:
  /// **'Comme hier'**
  String get likeYesterday;

  /// No description provided for @likeDay.
  ///
  /// In fr, this message translates to:
  /// **'Comme {day}'**
  String likeDay(String day);

  /// No description provided for @likeDate.
  ///
  /// In fr, this message translates to:
  /// **'Comme le {date}'**
  String likeDate(String date);

  /// No description provided for @duplicateToday.
  ///
  /// In fr, this message translates to:
  /// **'Dupliquer sur aujourd\'hui'**
  String get duplicateToday;

  /// No description provided for @morning.
  ///
  /// In fr, this message translates to:
  /// **'Matin'**
  String get morning;

  /// No description provided for @afternoon.
  ///
  /// In fr, this message translates to:
  /// **'Après-midi'**
  String get afternoon;

  /// No description provided for @dictate.
  ///
  /// In fr, this message translates to:
  /// **'Dicter'**
  String get dictate;

  /// No description provided for @dictationStop.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter la dictée'**
  String get dictationStop;

  /// No description provided for @dictationUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Dictée indisponible : micro refusé ou pas de reconnaissance vocale sur cet appareil.'**
  String get dictationUnavailable;

  /// No description provided for @teamAbsent.
  ///
  /// In fr, this message translates to:
  /// **'Absence validée'**
  String get teamAbsent;

  /// No description provided for @teamAbsentHalf.
  ///
  /// In fr, this message translates to:
  /// **'Absence validée (demi-journée)'**
  String get teamAbsentHalf;

  /// No description provided for @teamAlreadyLogged.
  ///
  /// In fr, this message translates to:
  /// **'Déjà saisi : {time}'**
  String teamAlreadyLogged(String time);

  /// No description provided for @leftAt.
  ///
  /// In fr, this message translates to:
  /// **'Départ à {time}'**
  String leftAt(String time);

  /// No description provided for @arrivedAt.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée à {time}'**
  String arrivedAt(String time);

  /// No description provided for @arrivedAtPick.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée à…'**
  String get arrivedAtPick;

  /// No description provided for @leftAtPick.
  ///
  /// In fr, this message translates to:
  /// **'Départ à…'**
  String get leftAtPick;

  /// No description provided for @otherHours.
  ///
  /// In fr, this message translates to:
  /// **'Autres horaires…'**
  String get otherHours;

  /// No description provided for @commonHours.
  ///
  /// In fr, this message translates to:
  /// **'Horaires communs'**
  String get commonHours;

  /// No description provided for @teamException.
  ///
  /// In fr, this message translates to:
  /// **'Exception'**
  String get teamException;

  /// No description provided for @lateTitle.
  ///
  /// In fr, this message translates to:
  /// **'Semaine dernière'**
  String get lateTitle;

  /// No description provided for @lateHelp.
  ///
  /// In fr, this message translates to:
  /// **'Qui n\'a pas encore soumis sa feuille de temps de la semaine du {date}.'**
  String lateHelp(String date);

  /// No description provided for @lateAllGood.
  ///
  /// In fr, this message translates to:
  /// **'Tout le monde a soumis sa semaine.'**
  String get lateAllGood;

  /// No description provided for @lateLine.
  ///
  /// In fr, this message translates to:
  /// **'{logged} saisies sur {planned} prévues'**
  String lateLine(String logged, String planned);

  /// No description provided for @lateLineNoPlan.
  ///
  /// In fr, this message translates to:
  /// **'{logged} saisies'**
  String lateLineNoPlan(String logged);

  /// No description provided for @lateNotSubmitted.
  ///
  /// In fr, this message translates to:
  /// **'Pas soumise'**
  String get lateNotSubmitted;

  /// No description provided for @remind.
  ///
  /// In fr, this message translates to:
  /// **'Relancer'**
  String get remind;

  /// No description provided for @reminded.
  ///
  /// In fr, this message translates to:
  /// **'Relancé'**
  String get reminded;

  /// No description provided for @remindedSnack.
  ///
  /// In fr, this message translates to:
  /// **'Relance envoyée à {name}'**
  String remindedSnack(String name);

  /// No description provided for @reminderTitle.
  ///
  /// In fr, this message translates to:
  /// **'Feuille de temps'**
  String get reminderTitle;

  /// No description provided for @reminderBanner.
  ///
  /// In fr, this message translates to:
  /// **'{who} vous rappelle de soumettre votre semaine du {date}'**
  String reminderBanner(String who, String date);

  /// No description provided for @reminderOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la feuille'**
  String get reminderOpen;

  /// No description provided for @reminderOk.
  ///
  /// In fr, this message translates to:
  /// **'OK'**
  String get reminderOk;

  /// No description provided for @plannedVsSubmitted.
  ///
  /// In fr, this message translates to:
  /// **'{planned} prévues · écart {delta}'**
  String plannedVsSubmitted(String planned, String delta);

  /// No description provided for @reportQuestions.
  ///
  /// In fr, this message translates to:
  /// **'Questions :'**
  String get reportQuestions;

  /// No description provided for @qMyWeek.
  ///
  /// In fr, this message translates to:
  /// **'Mon temps cette semaine'**
  String get qMyWeek;

  /// No description provided for @qTeamWeek.
  ///
  /// In fr, this message translates to:
  /// **'Le temps de l\'équipe cette semaine'**
  String get qTeamWeek;

  /// No description provided for @qClientsMonth.
  ///
  /// In fr, this message translates to:
  /// **'Par client, ce mois-ci'**
  String get qClientsMonth;

  /// No description provided for @qWhoWhat.
  ///
  /// In fr, this message translates to:
  /// **'Qui a fait quoi cette semaine'**
  String get qWhoWhat;

  /// No description provided for @qReadyToBill.
  ///
  /// In fr, this message translates to:
  /// **'Prêt à facturer'**
  String get qReadyToBill;

  /// No description provided for @qAiCost.
  ///
  /// In fr, this message translates to:
  /// **'Usage IA au coût'**
  String get qAiCost;

  /// No description provided for @qOvertime.
  ///
  /// In fr, this message translates to:
  /// **'Heures sup du mois'**
  String get qOvertime;

  /// No description provided for @qCompare.
  ///
  /// In fr, this message translates to:
  /// **'Comparer à la période précédente'**
  String get qCompare;

  /// No description provided for @qDelta.
  ///
  /// In fr, this message translates to:
  /// **'{delta} vs période précédente'**
  String qDelta(String delta);

  /// No description provided for @qBefore.
  ///
  /// In fr, this message translates to:
  /// **'avant : {duration}'**
  String qBefore(String duration);

  /// No description provided for @readyToBillTitle.
  ///
  /// In fr, this message translates to:
  /// **'À facturer'**
  String get readyToBillTitle;

  /// No description provided for @readyToBillHelp.
  ///
  /// In fr, this message translates to:
  /// **'Temps facturable pas encore facturé, par client, sur les douze derniers mois (arrondi du workspace appliqué).'**
  String get readyToBillHelp;

  /// No description provided for @readyToBillNone.
  ///
  /// In fr, this message translates to:
  /// **'Tout est facturé.'**
  String get readyToBillNone;

  /// No description provided for @readyToBillSince.
  ///
  /// In fr, this message translates to:
  /// **'depuis {day}'**
  String readyToBillSince(String day);

  /// No description provided for @invoiceNow.
  ///
  /// In fr, this message translates to:
  /// **'Facturer'**
  String get invoiceNow;

  /// No description provided for @assistantTitle.
  ///
  /// In fr, this message translates to:
  /// **'Demander à Clockifai'**
  String get assistantTitle;

  /// No description provided for @assistantTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Demander à Clockifai ({shortcut})'**
  String assistantTooltip(String shortcut);

  /// No description provided for @assistantIntro.
  ///
  /// In fr, this message translates to:
  /// **'Posez une question sur votre temps : totaux par projet, client, jour ou personne, comparaisons, entrées à corriger. Seuls des totaux et les noms des projets partent vers Claude, jamais vos descriptions.'**
  String get assistantIntro;

  /// No description provided for @assistantHint.
  ///
  /// In fr, this message translates to:
  /// **'Combien d\'heures sur la boulangerie ce mois-ci ?'**
  String get assistantHint;

  /// No description provided for @assistantExample1.
  ///
  /// In fr, this message translates to:
  /// **'Combien d\'heures cette semaine, par projet ?'**
  String get assistantExample1;

  /// No description provided for @assistantExample2.
  ///
  /// In fr, this message translates to:
  /// **'Qu\'est-ce qui reste facturable ce mois-ci, par client ?'**
  String get assistantExample2;

  /// No description provided for @assistantExample3.
  ///
  /// In fr, this message translates to:
  /// **'Mes entrées sans projet de la semaine dernière ?'**
  String get assistantExample3;

  /// No description provided for @assistantThinking.
  ///
  /// In fr, this message translates to:
  /// **'Clockifai cherche…'**
  String get assistantThinking;

  /// No description provided for @assistantRefused.
  ///
  /// In fr, this message translates to:
  /// **'Je ne peux pas répondre à cette question.'**
  String get assistantRefused;

  /// No description provided for @assistantTooLong.
  ///
  /// In fr, this message translates to:
  /// **'Cette question demande trop d\'étapes : précisez-la.'**
  String get assistantTooLong;

  /// No description provided for @assistantUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'L\'assistant est injoignable pour le moment.'**
  String get assistantUnavailable;

  /// No description provided for @assistantRateLimited.
  ///
  /// In fr, this message translates to:
  /// **'Trop de questions : réessayez dans un moment.'**
  String get assistantRateLimited;

  /// No description provided for @assistantOffline.
  ///
  /// In fr, this message translates to:
  /// **'L\'assistant demande une connexion.'**
  String get assistantOffline;

  /// No description provided for @assistantEntries.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucune entrée} =1{1 entrée} other{{count} entrées}}'**
  String assistantEntries(int count);

  /// No description provided for @assistantPreview.
  ///
  /// In fr, this message translates to:
  /// **'Voir l\'aperçu'**
  String get assistantPreview;

  /// No description provided for @assistantApply.
  ///
  /// In fr, this message translates to:
  /// **'Appliquer'**
  String get assistantApply;

  /// No description provided for @assistantApplied.
  ///
  /// In fr, this message translates to:
  /// **'Appliqué'**
  String get assistantApplied;

  /// No description provided for @kbAssistant.
  ///
  /// In fr, this message translates to:
  /// **'Demander à Clockifai'**
  String get kbAssistant;

  /// No description provided for @recapTitle.
  ///
  /// In fr, this message translates to:
  /// **'Fin de journée'**
  String get recapTitle;

  /// No description provided for @recapLine.
  ///
  /// In fr, this message translates to:
  /// **'{logged} saisies sur {target} · {count, plural, =1{1 proposition à confirmer} other{{count} propositions à confirmer}}'**
  String recapLine(String logged, String target, int count);

  /// No description provided for @recapLineDone.
  ///
  /// In fr, this message translates to:
  /// **'{logged} saisies sur {target}, rien à confirmer'**
  String recapLineDone(String logged, String target);

  /// No description provided for @recapNothing.
  ///
  /// In fr, this message translates to:
  /// **'Rien à confirmer : votre journée est complète.'**
  String get recapNothing;

  /// No description provided for @recapOpenDay.
  ///
  /// In fr, this message translates to:
  /// **'Voir la frise'**
  String get recapOpenDay;

  /// No description provided for @recapConfirm.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Confirmer 1 entrée} other{Confirmer {count} entrées}}'**
  String recapConfirm(int count);

  /// No description provided for @recapLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get recapLater;

  /// No description provided for @recapReview.
  ///
  /// In fr, this message translates to:
  /// **'Revoir'**
  String get recapReview;

  /// No description provided for @recapSetting.
  ///
  /// In fr, this message translates to:
  /// **'Récapitulatif de fin de journée'**
  String get recapSetting;

  /// No description provided for @recapSettingHelp.
  ///
  /// In fr, this message translates to:
  /// **'Chaque jour ouvré, à l\'heure choisie : le temps saisi et les propositions à confirmer d\'un geste. Réglé sur chaque appareil.'**
  String get recapSettingHelp;

  /// No description provided for @recapOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivé'**
  String get recapOff;

  /// No description provided for @recapAt.
  ///
  /// In fr, this message translates to:
  /// **'À {time}'**
  String recapAt(String time);

  /// No description provided for @recapNotificationBody.
  ///
  /// In fr, this message translates to:
  /// **'Votre journée vous attend : vérifiez-la et confirmez les propositions.'**
  String get recapNotificationBody;

  /// No description provided for @weekGrid.
  ///
  /// In fr, this message translates to:
  /// **'Grille'**
  String get weekGrid;

  /// No description provided for @weekList.
  ///
  /// In fr, this message translates to:
  /// **'Liste'**
  String get weekList;

  /// No description provided for @weekCopyPrevious.
  ///
  /// In fr, this message translates to:
  /// **'Copier la semaine précédente'**
  String get weekCopyPrevious;

  /// No description provided for @weekFillPlanning.
  ///
  /// In fr, this message translates to:
  /// **'Compléter d\'après le planning'**
  String get weekFillPlanning;

  /// No description provided for @weekNothingToCopy.
  ///
  /// In fr, this message translates to:
  /// **'Rien à copier de la semaine précédente.'**
  String get weekNothingToCopy;

  /// No description provided for @weekNothingToFill.
  ///
  /// In fr, this message translates to:
  /// **'Rien à compléter : le planning est déjà couvert.'**
  String get weekNothingToFill;

  /// No description provided for @weekFilled.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée ajoutée d\'après le planning} other{{count} entrées ajoutées d\'après le planning}}'**
  String weekFilled(int count);

  /// No description provided for @weekReviewTitle.
  ///
  /// In fr, this message translates to:
  /// **'Avant de soumettre'**
  String get weekReviewTitle;

  /// No description provided for @weekReviewAllGood.
  ///
  /// In fr, this message translates to:
  /// **'Tout est en ordre : chaque jour ouvré a son temps.'**
  String get weekReviewAllGood;

  /// No description provided for @weekReviewFix.
  ///
  /// In fr, this message translates to:
  /// **'Corriger'**
  String get weekReviewFix;

  /// No description provided for @weekReviewSubmit.
  ///
  /// In fr, this message translates to:
  /// **'Soumettre'**
  String get weekReviewSubmit;

  /// No description provided for @weekReviewSubmitAnyway.
  ///
  /// In fr, this message translates to:
  /// **'Soumettre quand même'**
  String get weekReviewSubmitAnyway;

  /// No description provided for @issueEmptyDay.
  ///
  /// In fr, this message translates to:
  /// **'{day} : aucun temps saisi'**
  String issueEmptyDay(String day);

  /// No description provided for @issueEmptyDayPlanned.
  ///
  /// In fr, this message translates to:
  /// **'{day} : aucun temps saisi ({planned} prévues)'**
  String issueEmptyDayPlanned(String day, String planned);

  /// No description provided for @issueBelowPlan.
  ///
  /// In fr, this message translates to:
  /// **'{day} : {logged} saisies sur {planned} prévues'**
  String issueBelowPlan(String day, String logged, String planned);

  /// No description provided for @issueNoProject.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée sans projet} other{{count} entrées sans projet}}'**
  String issueNoProject(int count);

  /// No description provided for @issueNoDescription.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée sans description} other{{count} entrées sans description}}'**
  String issueNoDescription(int count);

  /// No description provided for @issueRunning.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 chronomètre encore en cours} other{{count} chronomètres encore en cours}}'**
  String issueRunning(int count);

  /// No description provided for @issueOverlap.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 chevauchement entre deux entrées} other{{count} chevauchements entre entrées}}'**
  String issueOverlap(int count);

  /// No description provided for @journalSourceCalendar.
  ///
  /// In fr, this message translates to:
  /// **'Agenda'**
  String get journalSourceCalendar;

  /// No description provided for @journalSourceCommits.
  ///
  /// In fr, this message translates to:
  /// **'Commits'**
  String get journalSourceCommits;

  /// No description provided for @journalReasonCalendar.
  ///
  /// In fr, this message translates to:
  /// **'Dans votre agenda, de {start} à {end}'**
  String journalReasonCalendar(String start, String end);

  /// No description provided for @journalReasonCommits.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 commit} other{{count} commits}} dans {repository}, de {start} à {end}'**
  String journalReasonCommits(
    int count,
    String repository,
    String start,
    String end,
  );

  /// No description provided for @journalClaudeParallel.
  ///
  /// In fr, this message translates to:
  /// **'jusqu’à {count} projets en parallèle'**
  String journalClaudeParallel(int count);

  /// No description provided for @journalTraces.
  ///
  /// In fr, this message translates to:
  /// **'Traces'**
  String get journalTraces;

  /// No description provided for @calendarTitle.
  ///
  /// In fr, this message translates to:
  /// **'Agenda'**
  String get calendarTitle;

  /// No description provided for @calendarHelp.
  ///
  /// In fr, this message translates to:
  /// **'Collez l\'adresse iCal privée de votre agenda : Google Agenda, Paramètres de l\'agenda › « Adresse secrète au format iCal » ; Outlook, Paramètres › Calendrier › Calendriers partagés › Publier ; Apple, clic droit sur l\'agenda › Partager. Clockifai n\'en lit que l\'heure et le titre des événements, pour vous proposer vos réunions dans « Aujourd\'hui ».'**
  String get calendarHelp;

  /// No description provided for @calendarUrl.
  ///
  /// In fr, this message translates to:
  /// **'Adresse iCal privée'**
  String get calendarUrl;

  /// No description provided for @calendarNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun agenda relié'**
  String get calendarNone;

  /// No description provided for @calendarLinked.
  ///
  /// In fr, this message translates to:
  /// **'Relié : {host}'**
  String calendarLinked(String host);

  /// No description provided for @calendarRemove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer l\'agenda'**
  String get calendarRemove;

  /// No description provided for @calendarOffline.
  ///
  /// In fr, this message translates to:
  /// **'Réglable en ligne seulement.'**
  String get calendarOffline;

  /// No description provided for @calendarErrorHttps.
  ///
  /// In fr, this message translates to:
  /// **'L\'adresse doit commencer par https:// (ou webcal://).'**
  String get calendarErrorHttps;

  /// No description provided for @calendarErrorHost.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse n\'est pas accessible depuis Internet.'**
  String get calendarErrorHost;

  /// No description provided for @calendarErrorUnreachable.
  ///
  /// In fr, this message translates to:
  /// **'Agenda injoignable : vérifiez l\'adresse.'**
  String get calendarErrorUnreachable;

  /// No description provided for @calendarErrorFormat.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse ne donne pas un agenda iCal.'**
  String get calendarErrorFormat;

  /// No description provided for @calendarErrorTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Agenda trop volumineux.'**
  String get calendarErrorTooLarge;

  /// No description provided for @journalTypicalProfile.
  ///
  /// In fr, this message translates to:
  /// **'Journée type : {start} – {end}, réglée dans vos paramètres'**
  String journalTypicalProfile(String start, String end);

  /// No description provided for @myDay.
  ///
  /// In fr, this message translates to:
  /// **'Ma journée type'**
  String get myDay;

  /// No description provided for @myDayHelp.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée, pause et départ habituels : la page « Aujourd\'hui » s\'en sert pour les créneaux vides. Sans réglage, Clockifai les déduit de vos semaines passées.'**
  String get myDayHelp;

  /// No description provided for @myDayAuto.
  ///
  /// In fr, this message translates to:
  /// **'Automatique, d\'après vos semaines passées'**
  String get myDayAuto;

  /// No description provided for @myDayReset.
  ///
  /// In fr, this message translates to:
  /// **'Revenir à l\'automatique'**
  String get myDayReset;

  /// No description provided for @myDayInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Les heures doivent se suivre : arrivée, pause, départ.'**
  String get myDayInvalid;

  /// No description provided for @dayStart.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée'**
  String get dayStart;

  /// No description provided for @lunchStart.
  ///
  /// In fr, this message translates to:
  /// **'Début de pause'**
  String get lunchStart;

  /// No description provided for @lunchEnd.
  ///
  /// In fr, this message translates to:
  /// **'Fin de pause'**
  String get lunchEnd;

  /// No description provided for @dayEnd.
  ///
  /// In fr, this message translates to:
  /// **'Départ'**
  String get dayEnd;

  /// No description provided for @openDay.
  ///
  /// In fr, this message translates to:
  /// **'Voir la journée'**
  String get openDay;

  /// No description provided for @commandPalette.
  ///
  /// In fr, this message translates to:
  /// **'Commandes'**
  String get commandPalette;

  /// No description provided for @commandPaletteTooltip.
  ///
  /// In fr, this message translates to:
  /// **'Commandes ({shortcut})'**
  String commandPaletteTooltip(String shortcut);

  /// No description provided for @keyEscape.
  ///
  /// In fr, this message translates to:
  /// **'Échap'**
  String get keyEscape;

  /// No description provided for @commandPaletteHint.
  ///
  /// In fr, this message translates to:
  /// **'Une action, une page, un projet…'**
  String get commandPaletteHint;

  /// No description provided for @commandNoResult.
  ///
  /// In fr, this message translates to:
  /// **'Aucune commande'**
  String get commandNoResult;

  /// No description provided for @cmdGoTo.
  ///
  /// In fr, this message translates to:
  /// **'Aller à'**
  String get cmdGoTo;

  /// No description provided for @cmdStartTimer.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer le chronomètre'**
  String get cmdStartTimer;

  /// No description provided for @cmdStopTimer.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter le chronomètre'**
  String get cmdStopTimer;

  /// No description provided for @cmdStartOnProject.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer le chronomètre sur ce projet'**
  String get cmdStartOnProject;

  /// No description provided for @cmdResume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get cmdResume;

  /// No description provided for @cmdThemeDark.
  ///
  /// In fr, this message translates to:
  /// **'Apparence : sombre'**
  String get cmdThemeDark;

  /// No description provided for @cmdThemeLight.
  ///
  /// In fr, this message translates to:
  /// **'Apparence : claire'**
  String get cmdThemeLight;

  /// No description provided for @cmdThemeSystem.
  ///
  /// In fr, this message translates to:
  /// **'Apparence : comme le système'**
  String get cmdThemeSystem;

  /// No description provided for @shortcutsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Raccourcis clavier'**
  String get shortcutsTitle;

  /// No description provided for @shortcutsEverywhere.
  ///
  /// In fr, this message translates to:
  /// **'Partout'**
  String get shortcutsEverywhere;

  /// No description provided for @shortcutsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Une touche seule agit quand vous n\'écrivez pas dans un champ.'**
  String get shortcutsHelp;

  /// No description provided for @kbPalette.
  ///
  /// In fr, this message translates to:
  /// **'Commandes : pages, chronomètre, projets'**
  String get kbPalette;

  /// No description provided for @kbNewEntry.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle entrée'**
  String get kbNewEntry;

  /// No description provided for @kbTimer.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer ou arrêter le chronomètre'**
  String get kbTimer;

  /// No description provided for @kbUndo.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la dernière action'**
  String get kbUndo;

  /// No description provided for @kbHelp.
  ///
  /// In fr, this message translates to:
  /// **'Cette aide'**
  String get kbHelp;

  /// No description provided for @kbMove.
  ///
  /// In fr, this message translates to:
  /// **'Entrée suivante, précédente'**
  String get kbMove;

  /// No description provided for @kbSelect.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionner'**
  String get kbSelect;

  /// No description provided for @kbEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get kbEdit;

  /// No description provided for @kbDuplicate.
  ///
  /// In fr, this message translates to:
  /// **'Dupliquer'**
  String get kbDuplicate;

  /// No description provided for @kbDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer (la sélection, sinon l\'entrée)'**
  String get kbDelete;

  /// No description provided for @kbClear.
  ///
  /// In fr, this message translates to:
  /// **'Tout désélectionner'**
  String get kbClear;

  /// No description provided for @kbTodayConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le bloc choisi'**
  String get kbTodayConfirm;

  /// No description provided for @kbTodayIgnore.
  ///
  /// In fr, this message translates to:
  /// **'Ignorer la proposition'**
  String get kbTodayIgnore;

  /// No description provided for @kbTodayShift.
  ///
  /// In fr, this message translates to:
  /// **'Décaler de 5 minutes (Maj : allonger ou raccourcir)'**
  String get kbTodayShift;

  /// No description provided for @selectedCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 sélectionnée} other{{count} sélectionnées}}'**
  String selectedCount(int count);

  /// No description provided for @selectEntry.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionner'**
  String get selectEntry;

  /// No description provided for @duplicateTo.
  ///
  /// In fr, this message translates to:
  /// **'Dupliquer vers…'**
  String get duplicateTo;

  /// No description provided for @entriesUpdated.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée modifiée} other{{count} entrées modifiées}}'**
  String entriesUpdated(int count);

  /// No description provided for @entriesDuplicated.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée dupliquée} other{{count} entrées dupliquées}}'**
  String entriesDuplicated(int count);

  /// No description provided for @entryDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Entrée supprimée'**
  String get entryDeleted;

  /// No description provided for @entriesDeleted.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée supprimée} other{{count} entrées supprimées}}'**
  String entriesDeleted(int count);

  /// No description provided for @entryUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Entrée modifiée'**
  String get entryUpdated;

  /// No description provided for @timerDiscarded.
  ///
  /// In fr, this message translates to:
  /// **'Chronomètre abandonné : le temps en cours n\'est pas enregistré'**
  String get timerDiscarded;

  /// No description provided for @clientDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Client « {name} » supprimé ; ses projets restent, sans client'**
  String clientDeleted(String name);

  /// No description provided for @projectDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Projet « {name} » supprimé ; ses entrées restent'**
  String projectDeleted(String name);

  /// No description provided for @tagDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Tag « {name} » supprimé'**
  String tagDeleted(String name);

  /// No description provided for @description.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @descriptionRequired.
  ///
  /// In fr, this message translates to:
  /// **'Une description est obligatoire dans ce workspace.'**
  String get descriptionRequired;

  /// No description provided for @detailed.
  ///
  /// In fr, this message translates to:
  /// **'Détaillé'**
  String get detailed;

  /// No description provided for @discardTimer.
  ///
  /// In fr, this message translates to:
  /// **'Abandonner le chronomètre'**
  String get discardTimer;

  /// No description provided for @discount.
  ///
  /// In fr, this message translates to:
  /// **'Remise'**
  String get discount;

  /// No description provided for @discountPercent.
  ///
  /// In fr, this message translates to:
  /// **'Remise'**
  String get discountPercent;

  /// No description provided for @draftNumberPending.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon'**
  String get draftNumberPending;

  /// No description provided for @due.
  ///
  /// In fr, this message translates to:
  /// **'échéance'**
  String get due;

  /// No description provided for @duplicate.
  ///
  /// In fr, this message translates to:
  /// **'Dupliquer'**
  String get duplicate;

  /// No description provided for @duration.
  ///
  /// In fr, this message translates to:
  /// **'Durée'**
  String get duration;

  /// No description provided for @edit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get edit;

  /// No description provided for @editAssignment.
  ///
  /// In fr, this message translates to:
  /// **'Modifier l\'affectation'**
  String get editAssignment;

  /// No description provided for @editClient.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le client'**
  String get editClient;

  /// No description provided for @editEntry.
  ///
  /// In fr, this message translates to:
  /// **'Modifier l\'entrée'**
  String get editEntry;

  /// No description provided for @editPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la politique'**
  String get editPolicy;

  /// No description provided for @editProject.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le projet'**
  String get editProject;

  /// No description provided for @editRates.
  ///
  /// In fr, this message translates to:
  /// **'Modifier les taux'**
  String get editRates;

  /// No description provided for @editRatesAndCapacity.
  ///
  /// In fr, this message translates to:
  /// **'Taux et capacité'**
  String get editRatesAndCapacity;

  /// No description provided for @capacityPerDay.
  ///
  /// In fr, this message translates to:
  /// **'Capacité par jour ouvré'**
  String get capacityPerDay;

  /// No description provided for @capacityPerDayHelp.
  ///
  /// In fr, this message translates to:
  /// **'Heures prévues du lundi au vendredi : Présence (heures sup) et Planning.'**
  String get capacityPerDayHelp;

  /// No description provided for @editSimilarEntries.
  ///
  /// In fr, this message translates to:
  /// **'Modifier les {count} entrées'**
  String editSimilarEntries(int count);

  /// No description provided for @editTag.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le tag'**
  String get editTag;

  /// No description provided for @editTimer.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le chronomètre'**
  String get editTimer;

  /// No description provided for @email.
  ///
  /// In fr, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @emailRequired.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre adresse email.'**
  String get emailRequired;

  /// No description provided for @emptyIsUnlimited.
  ///
  /// In fr, this message translates to:
  /// **'Vide = illimité'**
  String get emptyIsUnlimited;

  /// No description provided for @endTime.
  ///
  /// In fr, this message translates to:
  /// **'Fin'**
  String get endTime;

  /// No description provided for @endTimeRequired.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez une heure de fin.'**
  String get endTimeRequired;

  /// No description provided for @endsNextDay.
  ///
  /// In fr, this message translates to:
  /// **'Se termine le lendemain.'**
  String get endsNextDay;

  /// No description provided for @enteredBy.
  ///
  /// In fr, this message translates to:
  /// **'saisi par {name}'**
  String enteredBy(String name);

  /// No description provided for @enteringFor.
  ///
  /// In fr, this message translates to:
  /// **'Vous saisissez le temps de {name}.'**
  String enteringFor(String name);

  /// No description provided for @entriesCreated.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 entrée créée} other{{count} entrées créées}}'**
  String entriesCreated(int count);

  /// No description provided for @entryLocked.
  ///
  /// In fr, this message translates to:
  /// **'Entrée verrouillée : seule une personne administratrice peut la modifier.'**
  String get entryLocked;

  /// No description provided for @environmentLocal.
  ///
  /// In fr, this message translates to:
  /// **'Version locale'**
  String get environmentLocal;

  /// No description provided for @environmentProduction.
  ///
  /// In fr, this message translates to:
  /// **'Production'**
  String get environmentProduction;

  /// No description provided for @export.
  ///
  /// In fr, this message translates to:
  /// **'Exporter'**
  String get export;

  /// No description provided for @exportCsvOffline.
  ///
  /// In fr, this message translates to:
  /// **'CSV (hors ligne)'**
  String get exportCsvOffline;

  /// No description provided for @exportDone.
  ///
  /// In fr, this message translates to:
  /// **'Export téléchargé.'**
  String get exportDone;

  /// No description provided for @exportFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échec de l\'export : {error}'**
  String exportFailed(String error);

  /// No description provided for @firstSync.
  ///
  /// In fr, this message translates to:
  /// **'Première synchronisation en cours…'**
  String get firstSync;

  /// No description provided for @forgotPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié'**
  String get forgotPassword;

  /// No description provided for @generate.
  ///
  /// In fr, this message translates to:
  /// **'Générer'**
  String get generate;

  /// No description provided for @groupBy.
  ///
  /// In fr, this message translates to:
  /// **'Grouper par'**
  String get groupBy;

  /// No description provided for @groupMembers.
  ///
  /// In fr, this message translates to:
  /// **'Membres du groupe'**
  String get groupMembers;

  /// No description provided for @groupName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du groupe'**
  String get groupName;

  /// No description provided for @groupSimilarEntries.
  ///
  /// In fr, this message translates to:
  /// **'Regrouper les entrées similaires'**
  String get groupSimilarEntries;

  /// No description provided for @groupSimilarEntriesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Suivi du temps : les entrées d\'une même journée avec la même description, le même projet, la même tâche, les mêmes tags et la même facturation sont réunies sur une ligne dépliable'**
  String get groupSimilarEntriesHelp;

  /// No description provided for @groups.
  ///
  /// In fr, this message translates to:
  /// **'Groupes'**
  String get groups;

  /// No description provided for @halfDay.
  ///
  /// In fr, this message translates to:
  /// **'Demi-journée'**
  String get halfDay;

  /// No description provided for @help.
  ///
  /// In fr, this message translates to:
  /// **'Aide'**
  String get help;

  /// No description provided for @hideSimilarEntries.
  ///
  /// In fr, this message translates to:
  /// **'Masquer le détail'**
  String get hideSimilarEntries;

  /// No description provided for @history.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get history;

  /// No description provided for @holidays.
  ///
  /// In fr, this message translates to:
  /// **'Jours fériés'**
  String get holidays;

  /// No description provided for @hourlyRate.
  ///
  /// In fr, this message translates to:
  /// **'Taux horaire'**
  String get hourlyRate;

  /// No description provided for @hours.
  ///
  /// In fr, this message translates to:
  /// **'Heures'**
  String get hours;

  /// No description provided for @hoursPerDay.
  ///
  /// In fr, this message translates to:
  /// **'Heures par jour'**
  String get hoursPerDay;

  /// No description provided for @hoursRequested.
  ///
  /// In fr, this message translates to:
  /// **'Nombre d\'heures'**
  String get hoursRequested;

  /// No description provided for @humans.
  ///
  /// In fr, this message translates to:
  /// **'Humains'**
  String get humans;

  /// No description provided for @humansAndAgents.
  ///
  /// In fr, this message translates to:
  /// **'Humains et agents'**
  String get humansAndAgents;

  /// No description provided for @integrations.
  ///
  /// In fr, this message translates to:
  /// **'Intégrations'**
  String get integrations;

  /// No description provided for @invalidDuration.
  ///
  /// In fr, this message translates to:
  /// **'Durée invalide (exemples : 1:30, 1,5, 90m).'**
  String get invalidDuration;

  /// No description provided for @invalidHours.
  ///
  /// In fr, this message translates to:
  /// **'Nombre d\'heures invalide (entre 0 et 24).'**
  String get invalidHours;

  /// No description provided for @invitationFailed.
  ///
  /// In fr, this message translates to:
  /// **'Invitation impossible : {error}'**
  String invitationFailed(String error);

  /// No description provided for @invitationSent.
  ///
  /// In fr, this message translates to:
  /// **'Invitation envoyée.'**
  String get invitationSent;

  /// No description provided for @invite.
  ///
  /// In fr, this message translates to:
  /// **'Inviter'**
  String get invite;

  /// No description provided for @inviteHelp.
  ///
  /// In fr, this message translates to:
  /// **'Si la personne a déjà un compte, elle est ajoutée immédiatement. Sinon, un lien d\'invitation est créé.'**
  String get inviteHelp;

  /// No description provided for @inviteMember.
  ///
  /// In fr, this message translates to:
  /// **'Inviter un membre'**
  String get inviteMember;

  /// No description provided for @invoice.
  ///
  /// In fr, this message translates to:
  /// **'Facture'**
  String get invoice;

  /// No description provided for @invoiceByTask.
  ///
  /// In fr, this message translates to:
  /// **'Détailler par tâche'**
  String get invoiceByTask;

  /// No description provided for @invoiceDraft.
  ///
  /// In fr, this message translates to:
  /// **'Brouillon'**
  String get invoiceDraft;

  /// No description provided for @invoiceNote.
  ///
  /// In fr, this message translates to:
  /// **'Mentions / conditions'**
  String get invoiceNote;

  /// No description provided for @invoiceNoteHint.
  ///
  /// In fr, this message translates to:
  /// **'Conditions de paiement, IBAN… (Entrée pour enregistrer)'**
  String get invoiceNoteHint;

  /// No description provided for @invoicePaid.
  ///
  /// In fr, this message translates to:
  /// **'Payée'**
  String get invoicePaid;

  /// No description provided for @invoicePrefix.
  ///
  /// In fr, this message translates to:
  /// **'Préfixe des numéros'**
  String get invoicePrefix;

  /// No description provided for @invoiceSent.
  ///
  /// In fr, this message translates to:
  /// **'Envoyée'**
  String get invoiceSent;

  /// No description provided for @invoiceVoid.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get invoiceVoid;

  /// No description provided for @invoices.
  ///
  /// In fr, this message translates to:
  /// **'Factures'**
  String get invoices;

  /// No description provided for @kiosk.
  ///
  /// In fr, this message translates to:
  /// **'Kiosque'**
  String get kiosk;

  /// No description provided for @kioskClockInAs.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée de {name}'**
  String kioskClockInAs(String name);

  /// No description provided for @kioskClockOutAs.
  ///
  /// In fr, this message translates to:
  /// **'Départ de {name}'**
  String kioskClockOutAs(String name);

  /// No description provided for @kioskClockedIn.
  ///
  /// In fr, this message translates to:
  /// **'Pointage d\'arrivée enregistré.'**
  String get kioskClockedIn;

  /// No description provided for @kioskClockedOut.
  ///
  /// In fr, this message translates to:
  /// **'Pointage de départ enregistré.'**
  String get kioskClockedOut;

  /// No description provided for @kioskDevices.
  ///
  /// In fr, this message translates to:
  /// **'Appareils kiosque'**
  String get kioskDevices;

  /// No description provided for @kioskDevicesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Tablettes partagées où l\'équipe pointe avec un code PIN'**
  String get kioskDevicesHelp;

  /// No description provided for @kioskExit.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le mode kiosque'**
  String get kioskExit;

  /// No description provided for @kioskGoodbye.
  ///
  /// In fr, this message translates to:
  /// **'Au revoir {name} !'**
  String kioskGoodbye(String name);

  /// No description provided for @kioskHello.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour {name} !'**
  String kioskHello(String name);

  /// No description provided for @kioskMode.
  ///
  /// In fr, this message translates to:
  /// **'Mode kiosque (tablette partagée)'**
  String get kioskMode;

  /// No description provided for @kioskNoPin.
  ///
  /// In fr, this message translates to:
  /// **'Cette personne n\'a pas encore défini son code PIN (Paramètres > Code PIN kiosque).'**
  String get kioskNoPin;

  /// No description provided for @kioskPin.
  ///
  /// In fr, this message translates to:
  /// **'Code PIN kiosque'**
  String get kioskPin;

  /// No description provided for @kioskPinHelp.
  ///
  /// In fr, this message translates to:
  /// **'Pour pointer sur une tablette partagée'**
  String get kioskPinHelp;

  /// No description provided for @kioskPinInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Le PIN doit contenir 4 à 8 chiffres.'**
  String get kioskPinInvalid;

  /// No description provided for @kioskPinLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau PIN (4 à 8 chiffres)'**
  String get kioskPinLabel;

  /// No description provided for @kioskPinSaved.
  ///
  /// In fr, this message translates to:
  /// **'Code PIN enregistré.'**
  String get kioskPinSaved;

  /// No description provided for @kioskReset.
  ///
  /// In fr, this message translates to:
  /// **'Désassocier cet appareil'**
  String get kioskReset;

  /// No description provided for @kioskResetMessage.
  ///
  /// In fr, this message translates to:
  /// **'Le jeton sera oublié sur cet appareil.'**
  String get kioskResetMessage;

  /// No description provided for @kioskSetupHelp.
  ///
  /// In fr, this message translates to:
  /// **'Collez le jeton d\'appareil créé par un administrateur dans Paramètres > Appareils kiosque.'**
  String get kioskSetupHelp;

  /// No description provided for @kioskTapYourName.
  ///
  /// In fr, this message translates to:
  /// **'Touchez votre nom pour pointer'**
  String get kioskTapYourName;

  /// No description provided for @kioskToken.
  ///
  /// In fr, this message translates to:
  /// **'Jeton d\'appareil'**
  String get kioskToken;

  /// No description provided for @kioskTokenInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Jeton invalide ou révoqué.'**
  String get kioskTokenInvalid;

  /// No description provided for @kioskTokenOnce.
  ///
  /// In fr, this message translates to:
  /// **'Copiez ce jeton maintenant : il ne sera plus affiché. Saisissez-le sur la tablette en mode kiosque.'**
  String get kioskTokenOnce;

  /// No description provided for @kioskTooManyAttempts.
  ///
  /// In fr, this message translates to:
  /// **'Trop d\'essais. Réessayez dans quelques minutes.'**
  String get kioskTooManyAttempts;

  /// No description provided for @kioskWrongPin.
  ///
  /// In fr, this message translates to:
  /// **'Code PIN incorrect.'**
  String get kioskWrongPin;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @lastEventHoursAgo.
  ///
  /// In fr, this message translates to:
  /// **'Dernier événement il y a {hours} h'**
  String lastEventHoursAgo(int hours);

  /// No description provided for @lastEventJustNow.
  ///
  /// In fr, this message translates to:
  /// **'Dernier événement à l\'instant'**
  String get lastEventJustNow;

  /// No description provided for @lastEventMinutesAgo.
  ///
  /// In fr, this message translates to:
  /// **'Dernier événement il y a {minutes} min'**
  String lastEventMinutesAgo(int minutes);

  /// No description provided for @lastEventNever.
  ///
  /// In fr, this message translates to:
  /// **'Aucun événement reçu'**
  String get lastEventNever;

  /// No description provided for @lastEventOn.
  ///
  /// In fr, this message translates to:
  /// **'Dernier événement le {date}'**
  String lastEventOn(String date);

  /// No description provided for @lastMonth.
  ///
  /// In fr, this message translates to:
  /// **'Mois dernier'**
  String get lastMonth;

  /// No description provided for @lastSeen.
  ///
  /// In fr, this message translates to:
  /// **'Dernière activité'**
  String get lastSeen;

  /// No description provided for @lastSync.
  ///
  /// In fr, this message translates to:
  /// **'Dernière synchronisation'**
  String get lastSync;

  /// No description provided for @lastSyncHoursAgo.
  ///
  /// In fr, this message translates to:
  /// **'Dernière synchro il y a {hours} h'**
  String lastSyncHoursAgo(int hours);

  /// No description provided for @lastSyncMinutesAgo.
  ///
  /// In fr, this message translates to:
  /// **'Dernière synchro il y a {minutes} min'**
  String lastSyncMinutesAgo(int minutes);

  /// No description provided for @lastSyncOn.
  ///
  /// In fr, this message translates to:
  /// **'Dernière synchro le {date}'**
  String lastSyncOn(String date);

  /// No description provided for @lastWeek.
  ///
  /// In fr, this message translates to:
  /// **'Semaine dernière'**
  String get lastWeek;

  /// No description provided for @launchAtLogin.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer à l\'ouverture de session'**
  String get launchAtLogin;

  /// No description provided for @launchAtLoginApproval.
  ///
  /// In fr, this message translates to:
  /// **'À autoriser dans Réglages Système > Général > Ouverture.'**
  String get launchAtLoginApproval;

  /// No description provided for @launchAtLoginHelp.
  ///
  /// In fr, this message translates to:
  /// **'Clockifai s\'ouvre dans la barre de menus, sans fenêtre.'**
  String get launchAtLoginHelp;

  /// No description provided for @loadMore.
  ///
  /// In fr, this message translates to:
  /// **'Afficher plus'**
  String get loadMore;

  /// No description provided for @lockEntriesBefore.
  ///
  /// In fr, this message translates to:
  /// **'Verrouiller les entrées antérieures au'**
  String get lockEntriesBefore;

  /// No description provided for @lockEntriesNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun verrouillage'**
  String get lockEntriesNone;

  /// No description provided for @magicLinkSent.
  ///
  /// In fr, this message translates to:
  /// **'Lien de connexion envoyé par email.'**
  String get magicLinkSent;

  /// No description provided for @managedByLabel.
  ///
  /// In fr, this message translates to:
  /// **'Chef d\'équipe : {names}'**
  String managedByLabel(String names);

  /// No description provided for @managersOnly.
  ///
  /// In fr, this message translates to:
  /// **'Réservé aux managers'**
  String get managersOnly;

  /// No description provided for @managesLabel.
  ///
  /// In fr, this message translates to:
  /// **'Encadre : {names}'**
  String managesLabel(String names);

  /// No description provided for @markDone.
  ///
  /// In fr, this message translates to:
  /// **'Marquer terminée'**
  String get markDone;

  /// No description provided for @member.
  ///
  /// In fr, this message translates to:
  /// **'Membre'**
  String get member;

  /// No description provided for @memberAllowances.
  ///
  /// In fr, this message translates to:
  /// **'Droits par membre'**
  String get memberAllowances;

  /// No description provided for @memberCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun membre} =1{1 membre} other{{count} membres}}'**
  String memberCount(int count);

  /// No description provided for @members.
  ///
  /// In fr, this message translates to:
  /// **'Membres'**
  String get members;

  /// No description provided for @menuBarOpenApp.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir Clockifai'**
  String get menuBarOpenApp;

  /// No description provided for @menuBarQuit.
  ///
  /// In fr, this message translates to:
  /// **'Quitter Clockifai'**
  String get menuBarQuit;

  /// No description provided for @menuBarRecent.
  ///
  /// In fr, this message translates to:
  /// **'Récemment'**
  String get menuBarRecent;

  /// No description provided for @menuBarSignIn.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous dans la fenêtre Clockifai pour suivre votre temps.'**
  String get menuBarSignIn;

  /// No description provided for @more.
  ///
  /// In fr, this message translates to:
  /// **'Plus'**
  String get more;

  /// No description provided for @myRequests.
  ///
  /// In fr, this message translates to:
  /// **'Mes demandes'**
  String get myRequests;

  /// No description provided for @name.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get name;

  /// No description provided for @never.
  ///
  /// In fr, this message translates to:
  /// **'Jamais'**
  String get never;

  /// No description provided for @neverSeen.
  ///
  /// In fr, this message translates to:
  /// **'Jamais connecté'**
  String get neverSeen;

  /// No description provided for @newAssignment.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle affectation'**
  String get newAssignment;

  /// No description provided for @newClient.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau client'**
  String get newClient;

  /// No description provided for @newGroup.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau groupe'**
  String get newGroup;

  /// No description provided for @newInvoice.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle facture'**
  String get newInvoice;

  /// No description provided for @newInvoiceHelp.
  ///
  /// In fr, this message translates to:
  /// **'Une ligne par projet, ou par tâche si vous détaillez, est créée à partir du temps facturable non encore facturé du client sur la période. Une entrée saisie avant que son projet ait un taux prend le taux actuel. Chaque durée suit l\'arrondi du workspace.'**
  String get newInvoiceHelp;

  /// No description provided for @newKioskDevice.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel appareil'**
  String get newKioskDevice;

  /// No description provided for @newPassword.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau mot de passe (8 caractères min.)'**
  String get newPassword;

  /// No description provided for @newPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle politique'**
  String get newPolicy;

  /// No description provided for @newProject.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau projet'**
  String get newProject;

  /// No description provided for @newTag.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau tag'**
  String get newTag;

  /// No description provided for @newTask.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle tâche'**
  String get newTask;

  /// No description provided for @newTaskIn.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle tâche dans {project}'**
  String newTaskIn(String project);

  /// No description provided for @nextWeek.
  ///
  /// In fr, this message translates to:
  /// **'Semaine suivante'**
  String get nextWeek;

  /// No description provided for @noApproval.
  ///
  /// In fr, this message translates to:
  /// **'Sans validation'**
  String get noApproval;

  /// No description provided for @noClient.
  ///
  /// In fr, this message translates to:
  /// **'Sans client'**
  String get noClient;

  /// No description provided for @noClients.
  ///
  /// In fr, this message translates to:
  /// **'Aucun client'**
  String get noClients;

  /// No description provided for @noConnectedComputers.
  ///
  /// In fr, this message translates to:
  /// **'Aucun poste connecté.'**
  String get noConnectedComputers;

  /// No description provided for @noDataForPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Aucune donnée sur cette période'**
  String get noDataForPeriod;

  /// No description provided for @noDescription.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de description : le besoin, les critères d\'acceptation, des liens.'**
  String get noDescription;

  /// No description provided for @noEntriesInPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Aucune entrée sur la période'**
  String get noEntriesInPeriod;

  /// No description provided for @noEntriesYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune entrée pour l\'instant'**
  String get noEntriesYet;

  /// No description provided for @noEntriesYetMessage.
  ///
  /// In fr, this message translates to:
  /// **'Démarrez le chronomètre ci-dessus ou ajoutez du temps manuellement.'**
  String get noEntriesYetMessage;

  /// No description provided for @noGroups.
  ///
  /// In fr, this message translates to:
  /// **'Aucun groupe'**
  String get noGroups;

  /// No description provided for @noGroupsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Regroupez les membres (équipe, chantier, entreprise) pour les confier à un chef d\'équipe.'**
  String get noGroupsMessage;

  /// No description provided for @noHistory.
  ///
  /// In fr, this message translates to:
  /// **'Aucun historique'**
  String get noHistory;

  /// No description provided for @noHolidays.
  ///
  /// In fr, this message translates to:
  /// **'Aucun jour férié'**
  String get noHolidays;

  /// No description provided for @noInvoices.
  ///
  /// In fr, this message translates to:
  /// **'Aucune facture'**
  String get noInvoices;

  /// No description provided for @noInvoicesMessage.
  ///
  /// In fr, this message translates to:
  /// **'Générez une facture à partir du temps facturable d\'un client.'**
  String get noInvoicesMessage;

  /// No description provided for @noMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun résultat'**
  String get noMatch;

  /// No description provided for @noMembers.
  ///
  /// In fr, this message translates to:
  /// **'Aucun membre'**
  String get noMembers;

  /// No description provided for @noPoliciesYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun type d\'absence n\'est encore défini.'**
  String get noPoliciesYet;

  /// No description provided for @noProject.
  ///
  /// In fr, this message translates to:
  /// **'Sans projet'**
  String get noProject;

  /// No description provided for @noProjects.
  ///
  /// In fr, this message translates to:
  /// **'Aucun projet'**
  String get noProjects;

  /// No description provided for @noProjectsMessage.
  ///
  /// In fr, this message translates to:
  /// **'Créez un projet pour classer votre temps.'**
  String get noProjectsMessage;

  /// No description provided for @noRequests.
  ///
  /// In fr, this message translates to:
  /// **'Aucune demande'**
  String get noRequests;

  /// No description provided for @noTag.
  ///
  /// In fr, this message translates to:
  /// **'Sans tag'**
  String get noTag;

  /// No description provided for @noTags.
  ///
  /// In fr, this message translates to:
  /// **'Aucun tag'**
  String get noTags;

  /// No description provided for @noTasks.
  ///
  /// In fr, this message translates to:
  /// **'Aucune tâche'**
  String get noTasks;

  /// No description provided for @doneTasks.
  ///
  /// In fr, this message translates to:
  /// **'Terminées ({count})'**
  String doneTasks(int count);

  /// No description provided for @noTeammateSelected.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez au moins une personne.'**
  String get noTeammateSelected;

  /// No description provided for @noWorkspace.
  ///
  /// In fr, this message translates to:
  /// **'Aucun workspace'**
  String get noWorkspace;

  /// No description provided for @noWorkspaceMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte n\'appartient à aucun workspace actif. Demandez une invitation à un administrateur.'**
  String get noWorkspaceMessage;

  /// No description provided for @nonBillable.
  ///
  /// In fr, this message translates to:
  /// **'Non facturable'**
  String get nonBillable;

  /// No description provided for @none.
  ///
  /// In fr, this message translates to:
  /// **'Aucun'**
  String get none;

  /// No description provided for @notConfigured.
  ///
  /// In fr, this message translates to:
  /// **'Application non configurée : lancez `make app-config` puis relancez avec --dart-define-from-file.'**
  String get notConfigured;

  /// No description provided for @note.
  ///
  /// In fr, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @noteOptional.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire (facultatif)'**
  String get noteOptional;

  /// No description provided for @nothingToApprove.
  ///
  /// In fr, this message translates to:
  /// **'Rien à valider'**
  String get nothingToApprove;

  /// No description provided for @nothingToInvoice.
  ///
  /// In fr, this message translates to:
  /// **'Aucun temps facturable non facturé pour ce client sur la période.'**
  String get nothingToInvoice;

  /// No description provided for @offline.
  ///
  /// In fr, this message translates to:
  /// **'Hors ligne'**
  String get offline;

  /// No description provided for @offlineExplanation.
  ///
  /// In fr, this message translates to:
  /// **'Vos saisies sont enregistrées sur l\'appareil et envoyées automatiquement dès que la connexion revient.'**
  String get offlineExplanation;

  /// No description provided for @oldestTimerStopped.
  ///
  /// In fr, this message translates to:
  /// **'Limite atteinte : le chronomètre le plus ancien a été arrêté'**
  String get oldestTimerStopped;

  /// No description provided for @online.
  ///
  /// In fr, this message translates to:
  /// **'En ligne'**
  String get online;

  /// No description provided for @onlineOnly.
  ///
  /// In fr, this message translates to:
  /// **'Action impossible hors ligne.'**
  String get onlineOnly;

  /// No description provided for @openSystemSettings.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir les Réglages'**
  String get openSystemSettings;

  /// No description provided for @otherRunningTimers.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{+ 1 autre} other{+ {count} autres}}'**
  String otherRunningTimers(int count);

  /// No description provided for @paid.
  ///
  /// In fr, this message translates to:
  /// **'Rémunérée'**
  String get paid;

  /// No description provided for @parallelTimers.
  ///
  /// In fr, this message translates to:
  /// **'Chronomètres simultanés'**
  String get parallelTimers;

  /// No description provided for @parallelTimersHelp.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de chronomètres qu\'un membre peut faire tourner en même temps ; au-delà, le plus ancien s\'arrête'**
  String get parallelTimersHelp;

  /// No description provided for @password.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get password;

  /// No description provided for @passwordTooShort.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe doit faire au moins 8 caractères.'**
  String get passwordTooShort;

  /// No description provided for @passwordUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe mis à jour.'**
  String get passwordUpdated;

  /// No description provided for @paymentTermDays.
  ///
  /// In fr, this message translates to:
  /// **'Délai de paiement (jours)'**
  String get paymentTermDays;

  /// No description provided for @pending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get pending;

  /// No description provided for @pendingChanges.
  ///
  /// In fr, this message translates to:
  /// **'Modifications en attente d\'envoi'**
  String get pendingChanges;

  /// No description provided for @peopleCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Personne} =1{1 personne} other{{count} personnes}}'**
  String peopleCount(int count);

  /// No description provided for @perHour.
  ///
  /// In fr, this message translates to:
  /// **'/h'**
  String get perHour;

  /// No description provided for @pilotedBy.
  ///
  /// In fr, this message translates to:
  /// **'Agent de {name}'**
  String pilotedBy(String name);

  /// No description provided for @policies.
  ///
  /// In fr, this message translates to:
  /// **'Politiques d\'absence'**
  String get policies;

  /// No description provided for @policy.
  ///
  /// In fr, this message translates to:
  /// **'Type d\'absence'**
  String get policy;

  /// No description provided for @policyExample.
  ///
  /// In fr, this message translates to:
  /// **'Congés payés, RTT, Maladie…'**
  String get policyExample;

  /// No description provided for @previousWeek.
  ///
  /// In fr, this message translates to:
  /// **'Semaine précédente'**
  String get previousWeek;

  /// No description provided for @profile.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get profile;

  /// No description provided for @project.
  ///
  /// In fr, this message translates to:
  /// **'Projet'**
  String get project;

  /// No description provided for @projectCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{aucun projet} =1{1 projet} other{{count} projets}}'**
  String projectCount(int count);

  /// No description provided for @projectRequired.
  ///
  /// In fr, this message translates to:
  /// **'Un projet est obligatoire dans ce workspace.'**
  String get projectRequired;

  /// No description provided for @projects.
  ///
  /// In fr, this message translates to:
  /// **'Projets'**
  String get projects;

  /// No description provided for @publicProject.
  ///
  /// In fr, this message translates to:
  /// **'Projet public'**
  String get publicProject;

  /// No description provided for @publicProjectHelp.
  ///
  /// In fr, this message translates to:
  /// **'Visible et utilisable par tous les membres'**
  String get publicProjectHelp;

  /// No description provided for @quantityHours.
  ///
  /// In fr, this message translates to:
  /// **'Quantité (h)'**
  String get quantityHours;

  /// No description provided for @readOnlyTimeOf.
  ///
  /// In fr, this message translates to:
  /// **'Temps de {name} : consultation seulement.'**
  String readOnlyTimeOf(String name);

  /// No description provided for @reject.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get reject;

  /// No description provided for @remaining.
  ///
  /// In fr, this message translates to:
  /// **'restants'**
  String get remaining;

  /// No description provided for @remove.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get remove;

  /// No description provided for @removeAgent.
  ///
  /// In fr, this message translates to:
  /// **'Retirer cet agent ?'**
  String get removeAgent;

  /// No description provided for @removeAgentMessage.
  ///
  /// In fr, this message translates to:
  /// **'Les sessions Claude Code de {pilot} ne produiront plus de temps, même avec un nouveau poste connecté. Ses entrées passées sont conservées. Pour une simple pause, choisissez plutôt Désactiver. Un administrateur peut le restaurer depuis Équipe, rubrique Agents retirés.'**
  String removeAgentMessage(String pilot);

  /// No description provided for @removedAgentOf.
  ///
  /// In fr, this message translates to:
  /// **'Agent de {name} · retiré le {date}'**
  String removedAgentOf(String name, String date);

  /// No description provided for @removedAgents.
  ///
  /// In fr, this message translates to:
  /// **'Agents retirés'**
  String get removedAgents;

  /// No description provided for @removedAgentsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Leur temps n\'est plus enregistré, même si leur pilote connecte un nouveau poste.'**
  String get removedAgentsHelp;

  /// No description provided for @removeMember.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ce membre ?'**
  String get removeMember;

  /// No description provided for @removeMemberMessage.
  ///
  /// In fr, this message translates to:
  /// **'La personne perd l\'accès au workspace. Ses entrées passées sont conservées.'**
  String get removeMemberMessage;

  /// No description provided for @rename.
  ///
  /// In fr, this message translates to:
  /// **'Renommer'**
  String get rename;

  /// No description provided for @reopen.
  ///
  /// In fr, this message translates to:
  /// **'Rouvrir'**
  String get reopen;

  /// No description provided for @repoAttached.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Dépôt rattaché à ce projet.} =1{Dépôt rattaché à ce projet, et 1 autre entrée.} other{Dépôt rattaché à ce projet, et {count} autres entrées.}}'**
  String repoAttached(int count);

  /// No description provided for @repoAttachOffline.
  ///
  /// In fr, this message translates to:
  /// **'Entrée enregistrée, mais le dépôt n\'a pas pu être rattaché : il faut être en ligne.'**
  String get repoAttachOffline;

  /// No description provided for @reports.
  ///
  /// In fr, this message translates to:
  /// **'Rapports'**
  String get reports;

  /// No description provided for @repoUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Entrée enregistrée, mais son dépôt est inconnu : rien à rattacher.'**
  String get repoUnknown;

  /// No description provided for @requestSent.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée.'**
  String get requestSent;

  /// No description provided for @requestTimeOff.
  ///
  /// In fr, this message translates to:
  /// **'Demander une absence'**
  String get requestTimeOff;

  /// No description provided for @requireDescription.
  ///
  /// In fr, this message translates to:
  /// **'Description obligatoire'**
  String get requireDescription;

  /// No description provided for @requireProject.
  ///
  /// In fr, this message translates to:
  /// **'Projet obligatoire'**
  String get requireProject;

  /// No description provided for @requiresApproval.
  ///
  /// In fr, this message translates to:
  /// **'Validation requise'**
  String get requiresApproval;

  /// No description provided for @requiresApprovalHint.
  ///
  /// In fr, this message translates to:
  /// **'Un manager doit valider cette demande.'**
  String get requiresApprovalHint;

  /// No description provided for @resetEmailSent.
  ///
  /// In fr, this message translates to:
  /// **'Email de réinitialisation envoyé.'**
  String get resetEmailSent;

  /// No description provided for @restore.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer'**
  String get restore;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @revoke.
  ///
  /// In fr, this message translates to:
  /// **'Révoquer'**
  String get revoke;

  /// No description provided for @revokeTokenConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Révoquer le jeton de « {name} » ? Ce poste n\'enverra plus le temps de Claude.'**
  String revokeTokenConfirm(String name);

  /// No description provided for @taskTokens.
  ///
  /// In fr, this message translates to:
  /// **'Lecture des tâches par un outil'**
  String get taskTokens;

  /// No description provided for @taskTokensHelp.
  ///
  /// In fr, this message translates to:
  /// **'Un jeton qui ne fait que lire les tâches, pour un outil externe'**
  String get taskTokensHelp;

  /// No description provided for @taskTokensIntro.
  ///
  /// In fr, this message translates to:
  /// **'Un outil externe (tableau de bord, autre IA…) lit les tâches de l\'entreprise avec l\'un de ces jetons : toutes les tâches, comme un membre, mais rien d\'autre (ni temps, ni activité, ni réglages). Il ne peut rien modifier.'**
  String get taskTokensIntro;

  /// No description provided for @taskTokenUsage.
  ///
  /// In fr, this message translates to:
  /// **'À envoyer dans l\'en-tête Authorization ; une tâche se lit par sa clé, …/api/tasks/CLK-42.'**
  String get taskTokenUsage;

  /// No description provided for @taskTokenCreated.
  ///
  /// In fr, this message translates to:
  /// **'Copiez ce jeton maintenant : il ne sera plus affiché.'**
  String get taskTokenCreated;

  /// No description provided for @noTaskTokens.
  ///
  /// In fr, this message translates to:
  /// **'Aucun jeton de lecture pour l\'instant.'**
  String get noTaskTokens;

  /// No description provided for @newTaskToken.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau jeton'**
  String get newTaskToken;

  /// No description provided for @createTaskToken.
  ///
  /// In fr, this message translates to:
  /// **'Créer le jeton'**
  String get createTaskToken;

  /// No description provided for @taskTokenName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de l\'outil'**
  String get taskTokenName;

  /// No description provided for @taskTokenNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Tableau de bord, n8n…'**
  String get taskTokenNameHint;

  /// No description provided for @taskTokenReadOnly.
  ///
  /// In fr, this message translates to:
  /// **'Lecture des tâches seulement'**
  String get taskTokenReadOnly;

  /// No description provided for @tokenNeverUsed.
  ///
  /// In fr, this message translates to:
  /// **'Jamais utilisé'**
  String get tokenNeverUsed;

  /// No description provided for @tokenUsedOn.
  ///
  /// In fr, this message translates to:
  /// **'Dernière utilisation le {date}'**
  String tokenUsedOn(Object date);

  /// No description provided for @revokeTaskTokenConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Révoquer le jeton « {name} » ? Cet outil ne pourra plus lire les tâches.'**
  String revokeTaskTokenConfirm(Object name);

  /// No description provided for @role.
  ///
  /// In fr, this message translates to:
  /// **'Rôle'**
  String get role;

  /// No description provided for @roleAdmin.
  ///
  /// In fr, this message translates to:
  /// **'Administrateur'**
  String get roleAdmin;

  /// No description provided for @roleManager.
  ///
  /// In fr, this message translates to:
  /// **'Manager'**
  String get roleManager;

  /// No description provided for @roleMember.
  ///
  /// In fr, this message translates to:
  /// **'Membre'**
  String get roleMember;

  /// No description provided for @roleOwner.
  ///
  /// In fr, this message translates to:
  /// **'Propriétaire'**
  String get roleOwner;

  /// No description provided for @rounding.
  ///
  /// In fr, this message translates to:
  /// **'Arrondi des durées'**
  String get rounding;

  /// No description provided for @roundingHelp.
  ///
  /// In fr, this message translates to:
  /// **'Appliqué aux factures, et dans les rapports si demandé'**
  String get roundingHelp;

  /// No description provided for @roundingMinimumRule.
  ///
  /// In fr, this message translates to:
  /// **'Chaque séance de travail pour un client compte au moins {minutes} min, puis son temps réel : 2 min comptent {minutes} min. Une séance, c\'est le travail d\'une personne ou d\'un agent Claude pour ce client, sans pause de plus de {minutes} min. Deux clients servis en même temps comptent chacun.'**
  String roundingMinimumRule(int minutes);

  /// No description provided for @roundingNearestRule.
  ///
  /// In fr, this message translates to:
  /// **'Chaque entrée est arrondie au plus proche multiple de {minutes} min : une entrée très courte peut compter 0.'**
  String roundingNearestRule(int minutes);

  /// No description provided for @roundingMinimum.
  ///
  /// In fr, this message translates to:
  /// **'Minimum par séance'**
  String get roundingMinimum;

  /// No description provided for @roundingNearest.
  ///
  /// In fr, this message translates to:
  /// **'Au plus proche'**
  String get roundingNearest;

  /// No description provided for @roundingModeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Mode d\'arrondi'**
  String get roundingModeLabel;

  /// No description provided for @runningTimer.
  ///
  /// In fr, this message translates to:
  /// **'Chronomètre en cours'**
  String get runningTimer;

  /// No description provided for @runningTimersCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 chronomètre en cours} other{{count} chronomètres en cours}}'**
  String runningTimersCount(int count);

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré.'**
  String get saved;

  /// No description provided for @schedule.
  ///
  /// In fr, this message translates to:
  /// **'Planning'**
  String get schedule;

  /// No description provided for @search.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get search;

  /// No description provided for @searchProjectOrTask.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un projet, une tâche, un client'**
  String get searchProjectOrTask;

  /// No description provided for @searchTags.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher ou créer un tag'**
  String get searchTags;

  /// No description provided for @selectAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout cocher'**
  String get selectAll;

  /// No description provided for @selectProject.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un projet'**
  String get selectProject;

  /// No description provided for @selectTeammates.
  ///
  /// In fr, this message translates to:
  /// **'Choisir les collaborateurs'**
  String get selectTeammates;

  /// No description provided for @send.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get send;

  /// No description provided for @sendMagicLink.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir un lien de connexion'**
  String get sendMagicLink;

  /// No description provided for @setPassword.
  ///
  /// In fr, this message translates to:
  /// **'Définir le mot de passe'**
  String get setPassword;

  /// No description provided for @setPasswordHelp.
  ///
  /// In fr, this message translates to:
  /// **'Utile après une invitation ou un lien magique'**
  String get setPasswordHelp;

  /// No description provided for @settings.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settings;

  /// No description provided for @showArchived.
  ///
  /// In fr, this message translates to:
  /// **'Archivés'**
  String get showArchived;

  /// No description provided for @showSimilarEntries.
  ///
  /// In fr, this message translates to:
  /// **'Afficher les {count} entrées'**
  String showSimilarEntries(int count);

  /// No description provided for @signIn.
  ///
  /// In fr, this message translates to:
  /// **'Connexion'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get signOut;

  /// No description provided for @signOutHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les données locales de cet appareil seront effacées.'**
  String get signOutHelp;

  /// No description provided for @signUp.
  ///
  /// In fr, this message translates to:
  /// **'Inscription'**
  String get signUp;

  /// No description provided for @similarEntriesEditHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les horaires de chaque entrée ne changent pas.'**
  String get similarEntriesEditHelp;

  /// No description provided for @similarEntriesLocked.
  ///
  /// In fr, this message translates to:
  /// **'Certaines entrées de ce groupe ne sont plus modifiables'**
  String get similarEntriesLocked;

  /// No description provided for @start.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer'**
  String get start;

  /// No description provided for @startInFuture.
  ///
  /// In fr, this message translates to:
  /// **'L\'heure de début ne peut pas être dans le futur.'**
  String get startInFuture;

  /// No description provided for @startTime.
  ///
  /// In fr, this message translates to:
  /// **'Début'**
  String get startTime;

  /// No description provided for @statusApproved.
  ///
  /// In fr, this message translates to:
  /// **'Approuvée'**
  String get statusApproved;

  /// No description provided for @statusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get statusCancelled;

  /// No description provided for @statusNotSubmitted.
  ///
  /// In fr, this message translates to:
  /// **'Semaine non soumise'**
  String get statusNotSubmitted;

  /// No description provided for @statusPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get statusPending;

  /// No description provided for @statusRejected.
  ///
  /// In fr, this message translates to:
  /// **'Refusée'**
  String get statusRejected;

  /// No description provided for @statusSubmitted.
  ///
  /// In fr, this message translates to:
  /// **'En attente d\'approbation'**
  String get statusSubmitted;

  /// No description provided for @statusWithdrawn.
  ///
  /// In fr, this message translates to:
  /// **'Retirée'**
  String get statusWithdrawn;

  /// No description provided for @stop.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter'**
  String get stop;

  /// No description provided for @submitForApproval.
  ///
  /// In fr, this message translates to:
  /// **'Soumettre pour approbation'**
  String get submitForApproval;

  /// No description provided for @submittedForApproval.
  ///
  /// In fr, this message translates to:
  /// **'Semaine soumise ({total}).'**
  String submittedForApproval(String total);

  /// No description provided for @subtotal.
  ///
  /// In fr, this message translates to:
  /// **'Sous-total HT'**
  String get subtotal;

  /// No description provided for @summary.
  ///
  /// In fr, this message translates to:
  /// **'Résumé'**
  String get summary;

  /// No description provided for @switchWorkspace.
  ///
  /// In fr, this message translates to:
  /// **'Changer de workspace'**
  String get switchWorkspace;

  /// No description provided for @syncStatus.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisation'**
  String get syncStatus;

  /// No description provided for @synced.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisé'**
  String get synced;

  /// No description provided for @syncing.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisation…'**
  String get syncing;

  /// No description provided for @systemLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue du système'**
  String get systemLanguage;

  /// No description provided for @tag.
  ///
  /// In fr, this message translates to:
  /// **'Tag'**
  String get tag;

  /// No description provided for @tagline.
  ///
  /// In fr, this message translates to:
  /// **'Suivi du temps libre et auto-hébergé'**
  String get tagline;

  /// No description provided for @tags.
  ///
  /// In fr, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @taskCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 tâche} other{{count} tâches}}'**
  String taskCount(int count);

  /// No description provided for @taskCreation.
  ///
  /// In fr, this message translates to:
  /// **'Création de tâches'**
  String get taskCreation;

  /// No description provided for @taskCreationEveryone.
  ///
  /// In fr, this message translates to:
  /// **'Tout le monde'**
  String get taskCreationEveryone;

  /// No description provided for @taskCreationHelp.
  ///
  /// In fr, this message translates to:
  /// **'Qui peut créer une tâche depuis le sélecteur de projet (chronomètre, saisie).'**
  String get taskCreationHelp;

  /// No description provided for @taskKeyPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Préfixe des tâches'**
  String get taskKeyPrefix;

  /// No description provided for @taskKeyPrefixHelp.
  ///
  /// In fr, this message translates to:
  /// **'Chaque tâche reçoit une clé, comme {example}, à citer dans un message de commit ou à donner à Claude pour reprendre la tâche.'**
  String taskKeyPrefixHelp(String example);

  /// No description provided for @taskKeyPrefixInvalid.
  ///
  /// In fr, this message translates to:
  /// **'De 2 à 10 lettres ou chiffres, en commençant par une lettre.'**
  String get taskKeyPrefixInvalid;

  /// No description provided for @tasks.
  ///
  /// In fr, this message translates to:
  /// **'Tâches'**
  String get tasks;

  /// No description provided for @searchTasks.
  ///
  /// In fr, this message translates to:
  /// **'Clé ou nom'**
  String get searchTasks;

  /// No description provided for @showDoneTasks.
  ///
  /// In fr, this message translates to:
  /// **'Terminées'**
  String get showDoneTasks;

  /// No description provided for @noTasksMessage.
  ///
  /// In fr, this message translates to:
  /// **'Créez une tâche ici, ou laissez Claude Code les créer : il range chaque session dans une tâche.'**
  String get noTasksMessage;

  /// No description provided for @lastActivityOn.
  ///
  /// In fr, this message translates to:
  /// **'Dernière activité le {date}'**
  String lastActivityOn(String date);

  /// No description provided for @taskNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Tâche introuvable'**
  String get taskNotFound;

  /// No description provided for @taskNotFoundMessage.
  ///
  /// In fr, this message translates to:
  /// **'Elle a été supprimée, ou n\'est pas encore arrivée sur cet appareil.'**
  String get taskNotFoundMessage;

  /// No description provided for @copyTaskKey.
  ///
  /// In fr, this message translates to:
  /// **'Copier la clé'**
  String get copyTaskKey;

  /// No description provided for @taskKeyPending.
  ///
  /// In fr, this message translates to:
  /// **'Clé attribuée à la prochaine synchronisation'**
  String get taskKeyPending;

  /// No description provided for @taskDone.
  ///
  /// In fr, this message translates to:
  /// **'Terminée'**
  String get taskDone;

  /// No description provided for @stageTodo.
  ///
  /// In fr, this message translates to:
  /// **'À faire'**
  String get stageTodo;

  /// No description provided for @stageInProgress.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get stageInProgress;

  /// No description provided for @allStages.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les étapes'**
  String get allStages;

  /// No description provided for @taskDescription.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get taskDescription;

  /// No description provided for @addDescription.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get addDescription;

  /// No description provided for @descriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'Markdown : # titres, - listes, [liens](https://…), `code`'**
  String get descriptionHint;

  /// No description provided for @timeSpent.
  ///
  /// In fr, this message translates to:
  /// **'Temps passé'**
  String get timeSpent;

  /// No description provided for @timeSpentHelp.
  ///
  /// In fr, this message translates to:
  /// **'Sous-tâches comprises, d\'après les entrées que vous voyez.'**
  String get timeSpentHelp;

  /// No description provided for @noTimeOnTask.
  ///
  /// In fr, this message translates to:
  /// **'Aucun temps sur cette tâche pour l\'instant.'**
  String get noTimeOnTask;

  /// No description provided for @noSubtasks.
  ///
  /// In fr, this message translates to:
  /// **'Aucune sous-tâche.'**
  String get noSubtasks;

  /// No description provided for @branch.
  ///
  /// In fr, this message translates to:
  /// **'Branche'**
  String get branch;

  /// No description provided for @branchHelp.
  ///
  /// In fr, this message translates to:
  /// **'Nom proposé pour une branche Git, avec la clé de la tâche.'**
  String get branchHelp;

  /// No description provided for @copyBranchName.
  ///
  /// In fr, this message translates to:
  /// **'Copier le nom de branche'**
  String get copyBranchName;

  /// No description provided for @commits.
  ///
  /// In fr, this message translates to:
  /// **'Commits'**
  String get commits;

  /// No description provided for @commitsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Commits faits pendant les sessions de Claude Code rangées dans cette tâche ou ses sous-tâches.'**
  String get commitsHelp;

  /// No description provided for @noCommits.
  ///
  /// In fr, this message translates to:
  /// **'Aucun commit pour l\'instant.'**
  String get noCommits;

  /// No description provided for @commitsUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Commits indisponibles : le serveur ne répond pas.'**
  String get commitsUnavailable;

  /// No description provided for @claudePlans.
  ///
  /// In fr, this message translates to:
  /// **'Plans de Claude'**
  String get claudePlans;

  /// No description provided for @claudePlansHelp.
  ///
  /// In fr, this message translates to:
  /// **'Plans validés pendant les sessions de Claude Code rangées dans cette tâche ou ses sous-tâches. Visibles par la personne qui pilotait Claude, ses chefs d\'équipe et les managers.'**
  String get claudePlansHelp;

  /// No description provided for @noPlans.
  ///
  /// In fr, this message translates to:
  /// **'Aucun plan pour l\'instant : Claude joint le sien quand vous le validez.'**
  String get noPlans;

  /// No description provided for @plansUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Plans indisponibles : le serveur ne répond pas.'**
  String get plansUnavailable;

  /// No description provided for @deletePlanTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce plan ?'**
  String get deletePlanTitle;

  /// No description provided for @deletePlanMessage.
  ///
  /// In fr, this message translates to:
  /// **'Il sera effacé du serveur, sans retour possible. Le fichier reste sur l\'ordinateur où Claude l\'a écrit.'**
  String get deletePlanMessage;

  /// No description provided for @planDeleteFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le plan n\'a pas pu être supprimé : le serveur ne répond pas.'**
  String get planDeleteFailed;

  /// No description provided for @agentPlans.
  ///
  /// In fr, this message translates to:
  /// **'Plans de Claude'**
  String get agentPlans;

  /// No description provided for @agentPlansHelp.
  ///
  /// In fr, this message translates to:
  /// **'Claude Code joint à la tâche le plan que vous validez (fichier Markdown). Visible sur la fiche de la tâche par la personne qui pilotait Claude, ses chefs d\'équipe et les managers ; jamais dans les rapports, factures ni exports. Désactivé, aucun plan ne quitte les ordinateurs.'**
  String get agentPlansHelp;

  /// No description provided for @recentEntries.
  ///
  /// In fr, this message translates to:
  /// **'Entrées'**
  String get recentEntries;

  /// No description provided for @recentEntriesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les {count} plus récentes.'**
  String recentEntriesHelp(int count);

  /// No description provided for @taskCreationManagers.
  ///
  /// In fr, this message translates to:
  /// **'Managers et administrateurs'**
  String get taskCreationManagers;

  /// No description provided for @tax.
  ///
  /// In fr, this message translates to:
  /// **'TVA'**
  String get tax;

  /// No description provided for @taxPercent.
  ///
  /// In fr, this message translates to:
  /// **'TVA'**
  String get taxPercent;

  /// No description provided for @team.
  ///
  /// In fr, this message translates to:
  /// **'Équipe'**
  String get team;

  /// No description provided for @teamEntry.
  ///
  /// In fr, this message translates to:
  /// **'Pointage d\'équipe'**
  String get teamEntry;

  /// No description provided for @teamEntryHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les présents sont cochés d\'office (sauf absence validée ou journée déjà saisie) : une entrée est créée pour chacun, même hors ligne. Touchez les horaires d\'une personne pour noter une exception (« Départ à 15:00 »).'**
  String get teamEntryHelp;

  /// No description provided for @teamManagerOf.
  ///
  /// In fr, this message translates to:
  /// **'Chef d\'équipe de…'**
  String get teamManagerOf;

  /// No description provided for @teamManagerOfHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ce membre verra le temps des personnes choisies et approuvera leurs feuilles de temps. La saisie pour autrui dépend du réglage du workspace.'**
  String get teamManagerOfHelp;

  /// No description provided for @teamMemberHint.
  ///
  /// In fr, this message translates to:
  /// **'Seuls les managers voient l\'activité de toute l\'équipe.'**
  String get teamMemberHint;

  /// No description provided for @teamRequests.
  ///
  /// In fr, this message translates to:
  /// **'Demandes de l\'équipe'**
  String get teamRequests;

  /// No description provided for @teammate.
  ///
  /// In fr, this message translates to:
  /// **'Collaborateur'**
  String get teammate;

  /// No description provided for @teammates.
  ///
  /// In fr, this message translates to:
  /// **'Collaborateurs'**
  String get teammates;

  /// No description provided for @thisMonth.
  ///
  /// In fr, this message translates to:
  /// **'Ce mois-ci'**
  String get thisMonth;

  /// No description provided for @thisWeek.
  ///
  /// In fr, this message translates to:
  /// **'Cette semaine'**
  String get thisWeek;

  /// No description provided for @thisYear.
  ///
  /// In fr, this message translates to:
  /// **'Cette année'**
  String get thisYear;

  /// No description provided for @timeForOthers.
  ///
  /// In fr, this message translates to:
  /// **'Saisie du temps pour autrui'**
  String get timeForOthers;

  /// No description provided for @timeForOthersAdmins.
  ///
  /// In fr, this message translates to:
  /// **'Administrateurs'**
  String get timeForOthersAdmins;

  /// No description provided for @timeForOthersAdminsAndTeamManagers.
  ///
  /// In fr, this message translates to:
  /// **'Administrateurs et chefs d\'équipe'**
  String get timeForOthersAdminsAndTeamManagers;

  /// No description provided for @timeForOthersHelp.
  ///
  /// In fr, this message translates to:
  /// **'Qui peut saisir et modifier le temps des autres membres.'**
  String get timeForOthersHelp;

  /// No description provided for @timeOff.
  ///
  /// In fr, this message translates to:
  /// **'Absences'**
  String get timeOff;

  /// No description provided for @timeTracker.
  ///
  /// In fr, this message translates to:
  /// **'Suivi du temps'**
  String get timeTracker;

  /// No description provided for @timerAlreadyRunningOnTask.
  ///
  /// In fr, this message translates to:
  /// **'Un chronomètre tourne déjà sur cette tâche'**
  String get timerAlreadyRunningOnTask;

  /// No description provided for @timesheet.
  ///
  /// In fr, this message translates to:
  /// **'Feuille de temps'**
  String get timesheet;

  /// No description provided for @toApprove.
  ///
  /// In fr, this message translates to:
  /// **'À valider'**
  String get toApprove;

  /// No description provided for @today.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd\'hui'**
  String get today;

  /// No description provided for @total.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @totalInclTax.
  ///
  /// In fr, this message translates to:
  /// **'Total TTC'**
  String get totalInclTax;

  /// No description provided for @totalTime.
  ///
  /// In fr, this message translates to:
  /// **'Temps total'**
  String get totalTime;

  /// No description provided for @tracked.
  ///
  /// In fr, this message translates to:
  /// **'Suivi'**
  String get tracked;

  /// No description provided for @unitPrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix unitaire HT'**
  String get unitPrice;

  /// No description provided for @unlimited.
  ///
  /// In fr, this message translates to:
  /// **'Illimité'**
  String get unlimited;

  /// No description provided for @unlock.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller'**
  String get unlock;

  /// No description provided for @unpaid.
  ///
  /// In fr, this message translates to:
  /// **'Non rémunérée'**
  String get unpaid;

  /// No description provided for @used.
  ///
  /// In fr, this message translates to:
  /// **'Pris'**
  String get used;

  /// No description provided for @user.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur'**
  String get user;

  /// No description provided for @userGuide.
  ///
  /// In fr, this message translates to:
  /// **'Guide d\'utilisation'**
  String get userGuide;

  /// No description provided for @userGuideHelp.
  ///
  /// In fr, this message translates to:
  /// **'Comment utiliser Clockifai selon votre rôle, avec des vidéos de démonstration.'**
  String get userGuideHelp;

  /// No description provided for @appVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version {version}'**
  String appVersion(String version);

  /// No description provided for @serverVersion.
  ///
  /// In fr, this message translates to:
  /// **'Serveur : {version}'**
  String serverVersion(String version);

  /// No description provided for @serverVersionUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Version du serveur inconnue (serveur injoignable)'**
  String get serverVersionUnknown;

  /// No description provided for @users.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateurs'**
  String get users;

  /// No description provided for @view.
  ///
  /// In fr, this message translates to:
  /// **'Consulter'**
  String get view;

  /// No description provided for @weekOf.
  ///
  /// In fr, this message translates to:
  /// **'Semaine du {date}'**
  String weekOf(String date);

  /// No description provided for @weekStartsOn.
  ///
  /// In fr, this message translates to:
  /// **'La semaine commence le'**
  String get weekStartsOn;

  /// No description provided for @weekTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total semaine'**
  String get weekTotal;

  /// No description provided for @weeksCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 semaine} other{{count} semaines}}'**
  String weeksCount(int count);

  /// No description provided for @whatAreYouWorkingOn.
  ///
  /// In fr, this message translates to:
  /// **'Sur quoi travaillez-vous ?'**
  String get whatAreYouWorkingOn;

  /// No description provided for @withdraw.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get withdraw;

  /// No description provided for @workspaceCreated.
  ///
  /// In fr, this message translates to:
  /// **'Workspace créé. Il apparaîtra après synchronisation.'**
  String get workspaceCreated;

  /// No description provided for @workspaceSettings.
  ///
  /// In fr, this message translates to:
  /// **'Réglages du workspace'**
  String get workspaceSettings;

  /// No description provided for @workspaces.
  ///
  /// In fr, this message translates to:
  /// **'Workspaces'**
  String get workspaces;

  /// No description provided for @year.
  ///
  /// In fr, this message translates to:
  /// **'an'**
  String get year;

  /// No description provided for @yesterday.
  ///
  /// In fr, this message translates to:
  /// **'Hier'**
  String get yesterday;

  /// No description provided for @yourName.
  ///
  /// In fr, this message translates to:
  /// **'Votre nom'**
  String get yourName;

  /// No description provided for @navWeek.
  ///
  /// In fr, this message translates to:
  /// **'Semaine'**
  String get navWeek;

  /// No description provided for @navPeople.
  ///
  /// In fr, this message translates to:
  /// **'Personnes'**
  String get navPeople;

  /// No description provided for @navProjectsClients.
  ///
  /// In fr, this message translates to:
  /// **'Projets et clients'**
  String get navProjectsClients;

  /// No description provided for @searchOrAct.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher ou agir'**
  String get searchOrAct;

  /// No description provided for @syncedWorksOffline.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisé · fonctionne hors ligne'**
  String get syncedWorksOffline;

  /// No description provided for @addTime.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter du temps'**
  String get addTime;

  /// No description provided for @add.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get add;

  /// No description provided for @inviteByEmail.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer l\'invitation par email'**
  String get inviteByEmail;

  /// No description provided for @inviteNoMail.
  ///
  /// In fr, this message translates to:
  /// **'Pas de serveur de mail sur cette installation : vous copierez le lien.'**
  String get inviteNoMail;

  /// No description provided for @inviteReady.
  ///
  /// In fr, this message translates to:
  /// **'Invitation prête'**
  String get inviteReady;

  /// No description provided for @inviteEmailedTo.
  ///
  /// In fr, this message translates to:
  /// **'Un email d\'invitation est parti à {email}. Vous pouvez aussi lui transmettre ce lien :'**
  String inviteEmailedTo(String email);

  /// No description provided for @inviteShareWith.
  ///
  /// In fr, this message translates to:
  /// **'Transmettez ce lien à {email} :'**
  String inviteShareWith(String email);

  /// No description provided for @copyLink.
  ///
  /// In fr, this message translates to:
  /// **'Copier le lien'**
  String get copyLink;

  /// No description provided for @linkCopied.
  ///
  /// In fr, this message translates to:
  /// **'Lien copié'**
  String get linkCopied;

  /// No description provided for @journalToComplete.
  ///
  /// In fr, this message translates to:
  /// **'À compléter'**
  String get journalToComplete;

  /// No description provided for @journalFill.
  ///
  /// In fr, this message translates to:
  /// **'Remplir'**
  String get journalFill;

  /// No description provided for @journalNothingToday.
  ///
  /// In fr, this message translates to:
  /// **'Rien de saisi aujourd\'hui'**
  String get journalNothingToday;

  /// No description provided for @journalNothingThatDay.
  ///
  /// In fr, this message translates to:
  /// **'Rien de saisi ce jour-là'**
  String get journalNothingThatDay;

  /// No description provided for @likeDayQuestion.
  ///
  /// In fr, this message translates to:
  /// **'{label} ?'**
  String likeDayQuestion(String label);

  /// No description provided for @resumeDay.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre la journée · {duration}'**
  String resumeDay(String duration);

  /// No description provided for @journalFromPlanning.
  ///
  /// In fr, this message translates to:
  /// **'Selon le planning'**
  String get journalFromPlanning;

  /// No description provided for @journalSomethingElse.
  ///
  /// In fr, this message translates to:
  /// **'Autre chose'**
  String get journalSomethingElse;

  /// No description provided for @journalYourDay.
  ///
  /// In fr, this message translates to:
  /// **'Votre journée'**
  String get journalYourDay;

  /// No description provided for @change.
  ///
  /// In fr, this message translates to:
  /// **'Changer'**
  String get change;

  /// No description provided for @descriptionOptional.
  ///
  /// In fr, this message translates to:
  /// **'Description (facultative)'**
  String get descriptionOptional;

  /// No description provided for @minus15.
  ///
  /// In fr, this message translates to:
  /// **'Retirer 15 minutes'**
  String get minus15;

  /// No description provided for @plus15.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter 15 minutes'**
  String get plus15;

  /// No description provided for @quickAddSaved.
  ///
  /// In fr, this message translates to:
  /// **'Ajouté : {duration} · {range}'**
  String quickAddSaved(String duration, String range);

  /// No description provided for @saveDuration.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer · {duration}'**
  String saveDuration(String duration);

  /// No description provided for @subtaskCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 sous-tâche} other{{count} sous-tâches}}'**
  String subtaskCount(int count);

  /// No description provided for @createSubtask.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une sous-tâche'**
  String get createSubtask;

  /// No description provided for @newSubtaskIn.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle sous-tâche de {task}'**
  String newSubtaskIn(String task);

  /// No description provided for @subtasks.
  ///
  /// In fr, this message translates to:
  /// **'Sous-tâches'**
  String get subtasks;

  /// No description provided for @task.
  ///
  /// In fr, this message translates to:
  /// **'Tâche'**
  String get task;

  /// No description provided for @noTask.
  ///
  /// In fr, this message translates to:
  /// **'Sans tâche'**
  String get noTask;

  /// No description provided for @periodLocked.
  ///
  /// In fr, this message translates to:
  /// **'Période verrouillée : seule une personne administratrice peut y saisir du temps.'**
  String get periodLocked;

  /// No description provided for @periodApproved.
  ///
  /// In fr, this message translates to:
  /// **'Période déjà approuvée : demandez sa réouverture pour y ajouter du temps.'**
  String get periodApproved;

  /// No description provided for @taskDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Tâche « {name} » supprimée, avec ses sous-tâches ; ses entrées restent'**
  String taskDeleted(String name);

  /// No description provided for @ticket.
  ///
  /// In fr, this message translates to:
  /// **'Ticket du client'**
  String get ticket;

  /// No description provided for @ticketHint.
  ///
  /// In fr, this message translates to:
  /// **'URL Jira, Linear ou GitHub, ou clé (ENG-123)'**
  String get ticketHint;

  /// No description provided for @ticketInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Ticket non reconnu : une URL https ou une clé comme ENG-123'**
  String get ticketInvalid;

  /// No description provided for @ticketTaskExists.
  ///
  /// In fr, this message translates to:
  /// **'Ce ticket a déjà sa tâche dans ce projet : {name}'**
  String ticketTaskExists(String name);

  /// No description provided for @openTicket.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir le ticket {ticket}'**
  String openTicket(String ticket);

  /// No description provided for @createTicketTaskIn.
  ///
  /// In fr, this message translates to:
  /// **'Créer la tâche du ticket {ticket} dans :'**
  String createTicketTaskIn(String ticket);

  /// No description provided for @newTicketTask.
  ///
  /// In fr, this message translates to:
  /// **'Tâche du ticket {ticket}'**
  String newTicketTask(String ticket);

  /// No description provided for @ticketTitle.
  ///
  /// In fr, this message translates to:
  /// **'Titre (facultatif)'**
  String get ticketTitle;

  /// No description provided for @billedByTicket.
  ///
  /// In fr, this message translates to:
  /// **'Facturé par ticket'**
  String get billedByTicket;

  /// No description provided for @billedByTicketHelp.
  ///
  /// In fr, this message translates to:
  /// **'Chaque tâche est le ticket d\'un client. Claude Code demande le ticket au début de chaque session dans les dépôts de ce projet, s\'il n\'est pas dans votre message ni dans le nom de la branche.'**
  String get billedByTicketHelp;

  /// No description provided for @priority.
  ///
  /// In fr, this message translates to:
  /// **'Priorité'**
  String get priority;

  /// No description provided for @priorityUrgent.
  ///
  /// In fr, this message translates to:
  /// **'Urgente'**
  String get priorityUrgent;

  /// No description provided for @priorityHigh.
  ///
  /// In fr, this message translates to:
  /// **'Haute'**
  String get priorityHigh;

  /// No description provided for @priorityMedium.
  ///
  /// In fr, this message translates to:
  /// **'Moyenne'**
  String get priorityMedium;

  /// No description provided for @priorityLow.
  ///
  /// In fr, this message translates to:
  /// **'Basse'**
  String get priorityLow;

  /// No description provided for @noPriority.
  ///
  /// In fr, this message translates to:
  /// **'Sans priorité'**
  String get noPriority;

  /// No description provided for @allPriorities.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les priorités'**
  String get allPriorities;

  /// No description provided for @dueDate.
  ///
  /// In fr, this message translates to:
  /// **'Échéance'**
  String get dueDate;

  /// No description provided for @noDueDate.
  ///
  /// In fr, this message translates to:
  /// **'Sans échéance'**
  String get noDueDate;

  /// No description provided for @clearDueDate.
  ///
  /// In fr, this message translates to:
  /// **'Retirer l\'échéance'**
  String get clearDueDate;

  /// No description provided for @dueLateOn.
  ///
  /// In fr, this message translates to:
  /// **'En retard · {date}'**
  String dueLateOn(String date);

  /// No description provided for @assignee.
  ///
  /// In fr, this message translates to:
  /// **'Assignée à'**
  String get assignee;

  /// No description provided for @unassigned.
  ///
  /// In fr, this message translates to:
  /// **'Personne'**
  String get unassigned;

  /// No description provided for @assignedTo.
  ///
  /// In fr, this message translates to:
  /// **'Assignée à {name}'**
  String assignedTo(String name);

  /// No description provided for @myTasks.
  ///
  /// In fr, this message translates to:
  /// **'Mes tâches'**
  String get myTasks;

  /// No description provided for @allPeople.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les personnes'**
  String get allPeople;

  /// No description provided for @unassignedTasks.
  ///
  /// In fr, this message translates to:
  /// **'Non assignées'**
  String get unassignedTasks;

  /// No description provided for @allTags.
  ///
  /// In fr, this message translates to:
  /// **'Tous les tags'**
  String get allTags;

  /// No description provided for @removeTag.
  ///
  /// In fr, this message translates to:
  /// **'Retirer le tag'**
  String get removeTag;

  /// No description provided for @lateTasks.
  ///
  /// In fr, this message translates to:
  /// **'En retard'**
  String get lateTasks;

  /// No description provided for @sortRecent.
  ///
  /// In fr, this message translates to:
  /// **'Récentes d\'abord'**
  String get sortRecent;

  /// No description provided for @sortByPriority.
  ///
  /// In fr, this message translates to:
  /// **'Par priorité'**
  String get sortByPriority;

  /// No description provided for @sortByDue.
  ///
  /// In fr, this message translates to:
  /// **'Par échéance'**
  String get sortByDue;

  /// No description provided for @dueTasksTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes tâches dues'**
  String get dueTasksTitle;

  /// No description provided for @dueTasksHelp.
  ///
  /// In fr, this message translates to:
  /// **'Assignées à vous, en retard ou pour aujourd\'hui.'**
  String get dueTasksHelp;

  /// No description provided for @notAssigned.
  ///
  /// In fr, this message translates to:
  /// **'Non assignée'**
  String get notAssigned;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
