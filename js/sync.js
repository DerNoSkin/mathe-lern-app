// Abgleich zwischen Web-App und iPhone-App über ein privates Dokument („geheimer Gist“) im GitHub-Konto des Nutzers.
// Beide Apps lesen und schreiben dieselbe Datei; dieselben Regeln stehen in ios/KopfkapitalCore (Sync.swift).
//
// Inhalt der Datei: { app, v, acks: { Gerät: Nummer }, state }
// Jedes Gerät merkt sich den Stand nach seinem letzten Abgleich (base). Steht in acks noch die eigene letzte Nummer,
// ist base im fremden Stand enthalten, und nur das seitdem Gelernte wird dazugezählt (mergeSync). Sonst gilt der
// höhere Wert. Kommt nach dem Schreiben keine Antwort an, zeigt acks beim nächsten Mal, ob es geklappt hat.
import { mergeSync, fromJSON, toJSON, compact, normalize } from './state.js';
import { T } from './i18n.js';

export const FILE = 'kopfkapital.json';
export const TOKEN_URL = 'https://github.com/settings/tokens/new?scopes=gist&description=Kopfkapital';
const API = 'https://api.github.com/gists';
const KEY = 'kopfkapital.abgleich';

/** Sieht der Text wie ein GitHub-Schlüssel aus? */
export const isToken = (t) => /^(ghp_|github_pat_|gho_)[A-Za-z0-9_]{20,}$/.test(String(t || '').trim());

/** Gemeinsam sind Fortschritt und Tagesziel. Töne, Vibration und Erinnerung stellt jedes Gerät für sich ein. */
const own = (state, local) => ({ ...state, settings: { ...local.settings, goal: state.settings.goal } });

/** Ein Abgleich: fremde Datei + eigener Stand → neuer Stand, neue Datei (null: nichts zu schreiben) */
export function plan(local, file, rec, nextId) {
  const remote = file ? normalize(file.state) : null;
  const seen = file?.acks?.[rec.device];
  let { ack, base } = rec;
  if (rec.push && seen === rec.push.id) ({ id: ack, state: base } = rec.push);
  const common = remote && ack && seen === ack && base ? normalize(base) : null;
  const state = remote ? own(mergeSync(local, remote, common), local) : local;
  if (remote && ack && seen === ack && toJSON(state) === toJSON(own(remote, local))) return { state, file: null, rec: { ...rec, ack, base: compact(state), push: null } };
  const out = { app: 'kopfkapital', v: 1, acks: { ...file?.acks, [rec.device]: nextId }, state: compact(state) };
  return { state, file: out, rec: { ...rec, ack, base, push: { id: nextId, state: compact(state) } } };
}

export class SyncError extends Error {
  constructor(code) {
    super(code);
    this.code = code; // offline | auth | scope | busy | broken | error
  }
}

export const SYNC_TEXT = {
  offline: T('Gerade keine Verbindung. Sobald du wieder online bist, geht es weiter.'),
  auth: T('GitHub nimmt den Schlüssel nicht mehr an. Erstelle einen neuen und füge ihn hier ein.'),
  scope: T('Dem Schlüssel fehlt das Recht „gist“. Erstelle ihn über den Knopf oben neu.'),
  busy: T('GitHub macht gerade eine Pause. In ein paar Minuten geht es von selbst weiter.'),
  broken: T('Die gemeinsame Datei ist beschädigt. Lösche sie auf gist.github.com, dann wird sie neu angelegt.'),
  error: T('Der Abgleich hat nicht geklappt. Er wird später noch einmal versucht.'),
};

const randomId = () => Math.random().toString(36).slice(2, 10) + Date.now().toString(36);

export class Sync {
  /** get(): eigener Stand · apply(state): zusammengeführten Stand übernehmen · onChange(): Anzeige auffrischen */
  constructor({ get, apply, onChange = () => {}, fetch = (...a) => globalThis.fetch(...a), storage = globalThis.localStorage }) {
    Object.assign(this, { get, apply, onChange, fetch, storage });
    this.status = 'idle'; // idle | busy | ok | Fehlercode
    this.timer = 0;
    this.running = null;
    this.again = false;
    try {
      this.rec = JSON.parse(storage.getItem(KEY)) || null;
    } catch {
      this.rec = null;
    }
  }

  get connected() {
    return !!this.rec?.token;
  }
  get token() {
    return this.rec?.token || '';
  }
  /** Zeitpunkt des letzten gelungenen Abgleichs */
  get at() {
    return this.rec?.at || 0;
  }

  #save(rec) {
    this.rec = rec;
    try {
      if (rec) this.storage.setItem(KEY, JSON.stringify(rec));
      else this.storage.removeItem(KEY);
    } catch {
      /* Speicher voll oder gesperrt: Abgleich läuft bis zum Schließen weiter */
    }
  }

  #set(status) {
    this.status = status;
    this.onChange();
  }

  async #call(path, { method = 'GET', body } = {}) {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 20000);
    let res;
    try {
      res = await this.fetch(API + path, {
        method,
        cache: 'no-store', // GitHub erlaubt sonst eine Minute alte Antworten
        headers: { Accept: 'application/vnd.github+json', Authorization: `Bearer ${this.token}` },
        body: body && JSON.stringify(body),
        signal: ctl.signal,
      });
      if (res.ok) return await res.json();
    } catch {
      throw new SyncError('offline');
    } finally {
      clearTimeout(timer);
    }
    if (res.status === 404) return null;
    if (res.status === 401) throw new SyncError('auth');
    if (res.status === 429 || res.headers.get('x-ratelimit-remaining') === '0' || res.headers.get('retry-after')) throw new SyncError('busy');
    throw new SyncError(res.status === 403 ? 'scope' : 'error');
  }

  /** Gemeinsame Datei suchen; die älteste zählt, falls zwei Geräte gleichzeitig eine angelegt haben */
  async #find() {
    const hits = [];
    for (let page = 1; page <= 10; page++) {
      const list = (await this.#call(`?per_page=100&page=${page}`)) || [];
      hits.push(...list.filter((g) => g.files?.[FILE]));
      if (list.length < 100) break;
    }
    return hits.sort((a, b) => (a.created_at < b.created_at ? -1 : 1))[0]?.id || null;
  }

  async #read(id) {
    const g = await this.#call('/' + id);
    const f = g?.files?.[FILE];
    if (!f) return undefined;
    try {
      const o = JSON.parse(f.content);
      if (o.app !== 'kopfkapital' || !fromJSON(JSON.stringify(o.state))) throw 0;
      return o;
    } catch {
      throw new SyncError('broken');
    }
  }

  async #cycle() {
    let file = this.rec.gist ? await this.#read(this.rec.gist) : undefined;
    if (file === undefined) {
      // Noch nie verbunden oder die Datei wurde gelöscht
      const id = await this.#find();
      this.#save({ ...this.rec, gist: id });
      file = id ? await this.#read(id) : undefined;
    }
    // Ab hier bis apply ohne Warten: Der Stand kann sich nicht dazwischen ändern
    const local = this.get();
    const p = plan(local, file, this.rec, randomId());
    // Erst merken, dann übernehmen: Bricht es dazwischen ab, wird beim nächsten Mal neu gerechnet statt doppelt gezählt
    this.#save(p.rec);
    if (toJSON(p.state) !== toJSON(local)) this.apply(p.state);
    if (p.file) {
      const files = { [FILE]: { content: JSON.stringify(p.file) } };
      const g = file
        ? await this.#call('/' + this.rec.gist, { method: 'PATCH', body: { files } })
        : await this.#call('', { method: 'POST', body: { description: 'Kopfkapital: Lernstand für den Abgleich', public: false, files } });
      // Ohne das Recht „gist“ antwortet GitHub mit „nicht gefunden“
      if (!g) throw new SyncError('scope');
      this.#save({ ...this.rec, gist: g.id, ack: p.rec.push.id, base: p.rec.push.state, push: null });
    }
    this.#save({ ...this.rec, at: Date.now() });
  }

  /** Jetzt abgleichen. Läuft schon einer, folgt danach noch einer. Fehler stehen in status. */
  run() {
    clearTimeout(this.timer);
    this.timer = 0;
    if (!this.connected) return Promise.resolve();
    if (this.running) {
      this.again = true;
      return this.running;
    }
    this.running = (async () => {
      const token = this.token;
      this.#set('busy');
      let status = 'ok';
      try {
        do {
          this.again = false;
          await this.#cycle();
        } while (this.again);
      } catch (e) {
        status = e instanceof SyncError ? e.code : 'error';
      }
      this.running = null;
      // Inzwischen getrennt? Dann gibt es nichts mehr anzuzeigen
      this.#set(this.token === token ? status : 'idle');
    })();
    return this.running;
  }

  /** Nach einer Änderung: kurz warten, ob noch etwas kommt */
  soon(ms = 1500) {
    if (!this.connected) return;
    clearTimeout(this.timer);
    this.timer = setTimeout(() => this.run(), ms);
  }

  /** Die App geht in den Hintergrund: nicht mehr warten */
  flush() {
    if (this.timer) this.run();
  }

  /** Schlüssel eintragen und gleich abgleichen. Fehler: SyncError (ohne Verbindung bleibt der Schlüssel eingetragen) */
  async connect(token) {
    await this.running;
    const old = this.rec;
    this.#save({ token: token.trim(), device: old?.device || randomId(), gist: null, ack: null, base: null, push: null, at: 0 });
    await this.run();
    if (this.status === 'ok' || this.status === 'offline') return this.status;
    const code = this.status;
    this.#save(old);
    this.#set(old ? code : 'idle');
    throw new SyncError(code);
  }

  /** Dieses Gerät trennen (Fortschritt und gemeinsame Datei bleiben) */
  disconnect() {
    clearTimeout(this.timer);
    this.#save(null);
    this.#set('idle');
  }
}
