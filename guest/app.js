'use strict';
const byId = id => document.getElementById(id);
const form = byId('join'), field = byId('code'), statusLine = byId('status');
const game = byId('game'), leave = byId('leave');
let socket, retry, code, latest, visible = false, deadline = 0;

// The invitation contains only the room code. The private seat key stays in this tab.
function seatKey(value) {
  const name = 'moju-seat-' + code;
  try {
    if (value === null) sessionStorage.removeItem(name);
    else if (value) sessionStorage.setItem(name, value);
    return sessionStorage.getItem(name);
  } catch { return null; }
}
function end(message) {
  clearTimeout(retry);
  const old = socket;
  socket = null;
  if (old) old.close();
  seatKey(null);
  latest = null;
  visible = false;
  deadline = 0;
  form.hidden = false;
  leave.hidden = true;
  game.replaceChildren();
  statusLine.textContent = message;
  history.replaceState(null, '', '/');
}
function connect() {
  const key = seatKey();
  form.hidden = true;
  leave.hidden = false;
  statusLine.textContent = key ? 'Reconnexion…' : 'Connexion…';
  const ws = new WebSocket('ws://' + location.host + '/' + code + (key ? '?resume=' + encodeURIComponent(key) : ''));
  socket = ws;
  const timer = setTimeout(() => { if (socket === ws && ws.readyState < 2) ws.close(); }, 9000);
  ws.onmessage = event => {
    if (socket !== ws) return;
    clearTimeout(timer);
    deadline = 0;
    latest = JSON.parse(event.data);
    seatKey(latest.resume);
    history.replaceState(null, '', '/#' + code);
    render();
  };
  ws.onclose = event => {
    if (socket !== ws) return;
    clearTimeout(timer);
    socket = null;
    visible = false;
    game.replaceChildren();
    if (event.code === 4001) return end('Cette place a été reprise.');
    if (event.code === 1000) return end('La table est fermée.');
    if (event.code === 1008) {
      if (key) { seatKey(null); connect(); return; }
      return end('Vérifie le code. La table peut être pleine ou la partie déjà lancée.');
    }
    if (!deadline) deadline = Date.now() + 55000;
    if (seatKey() && Date.now() < deadline) {
      statusLine.textContent = 'Connexion perdue. Nouvelle tentative…';
      retry = setTimeout(connect, 1500);
    } else end('Impossible de joindre la table. Vérifie le Wi-Fi et scanne le QR code.');
  };
}
function send(action, extra = {}) {
  if (!latest || !socket || socket.readyState !== WebSocket.OPEN) return;
  socket.send(JSON.stringify({action, phase:latest.phase, turn:latest.turn, ...extra}));
}
function add(parent, kind, text, cls = '', press) {
  const el = document.createElement(kind);
  el.textContent = text;
  el.className = cls;
  if (press) el.onclick = press;
  parent.append(el);
  return el;
}
function fitWords() {
  for (const word of game.querySelectorAll('.word')) {
    word.style.fontSize = '21px';
    for (let size = 20; size >= 10 && word.scrollWidth > word.clientWidth; size--) {
      word.style.fontSize = size + 'px';
    }
  }
}
function render() {
  const s = latest;
  if (!s) return;
  const me = s.seat - 1, p = s.phase, inPair = s.pair.includes(me);
  game.replaceChildren();
  statusLine.textContent = '';
  add(game, 'div', 'JOUEUR ' + s.seat + '   •   ' + s.count + '/8 À TABLE', 'eyebrow');
  if (p === 'lobby') {
    visible = false;
    add(game, 'h2', 'Tu es à table !');
    add(game, 'p', 'En attente de la distribution…');
    add(game, 'p', 'Garde cet onglet ouvert.');
    return;
  }
  if (s.waiting) {
    add(game, 'p', 'En pause · Reconnexion de J' + s.waiting.join(', J') + ' (60 s maximum).');
    return;
  }
  add(game, 'h2', 'Manche ' + s.round + ' / 4');
  if (s.note) add(game,'p',s.note);
  if (p === 'end') {
    s.scores.forEach((v, i) => add(game, 'p', 'J' + (i+1) + ' · ' + v + ' pénalité(s)'));
    if (s.round === 4) {
      const winners = s.scores.flatMap((v,i)=>v === Math.min(...s.scores) ? ['J'+(i+1)] : []);
      add(game, 'h3', 'Victoire · ' + winners.join(' et '));
    }
    add(game, 'p', 'L’hôte peut relancer la partie.');
    return;
  }
  for (const clue of s.shown) add(game, 'h3', clue);
  if (s.shown.some(w => w.includes('· En '))) add(game, 'p', 'La réponse commence par la lettre indiquée.');
  const playable = (p === 'open' && !s.blocked.includes(me)) || (p === 'reply' && !inPair);
  const hints = {
    open:playable ? 'Touche un mot et annonce-le.' : 'Laisse un autre joueur engager.',
    reply:playable ? 'Vite, touche un mot à relier !' : 'Qui va compléter ?',
    red:'Rouge × · Parie sur deux réponses différentes avant le décompte.',
    yellow:'1, 2, 3… Répondez ensemble ! Jaune = joue en disant le même mot.',
    judge:'L’hôte valide les réponses.'
  };
  add(game, 'p', hints[p]);
  for (const [i, sign] of Object.entries(s.bets)) add(game,'div','J'+(+i+1)+(sign==='+'?' · Jaune =':' · Rouge ×'));
  if (p==='reply' && inPair) add(game,'button','Personne ne complète','secondary',()=>send('pass'));
  if (p==='red') add(game,'button','Lancer le décompte oral','',()=>send('count'));
  if (visible) {
    const hand = add(game,'div','','hand');
    for (const card of s.hand) {
      const slot = add(hand,'div','','slot');
      const sign = /^[+-]/.test(card) ? card[0] : '';
      const tile = add(slot,'div','','card ' + (sign==='+'?'yellow':sign==='-'?'red':''));
      card.slice(sign.length).split('/').forEach((word,side)=>{
        add(tile,playable?'button':'div',word,'word',playable?()=>send('play',{card,side}):null);
      });
      if (sign) add(tile,'span',sign==='+'?'=':'×','mark');
      if (!inPair && !s.bets[me] && ((p==='red' && sign==='-') || (p==='yellow' && sign==='+'))) {
        add(slot,'button',sign==='+'?'= Aussi !':'× Raté !','bet',()=>send('bet',{card}));
      }
    }
    fitWords();
  }
  add(game,'button',visible?'Masquer ma main':'Voir ma main ('+s.hand.length+')',visible?'secondary':'',()=>{
    visible = !visible;
    render();
  });
}

form.onsubmit = event => {
  event.preventDefault();
  code = field.value.trim();
  if (/^\d{6}$/.test(code)) connect();
};
leave.onclick = () => {
  if (latest && latest.phase !== 'lobby' && !confirm('Quitter interrompt la partie pour toute la table. Continuer ?')) return;
  send('leave');
  end('Tu as quitté la table.');
};
document.addEventListener('visibilitychange',()=>{
  if (document.hidden && visible) { visible = false; render(); }
});
window.addEventListener('resize', fitWords);
document.fonts.ready.then(fitWords);
const invite = location.hash.slice(1);
if (/^\d{6}$/.test(invite)) { code = field.value = invite; connect(); }
