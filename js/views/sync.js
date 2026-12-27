// Abgleich mit der iPhone-App: einrichten, Zustand zeigen, trennen
import { sync } from '../store.js';
import { $, sheet, ask, toast, copyText } from '../ui.js';
import { icon } from '../icons.js';
import { haptic } from '../sound.js';
import { isToken, TOKEN_URL, SYNC_TEXT } from '../sync.js';
import { dayStr, rich } from '../util.js';
import { tr, shortDate } from '../i18n.js';

/** Auf claude.ai sind Verbindungen zu anderen Seiten gesperrt: Dort gibt es den Abgleich nicht */
export const canSync = () => !window.claude && window.top === window;

export function syncSheet() {
  const dlg = sheet(
    `<div class="sheettitle"><h2>${tr('Abgleich einrichten')}</h2><button class="closex press" data-a="close" aria-label="${tr('Schließen')}">${icon('x')}</button></div>
     <p style="color:var(--ink2)">${tr('Dein Lernstand liegt dann in deinem eigenen GitHub-Konto. Beide Apps holen ihn sich dort.')}</p>
     <ol class="steps">
       <li>${rich(tr('Erstelle bei GitHub einen Schlüssel. Er darf nur **„gist“** – das ist schon angekreuzt. Wähle bei „Expiration“ **„No expiration“** und tippe unten auf „Generate token“.'))}
         <a class="ghost" style="text-decoration:none" href="${TOKEN_URL}" target="_blank" rel="noopener noreferrer">${icon('open')}${tr('Schlüssel bei GitHub erstellen')}</a></li>
       <li>${tr('Kopiere den Schlüssel (er beginnt mit „ghp_“) und füge ihn hier ein.')}
         <textarea style="height:64px" aria-label="${tr('Schlüssel von GitHub')}" placeholder="ghp_…" autocapitalize="off" autocorrect="off" autocomplete="off" spellcheck="false"></textarea></li>
       <li>${tr('Trage denselben Schlüssel in der iPhone-App unter Profil → Abgleich ein.')}</li>
     </ol>
     <p class="err" role="alert" hidden></p>
     <button class="btn" data-a="connect" disabled>${tr('Verbinden')}</button>
     <p class="small">${tr('Der Schlüssel bleibt auf diesem Gerät. Der Lernstand liegt als nicht gelistete Datei bei GitHub: Man findet sie nicht über die Suche, aber wer den genauen Link hat, könnte sie lesen. Sie enthält nur deinen Lernfortschritt.')}</p>`,
    {
      label: tr('Abgleich einrichten'),
      async onClick(a, d, b) {
        if (a !== 'connect') return;
        const err = $('.err', d);
        const token = $('textarea', d).value.trim();
        err.hidden = true;
        if (!isToken(token)) {
          err.textContent = tr('Das sieht nicht wie ein Schlüssel von GitHub aus. Er beginnt mit „ghp_“.');
          err.hidden = false;
          return;
        }
        b.disabled = true;
        b.textContent = tr('Verbinde …');
        try {
          const st = await sync.connect(token);
          haptic.success();
          d.shut();
          toast(st === 'offline' ? tr('Gespeichert – abgeglichen wird, sobald du online bist') : tr('Abgleich ist eingerichtet'));
        } catch (e) {
          err.textContent = tr(SYNC_TEXT[e.code] || SYNC_TEXT.error);
          err.hidden = false;
          b.disabled = false;
          b.textContent = tr('Verbinden');
        }
      },
    },
  );
  $('textarea', dlg).addEventListener('input', (e) => ($('[data-a=connect]', dlg).disabled = !e.target.value.trim()));
}

function when(ms) {
  if (!ms) return tr('noch nie');
  const d = new Date(ms);
  const time = `${d.getHours()}:${String(d.getMinutes()).padStart(2, '0')}`;
  const day = dayStr(d);
  return day === dayStr() ? tr('heute, %a Uhr', time) : tr('am %a, %b Uhr', shortDate(day), time);
}

/** Inhalt des Kastens im Profil */
export function syncBox() {
  if (!sync.connected) {
    return `<div class="info"><span class="o">${icon('sync')}</span><div><p>${tr('Lerne in der iPhone-App und hier mit demselben Lernstand. Einmal einrichten, danach läuft es von selbst.')}</p></div></div>
      <button class="ghost" data-a="sync-setup">${icon('key')}${tr('Abgleich einrichten')}</button>`;
  }
  const bad = tr(SYNC_TEXT[sync.status]);
  const state = sync.status === 'busy' ? ['busy', 'sync', tr('Wird abgeglichen …')] : bad ? ['warn', 'warn', bad] : ['', 'done', tr('Abgeglichen %a', when(sync.at))];
  return `<div class="pbox"><p class="state ${state[0]}" role="status">${icon(state[1])}<span>${state[2]}</span></p>
      <p class="small" style="margin-top:8px">${tr('Dein Lernstand gleicht sich nach jeder Lektion und beim Öffnen der App ab.')}</p></div>
    <div class="row2"><button class="ghost" data-a="sync-now">${icon('refresh')}${tr('Jetzt abgleichen')}</button><button class="ghost" data-a="sync-key">${icon('copy')}${tr('Schlüssel kopieren')}</button></div>
    ${sync.status === 'auth' || sync.status === 'scope' ? `<button class="ghost" data-a="sync-setup">${icon('key')}${tr('Neuen Schlüssel eintragen')}</button>` : ''}
    <button class="ghost danger" data-a="sync-off">${tr('Abgleich trennen')}</button>`;
}

export async function syncAction(a) {
  if (a === 'sync-setup') syncSheet();
  else if (a === 'sync-now') sync.run();
  else if (a === 'sync-key') toast((await copyText(sync.token)) ? tr('Schlüssel kopiert – füge ihn in der iPhone-App ein') : tr('Kopieren hat nicht geklappt'), { warn: false });
  else if (a === 'sync-off') {
    const yes = await ask({ title: tr('Abgleich trennen?'), text: tr('Dein Fortschritt bleibt auf diesem Gerät. Er wird nur nicht mehr mit der iPhone-App abgeglichen.'), ok: tr('Trennen'), destructive: true });
    if (yes) sync.disconnect();
  }
}
