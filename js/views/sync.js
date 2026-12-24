// Abgleich mit der iPhone-App: einrichten, Zustand zeigen, trennen
import { sync } from '../store.js';
import { $, sheet, ask, toast, copyText } from '../ui.js';
import { icon } from '../icons.js';
import { haptic } from '../sound.js';
import { isToken, TOKEN_URL, SYNC_TEXT } from '../sync.js';
import { shortDate, dayStr } from '../util.js';

/** Auf claude.ai sind Verbindungen zu anderen Seiten gesperrt: Dort gibt es den Abgleich nicht */
export const canSync = () => !window.claude && window.top === window;

export function syncSheet() {
  const dlg = sheet(
    `<div class="sheettitle"><h2>Abgleich einrichten</h2><button class="closex press" data-a="close" aria-label="Schließen">${icon('x')}</button></div>
     <p style="color:var(--ink2)">Dein Lernstand liegt dann in deinem eigenen GitHub-Konto. Beide Apps holen ihn sich dort.</p>
     <ol class="steps">
       <li>Erstelle bei GitHub einen Schlüssel. Er darf nur <b>„gist“</b> – das ist schon angekreuzt. Wähle bei „Expiration“ <b>„No expiration“</b> und tippe unten auf „Generate token“.
         <a class="ghost" style="text-decoration:none" href="${TOKEN_URL}" target="_blank" rel="noopener noreferrer">${icon('open')}Schlüssel bei GitHub erstellen</a></li>
       <li>Kopiere den Schlüssel (er beginnt mit „ghp_“) und füge ihn hier ein.
         <textarea style="height:64px" aria-label="Schlüssel von GitHub" placeholder="ghp_…" autocapitalize="off" autocorrect="off" autocomplete="off" spellcheck="false"></textarea></li>
       <li>Trage denselben Schlüssel in der iPhone-App unter Profil → Abgleich ein.</li>
     </ol>
     <p class="err" role="alert" hidden></p>
     <button class="btn" data-a="connect" disabled>Verbinden</button>
     <p class="small">Der Schlüssel bleibt auf diesem Gerät. Der Lernstand liegt als nicht gelistete Datei bei GitHub: Man findet sie nicht über die Suche, aber wer den genauen Link hat, könnte sie lesen. Sie enthält nur deinen Lernfortschritt.</p>`,
    {
      label: 'Abgleich einrichten',
      async onClick(a, d, b) {
        if (a !== 'connect') return;
        const err = $('.err', d);
        const token = $('textarea', d).value.trim();
        err.hidden = true;
        if (!isToken(token)) {
          err.textContent = 'Das sieht nicht wie ein Schlüssel von GitHub aus. Er beginnt mit „ghp_“.';
          err.hidden = false;
          return;
        }
        b.disabled = true;
        b.textContent = 'Verbinde …';
        try {
          const st = await sync.connect(token);
          haptic.success();
          d.shut();
          toast(st === 'offline' ? 'Gespeichert – abgeglichen wird, sobald du online bist' : 'Abgleich ist eingerichtet');
        } catch (e) {
          err.textContent = SYNC_TEXT[e.code] || SYNC_TEXT.error;
          err.hidden = false;
          b.disabled = false;
          b.textContent = 'Verbinden';
        }
      },
    },
  );
  $('textarea', dlg).addEventListener('input', (e) => ($('[data-a=connect]', dlg).disabled = !e.target.value.trim()));
}

function when(ms) {
  if (!ms) return 'noch nie';
  const d = new Date(ms);
  const time = `${d.getHours()}:${String(d.getMinutes()).padStart(2, '0')} Uhr`;
  const day = dayStr(d);
  return day === dayStr() ? `heute, ${time}` : `am ${shortDate(day)}, ${time}`;
}

/** Inhalt des Kastens im Profil */
export function syncBox() {
  if (!sync.connected) {
    return `<div class="info"><span class="o">${icon('sync')}</span><div><p>Lerne in der iPhone-App und hier mit demselben Lernstand. Einmal einrichten, danach läuft es von selbst.</p></div></div>
      <button class="ghost" data-a="sync-setup">${icon('key')}Abgleich einrichten</button>`;
  }
  const bad = SYNC_TEXT[sync.status];
  const state = sync.status === 'busy' ? ['busy', 'sync', 'Wird abgeglichen …'] : bad ? ['warn', 'warn', bad] : ['', 'done', `Abgeglichen ${when(sync.at)}`];
  return `<div class="pbox"><p class="state ${state[0]}" role="status">${icon(state[1])}<span>${state[2]}</span></p>
      <p class="small" style="margin-top:8px">Dein Lernstand gleicht sich nach jeder Lektion und beim Öffnen der App ab.</p></div>
    <div class="row2"><button class="ghost" data-a="sync-now">${icon('refresh')}Jetzt abgleichen</button><button class="ghost" data-a="sync-key">${icon('copy')}Schlüssel kopieren</button></div>
    ${sync.status === 'auth' || sync.status === 'scope' ? `<button class="ghost" data-a="sync-setup">${icon('key')}Neuen Schlüssel eintragen</button>` : ''}
    <button class="ghost danger" data-a="sync-off">Abgleich trennen</button>`;
}

export async function syncAction(a) {
  if (a === 'sync-setup') syncSheet();
  else if (a === 'sync-now') sync.run();
  else if (a === 'sync-key') toast((await copyText(sync.token)) ? 'Schlüssel kopiert – füge ihn in der iPhone-App ein' : 'Kopieren hat nicht geklappt', { warn: false });
  else if (a === 'sync-off') {
    const yes = await ask({ title: 'Abgleich trennen?', text: 'Dein Fortschritt bleibt auf diesem Gerät. Er wird nur nicht mehr mit der iPhone-App abgeglichen.', ok: 'Trennen', destructive: true });
    if (yes) sync.disconnect();
  }
}
