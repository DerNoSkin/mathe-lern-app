// Eigene SVG-Icons und das Maskottchen „Taler“ (Goldmünze mit Gesicht).

const P = {
  check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  x: '<path d="M6 6l12 12M18 6L6 18"/>',
  lock: '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
  book: '<path d="M4 4.5A1.5 1.5 0 0 1 5.5 3H19v16H5.5A1.5 1.5 0 0 0 4 20.5z"/><path d="M4 20.5A1.5 1.5 0 0 0 5.5 22H19M8.5 7.5h6"/>',
  bolt: '<path d="M13 2.5L5 13.5h6.2L10.5 21.5l8-11h-6.2z" fill="currentColor"/>',
  star: '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z" fill="currentColor"/>',
  trophy: '<path d="M7 4h10v5a5 5 0 0 1-10 0z"/><path d="M7 6H4.5a2.5 2.5 0 0 0 2.7 3.4M17 6h2.5a2.5 2.5 0 0 1-2.7 3.4M12 14v3.5M8 21h8M9.5 17.5h5"/>',
  crown: '<path d="M3.5 8l4.5 4 4-6.5 4 6.5 4.5-4-1.8 10.5H5.3z"/><path d="M5.5 21h13"/>',
  flag: '<path d="M5 21V4h11l-2 4 2 4H5"/>',
  flame:
    '<path d="M12 2.5c.5 3.5 3.5 5 5 8 1.5 3 .8 7.5-2.2 9.7-.9.7-1.9 1.1-2.8 1.1-3.4 0-6-2.5-6-5.7 0-2.4 1.2-4 2.4-5.2.2 1.6.9 2.6 2 3-.6-3.8.2-7.8 1.6-10.9z" fill="currentColor" stroke-width="1.5"/>',
  target: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1.2" fill="currentColor"/>',
  dumbbell: '<path d="M6.5 6.5v11M17.5 6.5v11M3.5 9.5v5M20.5 9.5v5M6.5 12h11"/>',
  path: '<circle cx="6" cy="18" r="2.5"/><circle cx="18" cy="12" r="2.5"/><circle cx="7" cy="5.5" r="2.5"/><path d="M8.3 16.8l7.4-3.6M15.7 10.8L9.3 6.7"/>',
  user: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
  bulb: '<path d="M9 18h6M10 21h4"/><path d="M12 3a6 6 0 0 0-3.5 10.9c.6.5 1 1.2 1 2.1h5c0-.9.4-1.6 1-2.1A6 6 0 0 0 12 3z"/>',
  copy: '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V5.5A1.5 1.5 0 0 0 14.5 4h-9A1.5 1.5 0 0 0 4 5.5v9A1.5 1.5 0 0 0 5.5 16H8"/>',
  cloud: '<path d="M7 18.5h10.5a4 4 0 0 0 .6-8 6 6 0 0 0-11.6 1.6A3.3 3.3 0 0 0 7 18.5z"/>',
  phone: '<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/>',
  back: '<path d="M15 5l-7 7 7 7"/>',
  del: '<path d="M9 5.5h10.5A1.5 1.5 0 0 1 21 7v10a1.5 1.5 0 0 1-1.5 1.5H9L3 12z"/><path d="M12.5 9.5l5 5M17.5 9.5l-5 5"/>',
  right: '<path d="M9 5l7 7-7 7"/>',
  timer: '<circle cx="12" cy="13.5" r="7.5"/><path d="M12 13.5V9.5M9.5 2.5h5M12 2.5V6"/>',
  chart: '<path d="M4 20h16M5 16l4.5-5 4 3L19 7"/><path d="M15 7h4v4"/>',
  doc: '<path d="M6 3h8l5 5v13H6z"/><path d="M14 3v5h5M9.5 13h6M9.5 17h6"/>',
  house: '<path d="M4 11l8-7 8 7"/><path d="M6 9.5V20h12V9.5"/><path d="M10 20v-5h4v5"/>',
  vault:
    '<rect x="3.5" y="4.5" width="17" height="14" rx="2"/><circle cx="12" cy="11.5" r="3.5"/><path d="M12 8v1.2M12 13.8V15M8.5 11.5h1.2M14.3 11.5h1.2M6.5 18.5v2M17.5 18.5v2"/>',
  sound: '<path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z"/><path d="M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11"/>',
  refresh: '<path d="M20 12a8 8 0 1 1-2.3-5.7"/><path d="M20 4v4.5h-4.5"/>',
  trash: '<path d="M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 13h9l1-13"/>',
  calendar: '<rect x="4" y="5" width="16" height="15" rx="2"/><path d="M4 10h16M8.5 3v4M15.5 3v4"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5.5M12 7.6v.4"/>',
  sparkle: '<path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z" fill="currentColor"/>',
};

/** Icon als SVG-String (Farbe = currentColor). */
export function icon(name, cls = '') {
  return `<svg class="ic${cls ? ' ' + cls : ''}" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${P[name] || ''}</svg>`;
}

/** Kleine Goldmünze (für XP). */
export const coin = (cls = '') =>
  `<svg class="ic coin-ic${cls ? ' ' + cls : ''}" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12.8" r="9.2" fill="#c98d00"/><circle cx="12" cy="11.6" r="9.2" fill="#f5b400"/><circle cx="12" cy="11.6" r="5.8" fill="none" stroke="#d99a00" stroke-width="1.6"/></svg>`;

// ---------- Maskottchen ----------
const INK = '#2b1d00';
const ARM = '#7a5200';

const ARMS = {
  happy: ['M26 74q-11 8-8 21', 'M114 68q13-6 12-23'],
  cheer: ['M27 58q-13-8-10-27', 'M113 58q13-8 10-27'],
  think: ['M26 76q-8 10-4 20', 'M114 74q5 15-13 19'],
  sad: ['M26 78q-6 12-2 22', 'M114 78q6 12 2 22'],
};
const HANDS = {
  happy: [[18, 95], [126, 45]],
  cheer: [[17, 31], [123, 31]],
  think: [[22, 96], [101, 93]],
  sad: [[24, 100], [116, 100]],
};

function face(mood) {
  const eye = (x, y) => `<ellipse cx="${x}" cy="${y}" rx="5.5" ry="7" fill="${INK}"/><circle cx="${x + 2}" cy="${y - 2.5}" r="2" fill="#fff"/>`;
  let eyes;
  let mouth;
  let extra = '';
  if (mood === 'cheer') {
    eyes = `<path d="M50 64q6-8 12 0M78 64q6-8 12 0" stroke="${INK}" stroke-width="4" stroke-linecap="round" fill="none"/>`;
    mouth = `<path d="M56 76q14 17 28 0z" fill="${INK}"/><path d="M63 83.5q7 5 14 0q-7-4-14 0z" fill="#ff6b6b"/>`;
    extra =
      '<path d="M18 14l2 5 5 2-5 2-2 5-2-5-5-2 5-2z" fill="#f5b400"/><path d="M124 8l1.6 4 4 1.6-4 1.6-1.6 4-1.6-4-4-1.6 4-1.6z" fill="#f5b400"/>';
  } else if (mood === 'think') {
    eyes = `<ellipse cx="57" cy="60" rx="5.5" ry="7" fill="${INK}"/><circle cx="59" cy="56" r="2" fill="#fff"/><ellipse cx="85" cy="60" rx="5.5" ry="7" fill="${INK}"/><circle cx="87" cy="56" r="2" fill="#fff"/><path d="M78 46q7-4 13 0" stroke="${INK}" stroke-width="3.5" stroke-linecap="round" fill="none"/>`;
    mouth = `<ellipse cx="74" cy="81" rx="4.5" ry="3.5" fill="${INK}"/>`;
  } else if (mood === 'sad') {
    eyes = eye(56, 64) + eye(84, 64) + `<path d="M49 52l11 4M91 52l-11 4" stroke="${INK}" stroke-width="3.5" stroke-linecap="round"/>`;
    mouth = `<path d="M59 86q11-9 22 0" stroke="${INK}" stroke-width="4" stroke-linecap="round" fill="none"/>`;
    extra = '<path d="M104 36q7 10 0 14q-7-4 0-14z" fill="#7cc7ff"/>';
  } else {
    eyes = eye(56, 62) + eye(84, 62);
    mouth = `<path d="M58 78q12 11 24 0" stroke="${INK}" stroke-width="4" stroke-linecap="round" fill="none"/>`;
  }
  return { eyes, mouth, extra };
}

/** Taler: mood = happy | cheer | think | sad ; size-Klasse = mini | sm | md | lg | xl */
export function taler(mood = 'happy', size = 'md') {
  const m = ARMS[mood] ? mood : 'happy';
  const f = face(m);
  const [a1, a2] = ARMS[m];
  const [h1, h2] = HANDS[m];
  if (size === 'mini') {
    return `<svg class="taler mini" viewBox="0 0 140 140" aria-hidden="true"><circle cx="70" cy="74" r="58" fill="#c98d00"/><circle cx="70" cy="68" r="58" fill="#f5b400"/><circle cx="70" cy="68" r="46" fill="none" stroke="#e3a400" stroke-width="5"/>${f.eyes}${f.mouth}</svg>`;
  }
  return `<svg class="taler ${size} mood-${m}" viewBox="0 0 140 140" aria-hidden="true">
<ellipse cx="70" cy="133" rx="32" ry="4.5" fill="#000" opacity=".1"/>
<path d="M59 110l-3 12M81 110l3 12" stroke="${ARM}" stroke-width="6" stroke-linecap="round"/>
<ellipse cx="53" cy="124" rx="9" ry="5" fill="${ARM}"/><ellipse cx="87" cy="124" rx="9" ry="5" fill="${ARM}"/>
<path d="${a1}M${a2.slice(1)}" stroke="${ARM}" stroke-width="6" stroke-linecap="round" fill="none"/>
<circle cx="${h1[0]}" cy="${h1[1]}" r="5.5" fill="${ARM}"/><circle cx="${h2[0]}" cy="${h2[1]}" r="5.5" fill="${ARM}"/>
<circle cx="70" cy="71" r="46" fill="#c98d00"/>
<circle cx="70" cy="66" r="46" fill="#f5b400"/>
<circle cx="70" cy="66" r="37" fill="none" stroke="#e3a400" stroke-width="3"/>
<path d="M38 46a38 38 0 0 1 20-17" stroke="#fff3b0" stroke-width="5" stroke-linecap="round" fill="none" opacity=".9"/>
<ellipse cx="45" cy="77" rx="6" ry="3.5" fill="#ff7a45" opacity=".4"/><ellipse cx="95" cy="77" rx="6" ry="3.5" fill="#ff7a45" opacity=".4"/>
${f.eyes}${f.mouth}${f.extra}
</svg>`;
}
