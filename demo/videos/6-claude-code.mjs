// Vidéo 6 : Alex, développeur indépendant, et son agent « Claude · Alex Girard » — le temps de Claude Code.
// L'app est celle d'une vraie instance (https://clockifai.example.fr, lib/public-instance.mjs) ; l'historique de
// Claude vient de demo/claude-history.mjs, et la session en direct est envoyée pendant le tournage avec le jeton
// que la scène « installation » retire de son lien, comme le ferait le plugin.
import { execSync } from 'node:child_process';
import { frDay, helpers, record } from '../lib/helpers.mjs';
import { claudeSession, fetchToken, postEvents, requestLink, usagePayload } from '../lib/claude.mjs';
import { PUBLIC_APP, PUBLIC_URL, routePublic, startPublicApp } from '../lib/public-instance.mjs';

export const warmup = ['alex@demo.clockifai.fr'];
export const name = '6-alex-claude-code';
const ROLE = 'Développeur';
const C = (chapter) => `Alex · ${chapter}`;
const frDate = (d) => new Intl.DateTimeFormat('fr-FR', { day: '2-digit', month: '2-digit', year: 'numeric' }).format(d);
const today = frDate(new Date());
// L'historique de Claude couvre les 6 derniers jours (demo/claude-history.mjs), à cheval sur deux semaines selon le jour.
const weekAgo = frDate(new Date(Date.now() - 6 * 86400000));
const psql = (sql) => execSync('docker exec -i supabase-db psql -U postgres -v ON_ERROR_STOP=1 -qAt', { input: sql }).toString().trim();

/** Clé (« CLK-9 ») d'une tâche d'Alex : posée par le serveur quand l'app lui a envoyé la tâche. */
async function taskKey(name) {
  for (let i = 0; i < 60; i++) {
    const key = psql(`select w.task_key_prefix || '-' || t.number from public.tasks t
      join public.workspaces w on w.id = t.workspace_id
      join public.profiles p on p.default_workspace_id = w.id join auth.users u on u.id = p.id
      where u.email = 'alex@demo.clockifai.fr' and t.name = '${name}' and t.deleted_at is null and t.number is not null`);
    if (key) return key;
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`pas de clé pour « ${name} »`);
}

export async function run(browser, failures) {
  const srv = await startPublicApp();
  let token;
  let heartbeat;
  try {
    const desktop = await record(browser, { onContext: routePublic }, async (page, clock) => {
      const h = helpers(page, failures, clock);
      await page.goto(PUBLIC_APP);
      await h.wait(3500);
      await h.card('Vidéo 6 / 6 · Claude Code', 'Alex, développeur indépendant, et son agent « Claude · Alex Girard »', [
        'Connecter son ordinateur, une fois par poste',
        'Chaque session de Claude Code devient du temps, tout seul',
        'Claude nomme la tâche de son travail',
        'Suivre ses tâches : fiche, commits et plans de Claude',
        'Contrôler et corriger le temps de son agent, et ce qu’il coûte',
        'Facturer ses heures et celles de Claude',
        'Suivre ses budgets, et les partager avec ses clients',
      ], 7000);
      await h.hideCard();

      await h.scene('connexion', async () => {
        await h.login('alex@demo.clockifai.fr');
        await h.nav('Paramètres');
        await h.reveal(/^Claude Code/, 420);
        await h.click(/^Claude Code/, 1500);
        await h.caption(C('Claude Code'), 'Paramètres › Intégrations › Claude Code',
          'Le temps de chaque session devient celui de son agent « Claude · Alex Girard », membre de l’équipe. Son Mac mini est déjà connecté.', ROLE, 6000);
        await h.clickLast(/^Connecter un poste$/, 1200);
        await h.reveal(/^Ouvrir dans VSCode$/, 420, { x: 720 });
        await h.caption(C('Claude Code'), 'Installer le plugin, une fois par ordinateur',
          'Un bouton lance l’installation dans VSCode ; sinon, une seule commande dans un terminal. Rien à régler, aucun jeton à copier.', ROLE, 6500);
        await h.clickLast(/^Fermer$/, 1000);
      });

      await h.scene('installation', async () => {
        const link = await requestLink('MacBook Air');
        await h.code('Terminal', 'sur le MacBook Air, une seule fois', [
          `claude plugin install clockifai --marketplace ${PUBLIC_URL}/api/claude/marketplace.json`,
          '',
          'claude',
          '> Bonjour',
          '',
          'Pour connecter ce poste à Clockifai, ouvrez ce lien (valable 10 minutes) :',
          `${PUBLIC_URL}/connect/…`,
        ], 9000);
        await h.hideCode();
        await page.goto(`${PUBLIC_APP}${new URL(link.url).pathname}`);
        await h.find(/^Connecter ce poste à Clockifai/, { timeout: 30000 });
        await h.caption(C('Le lien'), 'Connecter ce poste',
          'Le lien ouvre Clockifai : Alex confirme le nom du poste et c’est fini. Le jeton reste sur l’ordinateur, et le temps de Claude compte depuis le début de la session.', ROLE, 7000);
        await h.click(/^Connecter$/, 1500);
        token = await fetchToken(link.poll);
        await h.click(/^Ouvrir Clockifai$/, 2000);
      });

      await h.scene('session', async () => {
        await h.code('Terminal', 'une nouvelle conversation, dans le dépôt du site de la boulangerie', [
          'cd ~/code/site-boulangerie',
          'claude',
          '> Ajoute un formulaire de commande de gâteaux sur la page Contact',
          '',
          '# Claude nomme la tâche de ce travail : « Commande de gâteaux »',
        ], 7000);
        // Ce qu'envoie le plugin : début de session, prompt, tâche nommée par Claude, ses outils et son usage IA.
        const live = claudeSession('site-boulangerie');
        const t0 = new Date(Date.now() - 60000);
        const at = (s) => new Date(t0.getTime() + s * 1000);
        await postEvents(token, [
          live.ev('session_start', at(0), { payload: { source: 'startup' } }), live.ev('prompt', at(5)),
          live.ev('session_task', at(30), { payload: { task_name: 'Commande de gâteaux' } }),
          live.ev('agent_tool', at(55), { duration_ms: 15000 }),
          live.ev('agent_usage', at(56), { payload: usagePayload(0.5) }),
        ]);
        heartbeat = setInterval(() => postEvents(token, [live.ev('agent_tool', new Date(), { duration_ms: 15000 }),
          live.ev('agent_usage', new Date(), { payload: usagePayload(0.1) })]).catch(() => {}), 30000);
        await h.hideCode();
        await h.nav('Suivi du temps', 1000);
        await h.find(/Commande de gâteaux/, { timeout: 30000 });
        await h.caption(C('Semaine'), 'Claude travaille',
          'La session en cours, en haut de chaque page à côté du chronomètre et ici : décrite et rangée dans la tâche par le sujet que Claude a nommé. Rien à démarrer ni à arrêter : après 10 minutes sans activité, l’entrée s’arrête à la dernière action.', ROLE, 9000);
      });

      await h.scene('tâches', async () => {
        await h.nav('Paramètres');
        await h.reveal(/^Claude Code/, 420);
        await h.click(/^Claude Code/, 1500);
        await h.click(/^Une tâche par objectif/, 1200);
        await h.caption(C('Tâches de Claude'), 'Comment ranger le temps de Claude',
          'Par objectif : la tâche (« Page Contact »), d’une session à l’autre, et une sous-tâche par étape. Par session : chaque conversation a la sienne. Ou le projet seulement.', ROLE, 8000);
        await h.page.keyboard.press('Escape');
        await h.wait(800);
        await h.reveal(/^Postes connectés$/, 420, { x: 720 });
        await h.caption(C('Claude Code'), 'Postes connectés', 'Le dernier événement reçu de chaque ordinateur. Révoquer déconnecte un poste ; Reconnecter lui redonne un jeton.', ROLE, 5000);
        await h.reveal(/^Voir sa fiche dans l'équipe$/, 300, { x: 720 });
        await h.click(/^Voir sa fiche dans l'équipe$/, 2500);
        await h.caption(C('Équipe'), 'Un membre de l’équipe, piloté par Alex',
          'L’agent a sa fiche : ses sessions en cours, son total de la semaine et son coût IA estimé. Un administrateur peut le désactiver ou le retirer.', ROLE, 7000);
      });

      await h.scene('fiche de tâche', async () => {
        await h.nav('Tâches');
        await h.reveal(/Rappels par SMS/, 420);
        await h.caption(C('Tâches'), 'Suivre ses tâches, sans Jira ni Linear',
          'Les tâches ouvertes de tous les projets, celles d’Alex comme celles de Claude : clé, étape, dernier temps passé, priorité, échéance, personne assignée et tags. Filtres par projet, étape, priorité, personne ou tag, « En retard » ; tri par priorité ou par échéance.', ROLE, 9000);
        await h.click(/Rappels par SMS/, 2500);
        await h.caption(C('Tâche'), 'La fiche d’une tâche',
          'Sa clé, à citer dans un commit ou à donner à Claude, son étape (À faire, En cours, Terminée) et le nom de branche à copier.', ROLE, 6500);
        // Échéance dans quelques jours, sans quitter le mois affiché par le calendrier.
        const due = new Date();
        due.setDate(Math.min(due.getDate() + 3, new Date(due.getFullYear(), due.getMonth() + 1, 0).getDate()));
        await h.click(/Sans priorité/, 900);
        await h.clickLast(/^Haute$/, 900);
        await h.click(/Sans échéance/, 1200);
        await h.click(frDay(due), 600);
        await h.click(/^OK$/, 1200);
        await h.click(/Ajouter des tags/, 1200);
        await h.click(/Confiable à une IA/, 700);
        await h.click(/^Appliquer$/, 1200);
        await h.caption(C('Tâche'), 'Qui s’en occupe, quoi d’abord, pour quand',
          'Claude l’a assignée à Alex, qui le pilote. Tout membre change la personne, la priorité, l’échéance et les tags (ceux des entrées, ou un nouveau tapé sur place) ; « Mes tâches dues » les rappelle dans Aujourd’hui.', ROLE, 7500);
        await h.click(/^Ajouter$/, 1200);
        // Le champ du dialogue a déjà le focus ; Entrée y passe à la ligne.
        await h.page.keyboard.type('Moins de rendez-vous oubliés au cabinet Dupuis.\n- SMS la veille, à 18 h\n- seulement aux patients qui l’ont accepté', { delay: 35 });
        await h.wait(600);
        await h.clickLast(/^Enregistrer$/, 1500);
        await h.caption(C('Tâche'), 'Une description en Markdown',
          'Le besoin, les critères d’acceptation, des liens : tout membre de l’équipe la complète, et change l’étape, même sur la tâche d’un autre.', ROLE, 6500);
        // En-tête du plan (le titre de la carte, juste au-dessus, reste visible), pas la carte entière : dépliée, elle
        // est plus haute que l'écran.
        await h.reveal(/^Rappels par SMS la veille/, 330);
        await h.caption(C('Tâche'), 'Le plan validé dans Claude Code',
          'Joint à la tâche si l’entreprise l’accepte (réglage « Plans de Claude », désactivé par défaut) : sinon, il ne quitte pas l’ordinateur. Lu par Alex, ses chefs d’équipe et les managers.', ROLE, 8000);
        await h.reveal(/^Commits/, 300);
        await h.caption(C('Tâche'), 'Temps, sous-tâches et commits',
          'Le temps d’Alex et celui de Claude, ses sous-tâches, et les commits des sessions de Claude sur cette tâche, avec leur lien vers GitHub.', ROLE, 7500);
      });

      await h.scene('reprendre par la clé', async () => {
        await h.nav('Tâches');
        await h.click(/^Nouvelle tâche$/, 1200);
        await h.click(/^Projet$/, 900);
        await h.pick(/^Appli de rendez-vous$/, 900);
        await h.typeInto('Nom', 'Export des rendez-vous en PDF');
        await h.clickLast(/^Enregistrer$/, 2500);
        const key = await taskKey('Export des rendez-vous en PDF');
        await h.find(new RegExp(`(^|\\s)${key}(\\s|$)`), { timeout: 30000 });
        await h.caption(C('Tâche'), 'Une nouvelle tâche, et sa clé',
          `Créée dans Clockifai, elle reçoit sa clé, ${key}, à la synchronisation : le ticket d’un client qui n’a ni Jira ni Linear.`, ROLE, 6000);
        await h.code('Terminal', 'une nouvelle conversation, dans le dépôt de l’appli de rendez-vous', [
          'cd ~/code/appli-rdv',
          'claude',
          `> Reprends ${key} : génère le PDF des rendez-vous de la semaine`,
          '',
          `# Claude range sa session dans ${key} ; « Génération du PDF » en devient une sous-tâche`,
        ], 7500);
        // Session commencée pendant que le terminal était à l'écran : quelques minutes déjà au compteur de Claude.
        const live = claudeSession('appli-rdv');
        const t0 = new Date(Date.now() - 240000);
        const at = (s) => new Date(t0.getTime() + s * 1000);
        await postEvents(token, [
          live.ev('session_start', at(0), { payload: { source: 'startup' } }), live.ev('prompt', at(5)),
          live.ev('session_task', at(30), { payload: { task_name: 'Génération du PDF', ticket: key } }),
          live.ev('agent_tool', at(120), { duration_ms: 20000 }),
          live.ev('agent_tool', at(215), { duration_ms: 15000 }),
          live.ev('agent_usage', at(230), { payload: usagePayload(0.6) }),
        ]);
        await h.hideCode();
        await h.find(/Génération du PDF/, { timeout: 30000 });
        await h.caption(C('Tâche'), 'Claude reprend la tâche par sa clé',
          `Citer ${key} suffit, ou une branche ${key.toLowerCase()}-… : la session y est rangée, son étape en sous-tâche, et la tâche passe « En cours ».`, ROLE, 8000);
      });

      await h.scene('contrôle', async () => {
        await h.nav('Rapports');
        await h.click(/^Cette semaine$/, 900);
        await h.pick(/^Période personnalisée$/, 1500);
        await h.click(/Passer à la saisie/, 1000);
        // Champs vides (étiquette « Date de début jj/mm/aaaa ») : le premier a déjà le focus.
        await h.page.keyboard.type(weekAgo, { delay: 45 });
        await h.click(/^Date de fin/, 300);
        await h.page.keyboard.type(today, { delay: 45 });
        await h.wait(400);
        await h.clickLast(/^OK$/, 1800);
        await h.click(/^Humains et agents$/, 900);
        await h.pick(/^Agents$/, 1800);
        await h.hover(/^Coût IA estimé/);
        await h.caption(C('Rapports'), 'Le temps de Claude, à part, et ce qu’il coûte',
          'Le filtre « Humains et agents » sépare les heures d’Alex de celles de son agent. « Coût IA estimé » : ses tokens au tarif de l’API d’Anthropic, en dollars (avec un abonnement Claude, un ordre de grandeur).', ROLE, 8000);
        await h.click(/^Agents$/, 900);
        await h.pick(/^Humains et agents$/, 1500);
        await h.click(/^Détaillé$/, 1500);
        await h.reveal(/^Détaillé$/, 230);
        await h.caption(C('Rapports'), 'Jour par jour',
          'Les heures d’Alex et celles de Claude ; chaque session décrite par son sujet et rangée dans sa tâche, avec ses tokens et son coût.', ROLE, 7000);
        // Sur la ligne d'une entrée de Claude, l'étiquette commence par l'infobulle de l'usage IA.
        await h.reveal(/(^|\n)Optimisation des images/, 420);
        await h.click(/(^|\n)Optimisation des images/, 2000);
        await h.caption(C('Rapports'), 'Corriger le temps de son agent',
          'Projet, tâche, description, horaires, ou supprimer l’entrée. Pas d’ajout à la main : seul Claude Code enregistre ce temps, et une correction n’est jamais écrasée.', ROLE, 7000);
        await h.hover(/^Usage IA/);
        await h.caption(C('Rapports'), 'Usage IA de la session',
          'Par modèle et par effort : appels, tokens en entrée et en sortie, écrits et lus en cache. Le plugin ne lit que ces totaux dans la transcription, jamais vos messages.', ROLE, 7500);
        await h.clickLast(/^Annuler$/, 1000);
      });

      await h.scene('facturation', async () => {
        await h.nav('Factures');
        await h.click(/^Nouvelle facture$/, 1500);
        await h.click(/→/, 1500);
        await h.click(/Passer à la saisie/, 1000);
        await h.typeInto('Date de début', `01/${today.slice(3)}`);
        await h.typeInto('Date de fin', today);
        await h.clickLast(/^OK$/, 1200);
        await h.caption(C('Factures'), 'Facturer le mois à la boulangerie', '« Détailler par tâche » est coché : une ligne par tâche, qu’elle soit d’Alex ou de Claude.', ROLE, 4000);
        await h.clickLast(/^Générer$/, 3500);
        await h.caption(C('Factures'), 'Les heures d’Alex et celles de Claude, au taux du projet',
          'Le temps de l’agent se facture comme celui d’un humain ; un réglage de l’entreprise (ou du projet) peut le rendre non facturable.', ROLE, 7000);
        await h.clickLast(/^Fermer$/, 1200);
      });

      await h.scene('budgets', async () => {
        await h.nav('Projets');
        await h.clickNear(/^Appli de rendez-vous/, /^Afficher le menu$/, 1000);
        await h.menuItem('Modifier', 2000);
        // Le menu déroulant porte aussi son libellé (« Budget ») et son aide : pas d'ancre.
        await h.reveal(/Enveloppe du projet/, 300);
        await h.click(/Enveloppe du projet/, 900);
        await h.pick(/^Forfait mensuel$/, 1200);
        await h.typeInto('Heures par mois', '30');
        await h.caption(C('Projets'), 'Un forfait mensuel',
          'Budget : Enveloppe du projet, Forfait mensuel ou Carnet d’heures. Le cabinet Dupuis paie 30 h par mois pour son appli ; ce qui reste ne se reporte pas.', ROLE, 6500);
        await h.clickLast(/^Enregistrer$/, 2000);
        await h.reveal(/du forfait mensuel de 30 h/, 360);
        await h.caption(C('Projets'), 'La jauge du mois en cours',
          'Seul le temps facturable compte, celui d’Alex comme celui de Claude, arrondi selon la règle de l’entreprise. À 80 % puis à 100 %, Alex reçoit un email ; le client, jamais.', ROLE, 7000);
        // Sous le titre du projet, dans le même nœud d'accessibilité : pas d'ancre.
        await h.reveal(/Carnet : \d/, 360);
        await h.caption(C('Projets'), 'Un carnet d’heures',
          'La boulangerie achète ses heures par 20 : chaque recharge s’ajoute au carnet, et la jauge montre ce qui reste, puis le dépassement.', ROLE, 6500);
      });

      await h.scene('suivi client', async () => {
        await h.nav('Clients');
        // La ligne commence par l'initiale de l'avatar.
        await h.clickNear(/Boulangerie Martin/, /^Afficher le menu$/, 1000);
        await h.menuItem('Suivi de budget', 2500);
        await h.click(/^Partager le suivi$/, 1500);
        await h.click(/^Détail des entrées de la période/, 900);
        await h.caption(C('Clients'), 'Partager le suivi avec la boulangerie',
          'Un lien sans compte, avec ou sans le détail des entrées et les montants. Il peut aussi partir par email chaque semaine ou chaque mois.', ROLE, 6500);
        await h.clickLast(/^Enregistrer$/, 2500);
        const token = psql(`select r.public_token from clockifai_private.saved_reports r
          join auth.users u on u.id = r.created_by
          where u.email = 'alex@demo.clockifai.fr' and r.kind = 'budget' and r.deleted_at is null
          order by r.created_at desc limit 1`);
        await h.page.goto(`${PUBLIC_URL}/api/reports/public/${token}`);
        await h.wait(1500);
        await h.caption(C('Lien du client'), 'Ce que voit la boulangerie',
          'Son carnet : heures achetées, consommées, le solde et ses recharges ; ses tickets, leur estimation et le temps passé. Un seul total pour Alex et Claude, sans nom de personne ni temps non facturable.', ROLE, 8500);
        await h.scroll(640, 500, 4, 240, 600);
        await h.caption(C('Lien du client'), 'Le détail, en option',
          'Les entrées facturables de la période, avec leur description ; « Télécharger le PDF » donne la même page à imprimer.', ROLE, 6500);
      });
    });

    const end = await record(browser, {}, async (page, clock) => {
      const h = helpers(page, failures, clock);
      await page.setContent('<html><body style="margin:0;background:#0f172a"></body></html>');
      await page.evaluate(() => window.__demo.ensure());
      await h.card('Alex et son agent Claude', 'Ce qu’il faut retenir', [
        'Un jeton par ordinateur : Paramètres › Intégrations › Claude Code',
        'Chaque session de Claude Code devient du temps de son agent',
        'Claude nomme ses tâches ; le dépôt donne le projet',
        'Chaque tâche a sa clé et sa fiche : Claude la reprend par sa clé',
        'Rien de vos messages ni de votre code ne part vers Clockifai',
        'Le temps de l’agent se contrôle, se corrige et se facture',
        'Son usage de l’IA : tokens et coût estimé de chaque entrée',
        'Forfait mensuel, carnet d’heures, et un lien de suivi pour chaque client',
      ], 9000);
    });

    return [{ webm: desktop }, { webm: end }];
  } finally {
    clearInterval(heartbeat);
    srv.kill();
  }
}
