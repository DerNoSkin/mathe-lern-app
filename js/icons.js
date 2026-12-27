// Eigene SVG-Symbole (den SF-Symbolen der iPhone-App nachempfunden), Maskottchen „Taler“ und Goldmünze.

import { extra } from './i18n.js';

const F = 'fill="currentColor" stroke="none"';
const E = F + ' fill-rule="evenodd"';
// Aussparung in gefüllten Symbolen: Farbe des Untergrunds (--cut)
const CUT = 'stroke="var(--cut,var(--bg))"';
const DISC = `<circle cx="12" cy="12" r="10" ${F}/>`;
const BOOK = 'M11.1 6.3C9.2 4.9 6.6 4.2 3.5 4.4a1.1 1.1 0 0 0-1 1.1v12a1.1 1.1 0 0 0 1.2 1.1c2.8-.2 5.3.4 7.4 1.8zM12.9 6.3c1.9-1.4 4.5-2.1 7.6-1.9a1.1 1.1 0 0 1 1 1.1v12a1.1 1.1 0 0 1-1.2 1.1c-2.8-.2-5.3.4-7.4 1.8z';

const P = {
  check: '<path d="M5 12.8l4.7 4.7L19 7"/>',
  x: '<path d="M6 6l12 12M18 6L6 18"/>',
  left: '<path d="M15 4.5L7.5 12l7.5 7.5"/>',
  right: '<path d="M9 4.5l7.5 7.5L9 19.5"/>',
  down: '<path d="M4.5 8.5L12 16l7.5-7.5"/>',
  up: '<path d="M12 20V5M5.5 11L12 4.5l6.5 6.5"/>',
  fall: '<path d="M12 4v15M5.5 13l6.5 6.5 6.5-6.5"/>',
  equal: '<path d="M5 9h14M5 15h14"/>',
  arrow: '<path d="M4 12h15M13 5.5l6.5 6.5-6.5 6.5"/>',
  lock: `<path ${E} d="M6.9 10V7.6a5.1 5.1 0 0 1 10.2 0V10h.5a2 2 0 0 1 2 2v7.4a2 2 0 0 1-2 2H6.4a2 2 0 0 1-2-2V12a2 2 0 0 1 2-2zm2.3 0h5.6V7.6a2.8 2.8 0 0 0-5.6 0z"/>`,
  vault: `<path ${E} d="M12 1.6l8.4 3.1v6.4c0 5-3.4 9.2-8.4 11.3-5-2.1-8.4-6.3-8.4-11.3V4.7zM8.4 11.2v4.6a.8.8 0 0 0 .8.8h5.6a.8.8 0 0 0 .8-.8v-4.6a.8.8 0 0 0-.7-.8V9.3a2.9 2.9 0 0 0-5.8 0v1.1a.8.8 0 0 0-.7.8zM10.5 9.3a1.5 1.5 0 0 1 3 0v1.1h-3z"/>`,
  book: `<path ${F} d="${BOOK}"/>`,
  lessons: `<path ${E} d="M6.6 1.8h11.6a1.6 1.6 0 0 1 1.6 1.6v12.4a1 1 0 0 1-1 1H7.2a1.5 1.5 0 0 0 0 3h11.6a1.1 1.1 0 0 1 0 2.2H7a3.3 3.3 0 0 1-3.3-3.3V4.7a2.9 2.9 0 0 1 2.9-2.9zM8.6 5.6v1.8h7V5.6z"/>`,
  bolt: `<path ${F} d="M13.7 1.7L4.6 13.2a.7.7 0 0 0 .6 1.1h5.6l-1.6 7.3c-.2.8.8 1.3 1.3.6l9-11.6a.7.7 0 0 0-.6-1.1h-5.6l1.7-7.2c.2-.8-.8-1.3-1.3-.6z"/>`,
  star: `<path ${F} d="M12 2.2l2.9 6.1 6.7.9c.6.1.9.8.4 1.3l-4.9 4.6 1.2 6.6c.1.6-.5 1.1-1.1.8L12 19.3l-5.2 3.2c-.6.3-1.2-.2-1.1-.8l1.2-6.6L2 10.5c-.5-.5-.2-1.2.4-1.3l6.7-.9z"/>`,
  trophy: `<path ${E} d="M6.6 2.6h10.8c.5 0 .9.4.9.9v.6h2.6c.6 0 1 .4 1 1 0 3.3-1.8 5.5-4.7 5.9a5.4 5.4 0 0 1-4 3.1v3.6h2.3c.9 0 1.6.7 1.6 1.6v1.1a.9.9 0 0 1-.9.9H7.8a.9.9 0 0 1-.9-.9v-1.1c0-.9.7-1.6 1.6-1.6h2.3v-3.6a5.4 5.4 0 0 1-4-3.1c-2.9-.4-4.7-2.6-4.7-5.9 0-.6.4-1 1-1h2.6v-.6c0-.5.4-.9.9-.9zM4.1 6c.2 1.4.8 2.3 1.8 2.8a13 13 0 0 1-.2-2.8zm15.8 0h-1.6c0 1 0 2-.2 2.8 1-.5 1.6-1.4 1.8-2.8z"/>`,
  crown: `<path ${F} d="M2.6 6.6c0-.8.9-1.2 1.5-.7l4 3.6 3.1-5.9a.9.9 0 0 1 1.6 0l3.1 5.9 4-3.6c.6-.5 1.5-.1 1.5.7l-1.7 9.6H4.3zM4.6 17.9h14.8v1.7a1.2 1.2 0 0 1-1.2 1.2H5.8a1.2 1.2 0 0 1-1.2-1.2z"/>`,
  flag: `<path ${F} d="M4.2 2.4c.6 0 1 .5 1 1 1.5-.7 3.1-1 4.8-.6 2.1.5 3.5 1.7 5.7 1.7 1.4 0 2.5-.3 3.5-.8.5-.2 1.1.1 1.1.7v9c0 .4-.2.7-.6.9-1.1.5-2.5.9-4 .9-2.4 0-3.9-1.2-5.9-1.7-1.6-.4-3.1-.1-4.6.5v6.6a1 1 0 0 1-2 0V3.4c0-.5.4-1 1-1z"/>`,
  finish: '<path d="M5 21.5V3.5M5 4.5h14.5v10H5"/><path ' + F + ' d="M5 4.5h4.8v3.3H5zM14.6 4.5h4.9v3.3h-4.9zM9.8 7.8h4.8v3.4H9.8zM5 11.2h4.8v3.3H5zM14.6 11.2h4.9v3.3h-4.9z"/>',
  flame: `<path ${E} d="M12.9 1.5c.5 3.3 2.9 4.9 4.6 7.4 1.3 1.9 1.9 3.7 1.9 5.7 0 4.5-3.2 7.8-7.5 7.8s-7.4-3.1-7.4-7.3c0-2.6 1.2-4.5 2.7-5.9.5-.4 1.1-.2 1.2.4.1 1 .4 1.7.9 2.1-.5-3.7.1-7.7 2.4-10.5.4-.5 1.1-.3 1.2.3zM12 20c1.9 0 3.2-1.3 3.2-3.1 0-1.9-1.4-3.2-2.7-4.7-.3-.3-.7-.2-.8.2-.4 1.7-2.8 2.5-2.8 4.7 0 1.7 1.3 2.9 3.1 2.9z"/>`,
  target: `<circle cx="12" cy="12" r="9.3"/><circle cx="12" cy="12" r="5.2"/><circle cx="12" cy="12" r="1.9" ${F}/>`,
  dumbbell: `<g ${F}><rect x="1.2" y="8.3" width="2.5" height="7.4" rx="1.1"/><rect x="4.7" y="5.6" width="3.4" height="12.8" rx="1.3"/><rect x="9" y="10.7" width="6" height="2.6" rx=".5"/><rect x="15.9" y="5.6" width="3.4" height="12.8" rx="1.3"/><rect x="20.3" y="8.3" width="2.5" height="7.4" rx="1.1"/></g>`,
  map: `<path ${F} d="M8.1 3.3L3 5.3a1.1 1.1 0 0 0-.7 1v13.2c0 .6.6 1 1.1.8l4.7-1.8zM9.5 3.3l5 2.2v15.2l-5-2.2zM15.9 5.5l4.7-1.8c.5-.2 1.1.2 1.1.8v13.2c0 .4-.3.8-.7 1l-5.1 2z"/>`,
  user: `<path ${F} d="M12 11.6a4.7 4.7 0 1 0 0-9.4 4.7 4.7 0 0 0 0 9.4zM3.4 19.7c0-3.7 3.8-6.5 8.6-6.5s8.6 2.8 8.6 6.5c0 1.1-.7 1.8-1.9 1.8H5.3c-1.2 0-1.9-.7-1.9-1.8z"/>`,
  bars: `<g ${F}><rect x="1.8" y="12.5" width="5.7" height="8.7" rx="1.6"/><rect x="9.15" y="8" width="5.7" height="13.2" rx="1.6"/><rect x="16.5" y="2.8" width="5.7" height="18.4" rx="1.6"/></g>`,
  bulb: `<path ${F} d="M12 1.8a7.2 7.2 0 0 0-4.3 13c.7.5 1.1 1.2 1.1 2v.3h6.4v-.3c0-.8.4-1.5 1.1-2A7.2 7.2 0 0 0 12 1.8zM9 18.4h6v.8a3 3 0 0 1-6 0z"/>`,
  copy: '<rect x="8.5" y="8.5" width="12" height="13" rx="2.2"/><path d="M15.5 5.5V4.7a2.2 2.2 0 0 0-2.2-2.2H5.7a2.2 2.2 0 0 0-2.2 2.2v8.6a2.2 2.2 0 0 0 2.2 2.2"/>',
  share: '<path d="M12 14.5V2.8M8 6.3l4-4 4 4M7.5 9.5H6A1.8 1.8 0 0 0 4.2 11.3v8.2A1.8 1.8 0 0 0 6 21.3h12a1.8 1.8 0 0 0 1.8-1.8v-8.2A1.8 1.8 0 0 0 18 9.5h-1.5"/>',
  paste: '<path d="M9 4.5H6.7A1.7 1.7 0 0 0 5 6.2v13.6a1.7 1.7 0 0 0 1.7 1.7h10.6a1.7 1.7 0 0 0 1.7-1.7V6.2a1.7 1.7 0 0 0-1.7-1.7H15"/><rect x="9" y="2.5" width="6" height="4" rx="1.2"/>',
  phone: `<path ${E} d="M8.2 1.5h7.6A2.2 2.2 0 0 1 18 3.7v16.6a2.2 2.2 0 0 1-2.2 2.2H8.2A2.2 2.2 0 0 1 6 20.3V3.7a2.2 2.2 0 0 1 2.2-2.2zm2.3 1.8a.6.6 0 0 0 0 1.2h3a.6.6 0 0 0 0-1.2z"/>`,
  globe: `<circle cx="12" cy="12" r="9.3"/><path d="M2.9 12h18.2M12 2.7c2.7 2.6 4 5.7 4 9.3s-1.3 6.7-4 9.3c-2.7-2.6-4-5.7-4-9.3s1.3-6.7 4-9.3z"/>`,
  vibe: `<path ${F} d="M9.2 3.5h5.6A1.7 1.7 0 0 1 16.5 5.2v13.6a1.7 1.7 0 0 1-1.7 1.7H9.2a1.7 1.7 0 0 1-1.7-1.7V5.2a1.7 1.7 0 0 1 1.7-1.7z"/><path d="M4.7 8.5v7M1.7 10.5v3M19.3 8.5v7M22.3 10.5v3"/>`,
  del: '<path d="M9.2 5h10A2.3 2.3 0 0 1 21.5 7.3v9.4a2.3 2.3 0 0 1-2.3 2.3h-10c-.6 0-1.2-.3-1.6-.7L2.6 12l5-6.3C8 5.3 8.6 5 9.2 5zM12 9.3l5.4 5.4M17.4 9.3L12 14.7"/>',
  clock: `${DISC}<path ${CUT} d="M12 6.5V12H8.3"/>`,
  timer: `<path ${F} d="M12 4.2a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM9.5 1.2h5v2h-5z"/><path d="M19.3 5.3l1.2 1.2"/><path ${CUT} d="M12 9v4.7"/>`,
  tasks: '<circle cx="5" cy="6" r="2.7"/><circle cx="5" cy="17.8" r="2.7"/><path d="M11.5 6H21M11.5 17.8H21"/>',
  sliders: '<path d="M3 7h8.5M18.5 7H21M3 17h2.5M12.5 17H21"/><circle cx="15" cy="7" r="3"/><circle cx="9" cy="17" r="3"/>',
  minus: '<path d="M6 12h12"/>',
  chart: '<path d="M3 20.5h18M3 3.5v17"/><path d="M6.5 16l4.3-5 3.7 3L20 7"/>',
  pie: `<path ${F} d="M10.2 4.1c.6-.1 1.1.4 1.1 1v7.1c0 .3.2.5.5.5h7.1c.6 0 1.1.5 1 1.1a9 9 0 1 1-9.7-9.7z"/><path ${F} d="M13.6 2.6c0-.6.5-1.1 1.1-1a8.9 8.9 0 0 1 7.7 7.7c.1.6-.4 1.1-1 1.1h-7a.8.8 0 0 1-.8-.8z"/>`,
  doc: `<path ${E} d="M6.3 1.5h6.2v5.7c0 1 .8 1.8 1.8 1.8h5.2v11.3a2.2 2.2 0 0 1-2.2 2.2h-11a2.2 2.2 0 0 1-2.2-2.2V3.7a2.2 2.2 0 0 1 2.2-2.2zM8 12.6v1.6h8v-1.6zm0 4v1.6h8v-1.6z"/><path ${F} d="M14 1.7l5.3 5.7h-4.7a.6.6 0 0 1-.6-.6z"/>`,
  house: `<path ${E} d="M11.1 2.6a1.4 1.4 0 0 1 1.8 0l8.8 7.7c.8.7.3 1.9-.7 1.9h-1v7.6a1.7 1.7 0 0 1-1.7 1.7H5.7A1.7 1.7 0 0 1 4 19.8v-7.6H3c-1 0-1.5-1.2-.7-1.9zM9.7 21.5v-6a.8.8 0 0 1 .8-.8h3a.8.8 0 0 1 .8.8v6z"/>`,
  coin: `${DISC}<path ${CUT} d="M15.5 8.3a4.3 4.3 0 1 0 0 7.4M6.8 10.8h5.7M6.8 13.2h5.7"/>`,
  sound: `<path ${F} d="M2.3 9v6c0 .7.5 1.2 1.2 1.2h2.7l4.7 4.1c.7.6 1.7.1 1.7-.8v-15c0-.9-1-1.4-1.7-.8L6.2 7.8H3.5c-.7 0-1.2.5-1.2 1.2z"/><path d="M16 8.8a5 5 0 0 1 0 6.4M19 5.8a9.5 9.5 0 0 1 0 12.4"/>`,
  refresh: '<path d="M20.3 12a8.3 8.3 0 1 1-2.7-6.1"/><path d="M20.7 2.7v4.8h-4.8"/>',
  undo: '<path d="M3.7 12a8.3 8.3 0 1 0 2.7-6.1"/><path d="M3.3 2.7v4.8h4.8"/>',
  sync: '<path d="M20.5 10a8.7 8.7 0 0 0-15.7-2.7M3.5 14a8.7 8.7 0 0 0 15.7 2.7"/><path d="M4.3 2.9v4.6h4.6M19.7 21.1v-4.6h-4.6"/>',
  trash: '<path d="M4 6.5h16M9 6.5V4.3A1.3 1.3 0 0 1 10.3 3h3.4A1.3 1.3 0 0 1 15 4.3v2.2M6 6.5l.9 13a1.6 1.6 0 0 0 1.6 1.5h7a1.6 1.6 0 0 0 1.6-1.5l.9-13M10 10.5l.3 6.5M14 10.5l-.3 6.5"/>',
  calendar: `<path ${E} d="M6.5 1.8a1 1 0 0 1 1 1v.7h9v-.7a1 1 0 0 1 2 0v.8a3 3 0 0 1 2.7 3v11.8a3 3 0 0 1-3 3H5.8a3 3 0 0 1-3-3V6.6a3 3 0 0 1 2.7-3v-.8a1 1 0 0 1 1-1zM4.8 9.5v8.9a1 1 0 0 0 1 1h12.4a1 1 0 0 0 1-1V9.5zm2.2 2.3h2.5v2H7zm3.8 0h2.5v2h-2.5zm3.8 0h2.5v2h-2.5zM7 15.3h2.5v2H7zm3.8 0h2.5v2h-2.5z"/>`,
  grad: `<path ${F} d="M11.1 4.3a2 2 0 0 1 1.8 0l8.8 4.4c.9.4.9 1.7 0 2.1l-8.8 4.4a2 2 0 0 1-1.8 0L2.3 10.8c-.9-.4-.9-1.7 0-2.1z"/><path ${F} d="M5.6 14.2l4.6 2.3a4 4 0 0 0 3.6 0l4.6-2.3v2.6c0 .5-.3 1-.7 1.3-1.6 1.2-3.6 1.8-5.7 1.8s-4.1-.6-5.7-1.8c-.4-.3-.7-.8-.7-1.3zM20.4 11.6l1.6-.8v5.9a.8.8 0 0 1-1.6 0z"/>`,
  shield: `<path ${F} d="M11.3 1.9c.4-.2.9-.2 1.4 0l6.9 2.7c.7.3 1.1.9 1.1 1.6v5.2c0 4.7-3 8.6-8 10.7-.4.2-.9.2-1.4 0-5-2.1-8-6-8-10.7V6.2c0-.7.4-1.3 1.1-1.6z"/>`,
  warn: `<path ${E} d="M10.4 3c.7-1.2 2.5-1.2 3.2 0l8.5 15c.7 1.3-.2 2.9-1.6 2.9h-17C2 20.9 1.1 19.3 1.8 18zM12 8a1.2 1.2 0 0 0-1.2 1.3l.3 4.3a.9.9 0 0 0 1.8 0l.3-4.3A1.2 1.2 0 0 0 12 8zm0 8a1.3 1.3 0 1 0 0 2.6 1.3 1.3 0 0 0 0-2.6z"/>`,
  done: `${DISC}<path ${CUT} d="M7.5 12.5l3.2 3.2 5.8-7"/>`,
  seal: `<path ${F} d="M12 1l2.5 2.1 3.2-.4 1.2 3 3 1.2-.4 3.2L23.6 12l-2.1 2.5.4 3.2-3 1.2-1.2 3-3.2-.4L12 23.6l-2.5-2.1-3.2.4-1.2-3-3-1.2.4-3.2L.4 12l2.1-2.5-.4-3.2 3-1.2 1.2-3 3.2.4z"/><path ${CUT} d="M7.8 12.5l3 3 5.4-6.6"/>`,
  hare: `<path ${E} d="M11.3 2.5c1.9.7 3.4 3 3.9 5.6 2.9.5 5.2 1.9 6.4 3.9.7 1.2.2 2.6-1.2 3-.8.2-1.7.3-2.4.3l1.7 3.3c.4.8-.1 1.7-1 1.7h-2.2c-.4 0-.8-.2-1-.6l-1.2-2.2h-3l.8 1.1c.5.7 0 1.7-.9 1.7H5.9c-2.5 0-4.3-1.8-4.3-4.2 0-3.7 3.3-6.7 7.7-7.5l2.2-.4C10.8 6.3 10 4.5 9.9 3.3c0-.7.7-1.1 1.4-.8zM17 10.5a1 1 0 1 0 0 2 1 1 0 0 0 0-2z"/>`,
  sparkles: `<path ${F} d="M10 4l1.9 5.1L17 11l-5.1 1.9L10 18l-1.9-5.1L3 11l5.1-1.9zM18.5 2l.9 2.6L22 5.5l-2.6.9-.9 2.6-.9-2.6-2.6-.9 2.6-.9zM18 15l.9 2.6 2.6.9-2.6.9L18 22l-.9-2.6-2.6-.9 2.6-.9z"/>`,
  bell: `<path ${F} d="M12 1.8a1.7 1.7 0 0 1 1.7 1.5 6.3 6.3 0 0 1 4.6 6.1v3.7l1.8 2.8c.5.8-.1 1.9-1.1 1.9H5c-1 0-1.6-1.1-1.1-1.9l1.8-2.8V9.4a6.3 6.3 0 0 1 4.6-6.1A1.7 1.7 0 0 1 12 1.8zM9.2 19.2h5.6a2.8 2.8 0 0 1-5.6 0z"/>`,
  scope: '<circle cx="12" cy="12" r="8"/><path d="M12 1.5v6M12 16.5v6M1.5 12h6M16.5 12h6"/>',
  key: `<path ${E} d="M15.3 2a6.7 6.7 0 0 0-6.5 8.3l-6.5 6.5a1 1 0 0 0-.3.7v3.3c0 .6.4 1 1 1h3.2c.6 0 1-.4 1-1v-1.6h1.7c.6 0 1-.4 1-1v-1.8l1.8-1.7A6.7 6.7 0 1 0 15.3 2zm1.7 3.6a1.8 1.8 0 1 1 0 3.6 1.8 1.8 0 0 1 0-3.6z"/>`,
  search: '<circle cx="10.5" cy="10.5" r="6.8"/><path d="M15.6 15.6L21 21"/>',
  open: '<path d="M10 4.5H6.3a1.8 1.8 0 0 0-1.8 1.8v11.4a1.8 1.8 0 0 0 1.8 1.8h11.4a1.8 1.8 0 0 0 1.8-1.8V14M14 3.5h6.5V10M20 4l-9 9"/>',
  install: '<rect x="3.5" y="3.5" width="17" height="17" rx="4"/><path d="M12 8v8M8 12h8"/>',
};

/** Symbol als SVG-Text (Farbe = currentColor) */
export const icon = (name, cls = '') =>
  `<svg class="ic${cls ? ' ' + cls : ''}" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">${P[name] || P.star}</svg>`;

/** Namen aus Lernpfad und Erfolgen → Symbol */
const ALIAS = { path: 'map' };
export const named = (name, cls) => icon(ALIAS[name] || name, cls);

/** Kleine Goldmünze (für XP) */
export const coin = () =>
  '<svg class="ic" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12.8" r="9.2" fill="#c98d00"/><circle cx="12" cy="11.6" r="9.2" fill="#f5b400"/><circle cx="12" cy="11.6" r="5.8" fill="none" stroke="#d99a00" stroke-width="1.6"/></svg>';

/** Rechenzeichen oder Symbol einer Fertigkeit in einem Kreis von size Punkten */
export function symbol(skill, size) {
  if (!skill.sym) return `<span class="sym" style="font-size:${size * 0.85}px">${named(skill.icon || 'star')}</span>`;
  const sym = extra('symbols')?.[skill.sym] ?? skill.sym;
  const n = [...sym].length;
  return `<span class="sym" style="font-size:${size * (n >= 3 ? 0.62 : n === 2 ? 0.8 : 1)}px">${sym.replace(/&/g, '&amp;').replace(/</g, '&lt;')}</span>`;
}

/** Runde Münze mit Symbol (Listen, Karten) */
export const badge = (skill, size = 40) => `<span class="badge" style="width:${size}px;height:${size}px" aria-hidden="true">${symbol(skill, size * 0.45)}</span>`;

// ---------- Maskottchen ----------
const INK = '#2b1d00';
const ARM = '#7a5200';
const ARMS = {
  happy: ['M26 74q-11 8-8 21M114 68q13-6 12-23', [18, 95], [126, 45]],
  cheer: ['M27 58q-13-8-10-27M113 58q13-8 10-27', [17, 31], [123, 31]],
  think: ['M26 76q-8 10-4 20M114 74q5 15-13 19', [22, 96], [101, 93]],
  sad: ['M26 78q-6 12-2 22M114 78q6 12 2 22', [24, 100], [116, 100]],
};
const line = (d, w, c = INK) => `<path d="${d}" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" fill="none"/>`;

function eyes(mood) {
  if (mood === 'cheer') return line('M50 64q6-8 12 0M78 64q6-8 12 0', 4);
  const [y, xs, gy] = mood === 'sad' ? [64, [56, 84], -2.5] : mood === 'think' ? [60, [57, 85], -4] : [62, [56, 84], -2.5];
  return `<g class="eyes" style="transform-origin:70px ${y}px">${xs
    .map((x) => `<ellipse cx="${x}" cy="${y}" rx="5.5" ry="7" fill="${INK}"/><circle cx="${x + 2}" cy="${y + gy}" r="2" fill="#fff"/>`)
    .join('')}</g>`;
}

function mouth(mood, extras) {
  if (mood === 'cheer') {
    return (
      `<path d="M56 76q14 17 28 0z" fill="${INK}"/><path d="M63 83.5q7 5 14 0q-7-4-14 0z" fill="#ff6b6b"/>` +
      (extras ? '<path d="M18 14l2 5 5 2-5 2-2 5-2-5-5-2 5-2zM124 8l1.6 4 4 1.6-4 1.6-1.6 4-1.6-4-4-1.6 4-1.6z" fill="#f5b400"/>' : '')
    );
  }
  if (mood === 'think') return line('M78 46q7-4 13 0', 3.5) + `<ellipse cx="74" cy="81" rx="4.5" ry="3.5" fill="${INK}"/>`;
  if (mood === 'sad') {
    // Brauen innen höher als außen: Andersherum sähe Taler wütend statt traurig aus
    return line('M49 55l11-5M91 55l-11-5', 3.5) + line('M59 86q11-9 22 0', 4) + (extras ? '<path d="M104 36q7 10 0 14q-7-4 0-14z" fill="#7cc7ff"/>' : '');
  }
  return line('M58 78q12 11 24 0', 4);
}

/** Taler: mood = happy | cheer | think | sad. Atmet und blinzelt nach dem Erscheinen eine Weile und steht dann still (CSS). */
export function taler(mood = 'happy', size = 96, { mini = false, still = false } = {}) {
  const box = `style="width:${size}px;height:${size}px;--blink:${(2 + Math.random() * 3).toFixed(1)}s"`;
  if (mini) {
    return `<svg class="taler" ${box} viewBox="0 0 140 140" aria-hidden="true"><circle cx="70" cy="74" r="58" fill="#c98d00"/><circle cx="70" cy="68" r="58" fill="#f5b400"/><circle cx="70" cy="68" r="46" fill="none" stroke="#e3a400" stroke-width="5"/>${eyes(mood)}${mouth(mood)}</svg>`;
  }
  const [arms, h1, h2] = ARMS[mood];
  return `<svg class="taler${still ? '' : size >= 80 ? ' alive breathes' : ' alive'}" data-mood="${mood}" ${box} viewBox="0 0 140 140" aria-hidden="true"><ellipse class="shadow" cx="70" cy="133" rx="32" ry="4.5"/><g class="hop"><g class="breath">${line(arms, 6, ARM)}<circle cx="${h1[0]}" cy="${h1[1]}" r="5.5" fill="${ARM}"/><circle cx="${h2[0]}" cy="${h2[1]}" r="5.5" fill="${ARM}"/>${line('M59 110l-3 12M81 110l3 12', 6, ARM)}<ellipse cx="53" cy="124" rx="9" ry="5" fill="${ARM}"/><ellipse cx="87" cy="124" rx="9" ry="5" fill="${ARM}"/><circle cx="70" cy="71" r="46" fill="#c98d00"/><circle cx="70" cy="66" r="46" fill="#f5b400"/><circle cx="70" cy="66" r="37" fill="none" stroke="#e3a400" stroke-width="3"/><path d="M38 46Q45.2 34.7 58 29" stroke="#fff3b0" stroke-width="5" stroke-linecap="round" fill="none" opacity=".9"/><ellipse cx="45" cy="77" rx="6" ry="3.5" fill="#ff7a45" opacity=".4"/><ellipse cx="95" cy="77" rx="6" ry="3.5" fill="#ff7a45" opacity=".4"/>${eyes(mood)}${mouth(mood, true)}</g></g></svg>`;
}
