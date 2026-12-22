// The planner's page, the panel, and the two games: the drill and the fingerprint.
const root = document.getElementById('app')
const side = document.getElementById('panel')
const box = document.getElementById('game')
const S = { labels: {}, data: null, busy: false }

const t = (key, ...args) => {
  let text = S.labels[key] ?? key
  for (const a of args) text = text.replace('%s', () => a)
  return text
}
const money = n => '$' + Number(n || 0).toLocaleString()
const clamp = v => Math.max(0, Math.min(1, v))

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null) continue
    if (k === 'class') el.className = v
    else if (k === 'text') el.textContent = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids) if (kid) el.append(kid)
  return el
}

function closeIcon() {
  const ns = 'http://www.w3.org/2000/svg'
  const svg = document.createElementNS(ns, 'svg')
  for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', width: 18, height: 18, fill: 'none', stroke: 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'aria-hidden': 'true' })) svg.setAttribute(k, v)
  const path = document.createElementNS(ns, 'path')
  path.setAttribute('d', 'M6 6l12 12M18 6L6 18')
  svg.append(path)
  return svg
}

async function post(name, body = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(body) })
    return (await res.json()) || {}
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}
const close = () => post('close')

/* ---------------------------------------------------------------- the planner */
function toast(text) {
  root.querySelectorAll('.toast').forEach(e => e.remove())
  const node = h('div', { class: 'toast', text: '✕ ' + text, role: 'alert' })
  root.querySelector('.win')?.append(node)
  setTimeout(() => node.remove(), 3500)
}

async function ask(name, value) {
  if (S.busy) return
  S.busy = true
  const res = await post(name, { value })
  S.busy = false
  if (root.hidden) return
  if (res.ok) { S.data = res; return draw() }
  toast(t(res.err || 'err_generic', res.arg))
}

function approach(kind) {
  const d = S.data, p = d.plan
  const chosen = p?.mine && p.approach === kind
  const stop = d.need ? t('need_level', d.need) : d.casino > 0 ? t('wait_casino', d.casino) : d.wait > 0 ? t('wait_you', d.wait) : null
  const label = chosen ? '✓ ' + t('chosen') : p ? t('change') : stop || t('choose')
  return h('section', { class: 'box' + (chosen ? ' on' : '') },
    h('div', { class: 'top' }, h('b', { text: t('approach_' + kind) }), h('div', { class: 'pay', text: money(d.prices[kind]) })),
    h('p', { text: t('about_' + kind) }),
    (!p || p.leader) && h('button', { class: chosen ? '' : 'primary', text: label, disabled: chosen || (!p && !!stop), onclick: () => ask('plan', kind) }))
}

function crew() {
  const { plan: p, max } = S.data
  return h('section', { class: 'box' },
    h('div', { class: 'top' }, h('b', { text: t('crew', p.crew.length, max) })),
    ...p.crew.map(m => h('div', { class: 'member' },
      h('span', { text: m.name }),
      m.leader && h('span', { class: 'tag', text: '★ ' + t('leader') }),
      p.leader && !m.you && h('button', { class: 'small', text: t('kick'), onclick: () => ask('kick', m.id) }))),
    p.mine
      ? h('button', { text: t(p.leader ? 'cancel_plan' : 'leave_plan'), onclick: () => ask('quit') })
      : h('button', { class: 'primary', text: S.data.wait > 0 ? t('wait_you', S.data.wait) : t('join'), disabled: S.data.wait > 0 || p.crew.length >= max, onclick: () => ask('join') }))
}

function draw() {
  const d = S.data, p = d.plan
  const body = d.busy ? [h('div', { class: 'note', text: t('busy') })]
    : p && !p.mine ? [h('div', { class: 'note', text: t('plan_other', p.name, t('approach_' + p.approach)) }), crew()]
      : [h('div', { class: 'note', text: t(p ? (p.leader ? 'intro_leader' : 'intro_member') : 'intro') }), p && crew(), approach('quiet'), approach('loud'),
        p && h('div', { class: 'muted', text: t('plan_left', p.left) })]
  root.replaceChildren(h('div', { class: 'win', role: 'dialog', 'aria-label': t('title') },
    h('header', {}, h('h1', { text: t('title') }), h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: close }, closeIcon())),
    h('div', { class: 'body' }, ...body.filter(Boolean))))
}

/* ---------------------------------------------------------------- the panel */
function panel(d) {
  side.className = ['right', 'left', 'top-left', 'top'].includes(d.position) ? d.position : 'right'
  side.replaceChildren(h('h2', { text: d.title }), h('div', { class: 'status', text: d.status }),
    ...d.rows.map(([label, value]) => h('div', { class: 'mrow' }, h('span', { text: label }), h('b', { text: value }))))
}

/* ---------------------------------------------------------------- games */
let game = null // { key(code, down), stop() }
function endGame() {
  game?.stop()
  game = null
  box.hidden = true
  box.replaceChildren()
}
const finish = done => post('gameEnd', { done })
const keys = (...list) => h('div', { class: 'keys' }, ...list.map(([k, text]) => h('span', {}, h('kbd', { text: k }), ' ' + t(text))))

function drill(cfg) {
  const bar = (name, cls) => {
    const fill = h('i', { class: cls })
    const value = h('b', { text: '0%' })
    box.append(h('div', { class: 'gauge' }, h('span', { text: t(name) }), h('div', { class: 'rail' }, fill), value))
    return v => { fill.style.width = clamp(v) * 100 + '%'; value.textContent = Math.round(clamp(v) * 100) + '%' }
  }
  box.className = 'drill'
  box.append(h('h2', { text: t('drill_title') }))
  const show = { depth: bar('drill_depth', 'teal'), press: bar('drill_press', 'plain'), heat: bar('drill_heat', 'orange') }
  const state = h('div', { class: 'state', role: 'status' })
  box.append(state, keys(['W', 'drill_more'], ['S', 'drill_less'], ['X', 'stop']))
  let depth = 0, press = 0, heat = 0, jam = 0, last = performance.now(), more = false, less = false, over = false, frame
  const step = now => {
    const dt = Math.min(0.1, (now - last) / 1000)
    last = now
    if (jam > 0) {
      jam -= dt
      press = 0
      heat = clamp(heat - cfg.cool * dt)
    } else {
      press = clamp(press + (more ? 0.9 : 0) * dt - (less ? 1.4 : 0) * dt)
      depth += press / cfg.seconds * dt
      heat = clamp(heat + (press > 0.4 ? cfg.heat * (press - 0.4) / 0.6 : -cfg.cool * (0.4 - press) / 0.4) * dt)
      if (heat >= 1) jam = cfg.jam
    }
    show.depth(depth); show.press(press); show.heat(heat)
    state.className = 'state' + (jam > 0 || heat > 0.75 ? ' bad' : '')
    state.textContent = jam > 0 ? '✕ ' + t('drill_jam', Math.ceil(jam)) : heat > 0.75 ? '! ' + t('drill_hot') : t('drill_ok')
    if (depth >= 1 && !over) { over = true; finish(true); return }
    frame = requestAnimationFrame(step)
  }
  frame = requestAnimationFrame(step)
  return {
    stop: () => cancelAnimationFrame(frame),
    key: (code, down) => {
      if (code === 'KeyW' || code === 'ArrowUp') more = down
      if (code === 'KeyS' || code === 'ArrowDown') less = down
      if (down && (code === 'KeyX' || code === 'Escape')) finish(false)
    }
  }
}

// A fingerprint is drawn from its number: ridges around a core, bent by a few waves. The same number always gives the same picture.
function print(seed) {
  let a = seed >>> 0
  const rnd = () => { a = (a + 0x6D2B79F5) >>> 0; let x = Math.imul(a ^ (a >>> 15), 1 | a); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296 }
  const W = 200, H = 260
  const cx = W * (0.32 + rnd() * 0.36), cy = H * (0.32 + rnd() * 0.36), tall = 0.6 + rnd() * 0.5, gap = 9.5 + rnd() * 4, twist = (Math.floor(rnd() * 4) - 1) * gap / 6.28319 // whole turns, so that no seam shows
  const waves = [0, 1, 2].map(() => ({ x: (rnd() - 0.5) * 0.07, y: (rnd() - 0.5) * 0.07, p: rnd() * 6.3, s: 5 + rnd() * 9 }))
  const cv = h('canvas', { width: W, height: H })
  const ctx = cv.getContext('2d'), img = ctx.createImageData(W, H)
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const dx = x - cx, dy = (y - cy) * tall
    let r = Math.hypot(dx, dy) + twist * Math.atan2(dy, dx)
    for (const w of waves) r += Math.sin(x * w.x + y * w.y + w.p) * w.s
    const edge = 1 - Math.hypot((x - W / 2) / (W / 2), (y - H / 2) / (H / 2)) ** 6
    const v = clamp((Math.sin(r / gap * 6.283) + 0.25) * 2.2) * clamp(edge * 6)
    const i = (y * W + x) * 4
    img.data[i] = 45; img.data[i + 1] = 212; img.data[i + 2] = 191; img.data[i + 3] = v * 255
  }
  ctx.putImageData(img, 0, 0)
  return cv
}
function quarter(whole, part) {
  const w = whole.width / 2, hh = whole.height / 2
  const cv = h('canvas', { width: w, height: hh })
  cv.getContext('2d').drawImage(whole, ((part - 1) % 2) * w, Math.floor((part - 1) / 2) * hh, w, hh, 0, 0, w, hh)
  return cv
}

function hack({ puzzle, tries, seconds }) {
  box.className = 'hack'
  const time = h('b', { text: '' }), left = h('b', { text: String(tries) }), state = h('div', { class: 'state', role: 'status', text: t('hack_help') })
  const picked = new Set()
  let at = 0, busy = false, over = false
  const cells = puzzle.pieces.map(p => h('div', { class: 'cell' }, quarter(print(p.seed), p.part), h('em', { text: '✓' })))
  box.append(h('h2', { text: t('hack_title') }),
    h('div', { class: 'cols' }, h('div', { class: 'whole' }, print(puzzle.target)), h('div', { class: 'grid' }, ...cells)),
    h('div', { class: 'mrow' }, h('span', { text: t('hack_time') }), time), h('div', { class: 'mrow' }, h('span', { text: t('hack_tries') }), left), state,
    keys(['W A S D', 'hack_move'], ['Space', 'hack_pick'], ['Enter', 'hack_check'], ['X', 'stop']))
  const show = () => cells.forEach((c, i) => { c.className = 'cell' + (i === at ? ' at' : '') + (picked.has(i) ? ' on' : '') })
  show()
  const end = performance.now() + seconds * 1000
  const tick = () => {
    const s = Math.max(0, Math.ceil((end - performance.now()) / 1000))
    time.textContent = s + ' s'
    if (s <= 0 && !over) { over = true; finish(false) }
  }
  tick()
  const timer = setInterval(tick, 200)
  const say = (text, bad) => { state.textContent = (bad ? '✕ ' : '') + text; state.className = 'state' + (bad ? ' bad' : '') }
  async function check() {
    if (picked.size !== 4) return say(t('hack_four'), true)
    busy = true
    const res = await post('gameTry', { value: [...picked].map(i => i + 1) })
    busy = false
    if (over || !box.childElementCount) return
    if (res.ok) { over = true; return finish(true) }
    if (res.err === 'hack_wrong') { left.textContent = String(res.tries); return say(t('hack_wrong', res.right), true) }
    over = true
    say(t(res.err || 'err_generic', res.arg), true)
    setTimeout(() => finish(false), 1400)
  }
  return {
    stop: () => { over = true; clearInterval(timer) },
    key: (code, down) => {
      if (!down || over || busy) return
      const move = { KeyA: -1, ArrowLeft: -1, KeyD: 1, ArrowRight: 1, KeyW: -4, ArrowUp: -4, KeyS: 4, ArrowDown: 4 }[code]
      if (move) at = (at + move + 8) % 8
      else if (code === 'Space') { if (picked.has(at)) picked.delete(at); else if (picked.size < 4) picked.add(at); else say(t('hack_four'), true) }
      else if (code === 'Enter' || code === 'NumpadEnter') return check()
      else if (code === 'KeyX' || code === 'Escape') { over = true; return finish(false) }
      show()
    }
  }
}

/* ---------------------------------------------------------------- messages and keys */
window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') side.hidden = true
  if (data.action === 'panel') { panel(data); side.hidden = false }
  if (data.action === 'close') { root.hidden = true; root.replaceChildren() }
  if (data.action === 'open') { S.labels = data.labels; S.busy = false; S.data = data.data; draw(); root.hidden = false }
  if (data.action === 'data' && !root.hidden) { S.data = data.data; draw() }
  if (data.action === 'gameClose') endGame()
  if (data.action === 'game') {
    endGame()
    S.labels = data.labels
    game = data.kind === 'drill' ? drill(data.drill) : hack(data)
    box.hidden = false
  }
})
window.addEventListener('keydown', e => {
  if (game) { e.preventDefault(); if (!e.repeat || e.code.startsWith('Arrow')) game.key(e.code, true); return }
  if (e.key === 'Escape' && !root.hidden) close()
})
window.addEventListener('keyup', e => game?.key(e.code, false))
