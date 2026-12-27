// Speicher im Claude-Konto (nur wenn die Web-App als Artefakt auf claude.ai läuft: db + user).
import { fromJSON, toJSON } from './state.js';

const cloud = { ref: null, get: null, ready: false, busy: false, again: false, last: '', onStatus: null };

function cloudSet(st) {
  cloud.onStatus?.(st);
}

// Fehler, nach denen in diesem Besuch kein Speichern im Konto mehr gelingt (z. B. nur Leserecht).
const CLOUD_GONE = ['invalid_argument', 'revoked', 'not_granted', 'capability_disabled', 'capability_removed', 'transform_error'];

/** Speicher im Konto für diesen Besuch aufgeben; der Fortschritt bleibt auf dem Gerät. */
function cloudLost(e) {
  if (!CLOUD_GONE.includes(e?.code)) return false;
  cloud.ref = null;
  cloudSet('local');
  return true;
}

/**
 * Verbindet mit dem privaten Speicher des angemeldeten Nutzers (data/users/<id>/progress).
 * get(): aktueller Stand, apply(remote): fremden Stand einarbeiten, onStatus(s): Anzeige.
 */
export async function initCloud({ get, apply, onStatus }) {
  cloud.get = get;
  cloud.onStatus = onStatus;
  try {
    const c = window.claude;
    if (!c?.use) return;
    const db = await c.use('db');
    if (!db) return;
    const user = await c.use('user');
    const id = user ? await user.id() : null;
    if (!id) return;
    // Nur Leserecht (z. B. als „Betrachter“ geteilt): dann bleibt der Fortschritt auf dem Gerät.
    const may = await Promise.resolve()
      .then(() => (typeof user.can === 'function' ? user.can('data.write') : null))
      .catch(() => null);
    if (may === false) return;
    cloud.ref = db.doc('data/users/' + id + '/progress');
    cloudSet('connecting');
    const timer = setTimeout(() => {
      if (!cloud.ready) cloudSet('offline');
    }, 10000);
    cloud.ref.onSnapshot(
      (snap) => {
        if (snap.exists) {
          const body = snap.data() || {};
          try {
            const remote = fromJSON(body.json);
            if (!remote) return;
            cloud.last = body.json;
            apply(remote);
          } catch {
            /* unlesbarer Stand: ignorieren */
          }
        }
        if (!snap.metadata?.fromCache && !cloud.ready) {
          cloud.ready = true;
          clearTimeout(timer);
          cloudSet('synced');
          // Eigenen, evtl. neueren Stand nachreichen – erst nachdem der Server geantwortet hat.
          setTimeout(() => pushCloud(), 0);
        }
      },
      (e) => {
        clearTimeout(timer);
        if (!cloudLost(e)) {
          cloud.ref = null;
          cloudSet('error');
        }
      },
    );
  } catch {
    cloudSet('error');
  }
}

/** Speichert den aktuellen Stand in der Cloud – immer nur ein Schreibvorgang gleichzeitig. */
export async function pushCloud() {
  if (!cloud.ref || !cloud.ready || !cloud.get) return;
  if (cloud.busy) {
    cloud.again = true;
    return;
  }
  cloud.busy = true;
  try {
    do {
      cloud.again = false;
      const s = cloud.get();
      if (!s || !s.updatedAt) continue; // unveränderter Startzustand wird nie gespeichert
      const json = toJSON(s);
      if (json === cloud.last) continue;
      await cloud.ref.set({ v: 1, at: s.updatedAt, json });
      cloud.last = json;
    } while (cloud.again);
    cloudSet('synced');
  } catch (e) {
    if (!cloudLost(e)) cloudSet('error');
  } finally {
    cloud.busy = false;
  }
}
