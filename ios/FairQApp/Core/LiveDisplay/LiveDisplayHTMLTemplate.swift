import Foundation

/// Renders the strictly passive, zero-interaction HTML5/CSS/JS viewer pages served by `LiveDisplayHTTPServer`.
/// - Zero buttons, forms, links, or click handlers (`pointer-events: none; user-select: none`).
/// - Automatically inherits the front-desk iPad's active language, theme, decor, and layout coordinates.
public enum LiveDisplayHTMLTemplate {
    public static func viewerHTML(
        token: String,
        initialSalonName: String,
        language: String,
        initialTheme: LiveDisplayThemeColors? = nil
    ) -> String {
        let safeTitle = htmlEscape(initialSalonName)
        let safeCssToken = urlQueryEscape(token)
        let safeJsToken = jsEscape(token)
        let safeLang = htmlEscape(language)
        let theme = initialTheme ?? LiveDisplayThemeColors.from(theme: .warmSpa)
        let rootVarsCSS = """
  --bg: \(theme.ivoryBackground);
  --card: \(theme.cardSurface);
  --busy: \(theme.busyCardSurface);
  --break: \(theme.onBreakCardSurface);
  --chrome: \(theme.chromeSurface);
  --accent: \(theme.accent);
  --espresso: \(theme.espresso);
  --espresso-2: \(theme.espressoSecondary);
  --border: \(theme.borderWarm);
  --upnext-bg: \(theme.upNextBg);
  --upnext-text: \(theme.upNextText);
  --idle-bg: \(theme.statIdleBg);
  --idle-text: \(theme.statIdleText);
  --late-bg: \(theme.lateAmberBg);
  --late-text: \(theme.lateAmberText);
"""
        let initialThemeColor = htmlEscape(theme.cardSurface)

        let template = ###"""
<!DOCTYPE html>
<html lang="__LANG__">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, viewport-fit=cover">
<meta name="theme-color" id="theme-color-meta" content="__THEME_COLOR__">
<title>__TITLE__ — FairQ</title>
<style>
@font-face {
  font-family: 'FairQNoto';
  src: url('/font/NotoSans-Regular.ttf?k=__CSS_TOKEN__') format('truetype');
  font-weight: 400 700;
  font-style: normal;
  font-display: swap;
}
:root {
__ROOT_VARS__
}
* {
  box-sizing: border-box;
  margin: 0;
  padding: 0;
  user-select: none !important;
  -webkit-user-select: none !important;
  -webkit-touch-callout: none !important;
}
.app-shell, .app-shell * {
  pointer-events: none !important;
}
html, body {
  width: 100%;
  min-height: 100%;
  background: var(--bg);
  color: var(--espresso);
  font-family: 'FairQNoto', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  -webkit-font-smoothing: antialiased;
  overflow-x: hidden;
}
.app-shell {
  display: flex;
  flex-direction: column;
  min-height: 100vh;
  min-height: 100dvh;
}
.topbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 10px 16px;
  padding: 12px 18px;
  background: var(--card);
  border-bottom: 1px solid var(--border);
}
.brand-wrap {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
}
.live-dot {
  width: 10px;
  height: 10px;
  border-radius: 999px;
  background: #3A9D6B;
  box-shadow: 0 0 0 4px rgba(58, 157, 107, 0.22);
  flex-shrink: 0;
}
.live-dot.reconnecting {
  background: #C98A2E;
  box-shadow: 0 0 0 4px rgba(201, 138, 46, 0.24);
}
.salon-name {
  font-size: clamp(1.05rem, 2.2vw, 1.45rem);
  font-weight: 700;
  letter-spacing: -0.01em;
  color: var(--espresso);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.view-badge {
  font-size: 0.72rem;
  font-weight: 700;
  letter-spacing: 0.04em;
  text-transform: uppercase;
  padding: 4px 9px;
  border-radius: 999px;
  background: var(--chrome);
  color: var(--espresso-2);
  border: 1px solid var(--border);
  flex-shrink: 0;
}
.stats-strip {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}
.stat-pill {
  font-size: 0.82rem;
  font-weight: 700;
  padding: 5px 11px;
  border-radius: 999px;
  border: 1px solid var(--border);
  background: var(--chrome);
  color: var(--espresso);
  font-variant-numeric: tabular-nums;
}
.stat-pill.idle { background: var(--idle-bg); color: var(--idle-text); border-color: transparent; }
.stat-pill.busy { background: var(--busy); color: var(--espresso); }
.stat-pill.late { background: var(--late-bg); color: var(--late-text); border-color: transparent; }
.upnext-banner {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 10px 18px;
  background: var(--upnext-bg);
  color: var(--upnext-text);
  border-bottom: 1px solid var(--border);
}
.upnext-text {
  font-size: clamp(1rem, 2vw, 1.3rem);
  font-weight: 800;
  letter-spacing: -0.01em;
}
.reconnect-pill {
  display: none;
  font-size: 0.78rem;
  font-weight: 700;
  padding: 4px 10px;
  border-radius: 999px;
  background: rgba(74, 53, 40, 0.12);
  color: var(--espresso);
}
.reconnect-pill.visible { display: inline-flex; align-items: center; gap: 6px; }

/* Workspace Layouts */
.workspace {
  flex: 1;
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: 14px;
  padding: 14px;
  min-height: 0;
  width: 100%;
  max-width: 100%;
}
.workspace.mode-floor {
  grid-template-columns: minmax(0, 1fr);
}
@media (min-width: 960px) {
  .workspace.mode-floor {
    grid-template-columns: minmax(0, 1.42fr) minmax(320px, 0.92fr);
    align-items: stretch;
  }
}
.floor-panel {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 16px;
  overflow: hidden;
  position: relative;
  width: 100%;
  max-width: 100%;
  min-width: 0;
  aspect-ratio: 4 / 3;
  box-shadow: 0 4px 18px rgba(74, 53, 40, 0.06);
}
@media (min-width: 960px) {
  .floor-panel {
    aspect-ratio: auto;
    min-height: 520px;
  }
}
#floor-canvas {
  position: absolute;
  inset: 0;
  display: block;
  width: 100%;
  height: 100%;
}
.roster-panel {
  display: flex;
  flex-direction: column;
  gap: 14px;
  min-width: 0;
}
.workspace.mode-roster .roster-panel {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
  align-items: start;
  gap: 16px;
}
.section-card {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 14px;
  padding: 12px 14px;
  box-shadow: 0 3px 12px rgba(74, 53, 40, 0.04);
}
.section-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding-bottom: 8px;
  margin-bottom: 10px;
  border-bottom: 1px solid var(--border);
  font-size: 0.88rem;
  font-weight: 800;
  letter-spacing: 0.03em;
  text-transform: uppercase;
  color: var(--espresso-2);
}
.section-count {
  font-size: 0.8rem;
  padding: 2px 8px;
  border-radius: 999px;
  background: var(--chrome);
  color: var(--espresso);
}
.card-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.tech-row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 9px 11px;
  border-radius: 11px;
  border: 1px solid var(--border);
  background: var(--card);
}
.tech-row.upnext {
  background: var(--upnext-bg);
  border-color: transparent;
}
.tech-row.busy {
  background: var(--busy);
}
.tech-row.break {
  background: var(--break);
  opacity: 0.88;
}
.rank-badge {
  min-width: 28px;
  height: 28px;
  border-radius: 8px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-size: 0.82rem;
  font-weight: 800;
  background: var(--chrome);
  color: var(--espresso);
  flex-shrink: 0;
}
.tech-row.upnext .rank-badge {
  background: var(--upnext-text);
  color: var(--card);
}
.avatar {
  width: 38px;
  height: 38px;
  border-radius: 999px;
  object-fit: cover;
  object-position: center 22%;
  background: var(--chrome);
  border: 1.5px solid var(--border);
  flex-shrink: 0;
}
.tech-info {
  flex: 1;
  min-width: 0;
}
.tech-name {
  font-size: 1rem;
  font-weight: 700;
  color: var(--espresso);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.tech-sub {
  font-size: 0.82rem;
  color: var(--espresso-2);
  margin-top: 2px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.badges {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 5px;
  flex-shrink: 0;
}
.pill {
  font-size: 0.72rem;
  font-weight: 800;
  padding: 3px 8px;
  border-radius: 999px;
  white-space: nowrap;
}
.pill-upnext { background: var(--upnext-text); color: var(--card); }
.pill-late { background: var(--late-bg); color: var(--late-text); }
.pill-station { background: var(--idle-bg); color: var(--idle-text); }
.pill-appt { background: var(--accent); color: #FFFDF9; }
.pill-queued { background: var(--chrome); color: var(--espresso); border: 1px solid var(--border); }
.empty-note {
  font-size: 0.88rem;
  color: var(--espresso-2);
  padding: 10px 4px;
  text-align: center;
}

/* Full-screen state overlays (Daily Lock / Limit Reached) */
.overlay-screen {
  display: none;
  flex: 1;
  align-items: center;
  justify-content: center;
  padding: 28px;
  text-align: center;
}
.overlay-screen.visible { display: flex; }
.overlay-card {
  max-width: 480px;
  width: 100%;
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 20px;
  padding: 32px 26px;
  box-shadow: 0 12px 32px rgba(74, 53, 40, 0.08);
}
.overlay-icon {
  font-size: 2.4rem;
  margin-bottom: 12px;
}
.overlay-title {
  font-size: 1.35rem;
  font-weight: 800;
  color: var(--espresso);
  margin-bottom: 8px;
}
.overlay-sub {
  font-size: 0.96rem;
  line-height: 1.5;
  color: var(--espresso-2);
}
.hidden { display: none !important; }
</style>
</head>
<body>
<div class="app-shell">
  <header class="topbar">
    <div class="brand-wrap">
      <span id="live-dot" class="live-dot"></span>
      <span id="salon-name" class="salon-name">__TITLE__</span>
      <span id="view-badge" class="view-badge">VIEW ONLY</span>
    </div>
    <div class="stats-strip" id="stats-strip"></div>
  </header>

  <div id="upnext-banner" class="upnext-banner">
    <div id="upnext-text" class="upnext-text"></div>
    <div id="reconnect-pill" class="reconnect-pill"></div>
  </div>

  <main id="workspace" class="workspace mode-floor">
    <section id="floor-panel" class="floor-panel">
      <canvas id="floor-canvas"></canvas>
    </section>
    <section id="roster-panel" class="roster-panel"></section>
  </main>

  <section id="overlay-screen" class="overlay-screen">
    <div class="overlay-card">
      <div id="overlay-icon" class="overlay-icon"></div>
      <div id="overlay-title" class="overlay-title"></div>
      <div id="overlay-sub" class="overlay-sub"></div>
    </div>
  </section>
</div>

<script>
(function() {
  'use strict';
  const TOKEN = '__JS_TOKEN__';
  // Strip ?k= query token from browser address bar & history once captured in JS memory
  try {
    if (window.location.search && window.history && window.history.replaceState) {
      window.history.replaceState(null, '', window.location.pathname || '/');
    }
  } catch (e) {}
  const STORAGE_KEY = 'fairq_live_display_device_id';
  let deviceId = '';
  try {
    deviceId = window.localStorage.getItem(STORAGE_KEY) || '';
    if (!deviceId) {
      deviceId = (window.crypto && crypto.randomUUID)
        ? crypto.randomUUID()
        : ('dev-' + Math.random().toString(36).slice(2) + Date.now().toString(36));
      window.localStorage.setItem(STORAGE_KEY, deviceId);
    }
  } catch (e) {
    deviceId = 'dev-' + Math.random().toString(36).slice(2) + Date.now().toString(36);
  }

  let currentState = null;
  let eventSource = null;
  let reconnectTimer = null;
  let limitRetryTimer = null;
  let backoffMs = 1500;
  let isLimitBlocked = false;

  const $salonName = document.getElementById('salon-name');
  const $viewBadge = document.getElementById('view-badge');
  const $liveDot = document.getElementById('live-dot');
  const $statsStrip = document.getElementById('stats-strip');
  const $upnextBanner = document.getElementById('upnext-banner');
  const $upnextText = document.getElementById('upnext-text');
  const $reconnectPill = document.getElementById('reconnect-pill');
  const $workspace = document.getElementById('workspace');
  const $floorPanel = document.getElementById('floor-panel');
  const $rosterPanel = document.getElementById('roster-panel');
  const $overlay = document.getElementById('overlay-screen');
  const $overlayIcon = document.getElementById('overlay-icon');
  const $overlayTitle = document.getElementById('overlay-title');
  const $overlaySub = document.getElementById('overlay-sub');
  const $canvas = document.getElementById('floor-canvas');
  const fctx = $canvas ? $canvas.getContext('2d') : null;

  function assetUrl(relPath) {
    return '/assets/' + relPath + '?k=' + encodeURIComponent(TOKEN);
  }

  function applyTheme(theme) {
    if (!theme) return;
    const r = document.documentElement.style;
    r.setProperty('--bg', theme.ivoryBackground);
    r.setProperty('--card', theme.cardSurface);
    r.setProperty('--busy', theme.busyCardSurface);
    r.setProperty('--break', theme.onBreakCardSurface);
    r.setProperty('--chrome', theme.chromeSurface);
    r.setProperty('--accent', theme.accent);
    r.setProperty('--espresso', theme.espresso);
    r.setProperty('--espresso-2', theme.espressoSecondary);
    r.setProperty('--border', theme.borderWarm);
    r.setProperty('--upnext-bg', theme.upNextBg);
    r.setProperty('--upnext-text', theme.upNextText);
    r.setProperty('--idle-bg', theme.statIdleBg);
    r.setProperty('--idle-text', theme.statIdleText);
    r.setProperty('--late-bg', theme.lateAmberBg);
    r.setProperty('--late-text', theme.lateAmberText);
    const meta = document.getElementById('theme-color-meta');
    if (meta && theme.cardSurface) meta.setAttribute('content', theme.cardSurface);
  }

  function makeEl(tag, cls, text) {
    const el = document.createElement(tag);
    if (cls) el.className = cls;
    if (text !== undefined && text !== null) el.textContent = String(text);
    return el;
  }

  function showOverlay(icon, title, sub) {
    $workspace.classList.add('hidden');
    $upnextBanner.classList.add('hidden');
    $overlay.classList.add('visible');
    $overlayIcon.textContent = icon;
    $overlayTitle.textContent = title;
    $overlaySub.textContent = sub;
  }

  function hideOverlay() {
    $overlay.classList.remove('visible');
    $workspace.classList.remove('hidden');
    $upnextBanner.classList.remove('hidden');
  }

  function setReconnecting(isRec) {
    if (isRec) {
      $liveDot.classList.add('reconnecting');
      const label = (currentState && currentState.strings && currentState.strings.reconnecting) || 'Reconnecting…';
      $reconnectPill.textContent = label;
      $reconnectPill.classList.add('visible');
    } else {
      $liveDot.classList.remove('reconnecting');
      $reconnectPill.classList.remove('visible');
    }
  }

  function renderUI(state) {
    if (!state) return;
    const S = state.strings || {};
    applyTheme(state.theme);
    document.documentElement.lang = state.language || 'en';
    document.title = (state.salonName || 'FairQ') + ' — FairQ';
    $salonName.textContent = state.salonName || 'FairQ';
    $viewBadge.textContent = S.viewOnly || 'VIEW ONLY';

    if (state.isLocked) {
      $statsStrip.textContent = '';
      showOverlay('🔒', S.lockedTitle || 'Salon Closed', S.lockedSubtitle || 'Front desk is currently locked.');
      return;
    }

    hideOverlay();
    $upnextText.textContent = state.upNextMessage || '';

    // Stats strip
    $statsStrip.textContent = '';
    const st = state.stats || {};
    $statsStrip.appendChild(makeEl('span', 'stat-pill', (S.served || 'Served') + ': ' + (st.served || 0)));
    $statsStrip.appendChild(makeEl('span', 'stat-pill busy', (S.busyLabel || 'Busy') + ': ' + (st.busy || 0)));
    $statsStrip.appendChild(makeEl('span', 'stat-pill idle', (S.idleLabel || 'Idle') + ': ' + (st.idle || 0)));
    if ((st.late || 0) > 0) {
      $statsStrip.appendChild(makeEl('span', 'stat-pill late', (S.lateLabel || 'Late') + ': ' + st.late));
    }

    const showFloor = state.displayMode === 'floor_and_roster' && !!state.floor;
    $workspace.className = 'workspace ' + (showFloor ? 'mode-floor' : 'mode-roster');
    $floorPanel.classList.toggle('hidden', !showFloor);

    // Build Roster sections (privacy-safe: rotation order & status only, NO turn points or prices)
    $rosterPanel.textContent = '';

    // 1. Available / Rotation Order
    const availCard = makeEl('div', 'section-card');
    const availHead = makeEl('div', 'section-head');
    availHead.appendChild(makeEl('span', '', S.available || 'Available'));
    availHead.appendChild(makeEl('span', 'section-count', (state.idleTechs || []).length));
    availCard.appendChild(availHead);
    const availList = makeEl('div', 'card-list');
    if ((state.idleTechs || []).length === 0) {
      availList.appendChild(makeEl('div', 'empty-note', S.emptyRoster || '—'));
    } else {
      for (const t of state.idleTechs) {
        const row = makeEl('div', 'tech-row' + (t.isUpNext ? ' upnext' : ''));
        row.appendChild(makeEl('span', 'rank-badge', '#' + t.rank));
        const img = document.createElement('img');
        img.className = 'avatar';
        img.alt = '';
        img.src = assetUrl('avatars_2d/' + t.presetId + '@2x.png');
        row.appendChild(img);
        const info = makeEl('div', 'tech-info');
        info.appendChild(makeEl('div', 'tech-name', t.displayName));
        row.appendChild(info);
        const badges = makeEl('div', 'badges');
        if (t.isUpNext) badges.appendChild(makeEl('span', 'pill pill-upnext', S.upNext || 'UP NEXT'));
        if (t.isLate) badges.appendChild(makeEl('span', 'pill pill-late', S.lateBadge || 'LATE'));
        if (t.queuedCount > 0) badges.appendChild(makeEl('span', 'pill pill-queued', '+' + t.queuedCount + ' ' + (S.queuedSuffix || 'queued')));
        row.appendChild(badges);
        availList.appendChild(row);
      }
    }
    availCard.appendChild(availList);
    $rosterPanel.appendChild(availCard);

    // 2. Busy
    if ((state.busyTechs || []).length > 0 || !showFloor) {
      const busyCard = makeEl('div', 'section-card');
      const busyHead = makeEl('div', 'section-head');
      busyHead.appendChild(makeEl('span', '', S.busy || 'Busy'));
      busyHead.appendChild(makeEl('span', 'section-count', (state.busyTechs || []).length));
      busyCard.appendChild(busyHead);
      const busyList = makeEl('div', 'card-list');
      if ((state.busyTechs || []).length === 0) {
        busyList.appendChild(makeEl('div', 'empty-note', S.emptyRoster || '—'));
      } else {
        for (const t of state.busyTechs) {
          const row = makeEl('div', 'tech-row busy');
          const img = document.createElement('img');
          img.className = 'avatar';
          img.alt = '';
          img.src = assetUrl('avatars_2d/' + t.presetId + '@2x.png');
          row.appendChild(img);
          const info = makeEl('div', 'tech-info');
          info.appendChild(makeEl('div', 'tech-name', t.displayName));
          if (t.serviceName) info.appendChild(makeEl('div', 'tech-sub', t.serviceName));
          row.appendChild(info);
          const badges = makeEl('div', 'badges');
          if (t.stationType) {
            const stLabel = t.stationType === 'pedicure' ? (S.pedicure || 'Pedicure') : (S.nailDesk || 'Nail Desk');
            badges.appendChild(makeEl('span', 'pill pill-station', stLabel));
          }
          if (t.isAppointment) badges.appendChild(makeEl('span', 'pill pill-appt', S.appointment || 'Appt'));
          if (t.isLate) badges.appendChild(makeEl('span', 'pill pill-late', S.lateBadge || 'LATE'));
          if (t.queuedCount > 0) badges.appendChild(makeEl('span', 'pill pill-queued', '+' + t.queuedCount + ' ' + (S.queuedSuffix || 'queued')));
          row.appendChild(badges);
          busyList.appendChild(row);
        }
      }
      busyCard.appendChild(busyList);
      $rosterPanel.appendChild(busyCard);
    }

    // 3. Waiting List
    if ((state.waitingClients || []).length > 0 || !showFloor) {
      const waitCard = makeEl('div', 'section-card');
      const waitHead = makeEl('div', 'section-head');
      waitHead.appendChild(makeEl('span', '', S.waitingList || 'Waiting List'));
      waitHead.appendChild(makeEl('span', 'section-count', (state.waitingClients || []).length));
      waitCard.appendChild(waitHead);
      const waitList = makeEl('div', 'card-list');
      if ((state.waitingClients || []).length === 0) {
        waitList.appendChild(makeEl('div', 'empty-note', S.waitingEmpty || 'No clients waiting'));
      } else {
        for (const w of state.waitingClients) {
          const row = makeEl('div', 'tech-row');
          row.appendChild(makeEl('span', 'rank-badge', '#' + w.position));
          const info = makeEl('div', 'tech-info');
          info.appendChild(makeEl('div', 'tech-name', w.clientLabel));
          const sub = w.assignedTechName ? (w.serviceName + ' · ' + w.assignedTechName) : w.serviceName;
          info.appendChild(makeEl('div', 'tech-sub', sub));
          row.appendChild(info);
          const badges = makeEl('div', 'badges');
          badges.appendChild(makeEl('span', 'pill ' + (w.isAppointment ? 'pill-appt' : 'pill-station'), w.isAppointment ? (S.appointment || 'Appt') : (S.walkIn || 'Walk-In')));
          row.appendChild(badges);
          waitList.appendChild(row);
        }
      }
      waitCard.appendChild(waitList);
      $rosterPanel.appendChild(waitCard);
    }

    // 4. On Break
    if ((state.onBreakTechs || []).length > 0) {
      const brkCard = makeEl('div', 'section-card');
      const brkHead = makeEl('div', 'section-head');
      brkHead.appendChild(makeEl('span', '', S.onBreak || 'On Break'));
      brkHead.appendChild(makeEl('span', 'section-count', state.onBreakTechs.length));
      brkCard.appendChild(brkHead);
      const brkList = makeEl('div', 'card-list');
      for (const t of state.onBreakTechs) {
        const row = makeEl('div', 'tech-row break');
        const img = document.createElement('img');
        img.className = 'avatar';
        img.alt = '';
        img.src = assetUrl('avatars_2d/' + t.presetId + '@2x.png');
        row.appendChild(img);
        const info = makeEl('div', 'tech-info');
        info.appendChild(makeEl('div', 'tech-name', t.displayName));
        if (t.isDoneForDay) info.appendChild(makeEl('div', 'tech-sub', S.doneForDay || 'Done for the day'));
        row.appendChild(info);
        brkList.appendChild(row);
      }
      brkCard.appendChild(brkList);
      $rosterPanel.appendChild(brkCard);
    }

    if (showFloor) {
      ensureManifestsAndSprites(state.floor);
      resizeCanvas();
    }
  }

  // =========================================================================
  // 2.5D Isometric Salon Floor Renderer (driven by Swift SalonFloorLayout)
  // =========================================================================
  let furnManifest = null;
  let charManifest = null;
  let manifestsLoading = false;
  const furnCache = Object.create(null);
  const charCache = Object.create(null);
  const agents = new Map();

  const aquarium = {
    fishes: [
      { species: 'fish_gold',   x: 0.28, y: 0.42, v: 0.35, vx: 0.14,  vy: 0.02,  scale: 0.27, phase: 0.0 },
      { species: 'fish_blue',   x: 0.65, y: 0.56, v: 0.68, vx: -0.13, vy: -0.02, scale: 0.29, phase: 1.5 },
      { species: 'fish_yellow', x: 0.48, y: 0.32, v: 0.52, vx: 0.11,  vy: 0.015, scale: 0.26, phase: 3.1 },
      { species: 'fish_gold',   x: 0.78, y: 0.48, v: 0.25, vx: -0.10, vy: 0.01,  scale: 0.25, phase: 4.4 },
      { species: 'fish_blue',   x: 0.18, y: 0.62, v: 0.80, vx: 0.12,  vy: -0.015, scale: 0.24, phase: 2.2 },
    ],
    bubbles: Array.from({ length: 9 }, (_, i) => ({ x: 0.15 + i * 0.09, y: (i * 0.13) % 1, v: 0.25 + (i % 3) * 0.25, r: 1.6 + (i % 3) * 0.7 })),
  };

  function loadImage(url) {
    return new Promise((resolve) => {
      const img = new Image();
      img.onload = () => resolve(img);
      img.onerror = () => resolve(null);
      img.src = url;
    });
  }

  function requestFurn(id, angle) {
    if (!furnManifest || !furnManifest.assets || !furnManifest.assets[id]) return null;
    const asset = furnManifest.assets[id];
    const cacheKey = id + '_' + angle;
    if (furnCache[cacheKey]) return furnCache[cacheKey].ready ? furnCache[cacheKey] : null;
    const mirrorMap = { SE: 'SW', SW: 'SE', NW: 'NE', NE: 'NW' };
    let entry = asset.angles[angle];
    let flipX = false;
    if (!entry && asset.angles[mirrorMap[angle]]) {
      entry = asset.angles[mirrorMap[angle]];
      flipX = true;
    }
    if (!entry) {
      const firstKey = Object.keys(asset.angles)[0];
      if (!firstKey) return null;
      entry = asset.angles[firstKey];
    }
    const rec = { ready: false, img: null, w: entry.w, h: entry.h, pivot: entry.pivot_px, flipX };
    furnCache[cacheKey] = rec;
    loadImage(assetUrl(entry.file)).then((img) => {
      if (img) { rec.img = img; rec.ready = true; scheduleStaticDrawIfNeeded(); }
    });
    return null;
  }

  function requestChar(cat, id, anim, angle) {
    if (!charManifest) return null;
    let canon = angle;
    let flipX = false;
    if (angle === 'SW') { canon = 'SE'; flipX = true; }
    if (angle === 'NE') { canon = 'NW'; flipX = true; }
    const cacheKey = cat + '_' + id + '_' + anim + '_' + canon;
    const existing = charCache[cacheKey];
    if (existing) return existing.ready ? { sheet: existing, flipX } : null;

    let spec = null;
    if (cat === 'tech') spec = charManifest.techs && charManifest.techs[id] && charManifest.techs[id][anim] && charManifest.techs[id][anim][canon];
    else if (cat === 'client') spec = charManifest.clients && charManifest.clients[id] && charManifest.clients[id][anim] && charManifest.clients[id][anim][canon];
    else if (cat === 'fish') spec = charManifest.fish && charManifest.fish[id] && charManifest.fish[id][canon];
    if (!spec) return null;

    const rec = { ready: false, img: null, spec };
    charCache[cacheKey] = rec;
    loadImage(assetUrl(spec.file)).then((img) => {
      if (img) { rec.img = img; rec.ready = true; scheduleStaticDrawIfNeeded(); }
    });
    return null;
  }

  function ensureManifestsAndSprites(floor) {
    if (!furnManifest && !manifestsLoading) {
      manifestsLoading = true;
      Promise.all([
        fetch(assetUrl('furniture/furniture_manifest.json')).then((r) => r.ok ? r.json() : null).catch(() => null),
        fetch(assetUrl('characters/characters_manifest.json')).then((r) => r.ok ? r.json() : null).catch(() => null),
      ]).then(([fm, cm]) => {
        furnManifest = fm;
        charManifest = cm;
        manifestsLoading = false;
        if (currentState && currentState.floor) preloadFloorSprites(currentState.floor);
      });
    } else if (furnManifest && charManifest && floor) {
      preloadFloorSprites(floor);
    }
  }

  function preloadFloorSprites(floor) {
    const baseFurn = [
      ['floor_tile_oak_plank', 'SE'], ['wall_sconce_classic', 'SE'], ['wall_sconce_classic', 'SW'],
      ['wall_mirror_oval', 'SE'], ['wall_window_sunlit', 'SE'], ['wall_art_zen', 'SW'], ['wall_polish_rack', 'SW'],
      ['waiting_rug_circular', 'SE'], ['fish_tank_cabinet_base', 'SE'], ['fish_tank_glass_front', 'SE'],
      ['aquarium_plant_cluster', 'SE'], ['reception_desk', 'SW'], ['reception_pos_tablet', 'SW'], ['reception_flower_vase', 'SW'],
      ['nail_desk_unit', 'SW'], ['nail_tech_stool', 'SW'], ['nail_client_chair', 'NE'],
      ['pedicure_platform_module', 'SW'], ['pedicure_chair_basin', 'SW'], ['pedicure_tech_stool', 'SW'], ['pedicure_side_caddy', 'SW'],
      ['waiting_massage_chair', 'SW'],
      ['plant_potted_monstera', 'SE'], ['plant_potted_tall_leafy', 'SE'], ['plant_potted_broadleaf', 'SE'],
    ];
    for (const [id, ang] of baseFurn) requestFurn(id, ang);
    if (floor.altarStyle && floor.altarStyle !== 'none') requestFurn('altar_ong_dia_' + floor.altarStyle, 'SE');
    if (floor.fountainStyle && floor.fountainStyle !== 'none') requestFurn('fountain_' + floor.fountainStyle, 'SW');
    ['fish_gold', 'fish_blue', 'fish_yellow'].forEach((f) => requestChar('fish', f, 'swim', 'SE'));
    (floor.techs || []).forEach((t) => {
      ['idle', 'walk', 'seated_work'].forEach((a) => {
        requestChar('tech', t.presetId, a, 'SE');
        requestChar('tech', t.presetId, a, 'NW');
      });
      if (t.clientPresetId) {
        ['seated_nail', 'seated_pedi'].forEach((a) => {
          requestChar('client', t.clientPresetId, a, 'SE');
          requestChar('client', t.clientPresetId, a, 'NW');
        });
      }
    });
    (floor.waitingClientPresetIds || []).forEach((cid) => requestChar('client', cid, 'seated_waiting', 'SW'));
  }

  function isoToScreen(tx, ty) {
    return { x: (tx - ty) * 64, y: (tx + ty) * 32 };
  }
  function isoFacing(dx, dy) {
    if (dy >= 0) return dx >= 0 ? 'SE' : 'SW';
    return dx >= 0 ? 'NE' : 'NW';
  }
  function drawFurn(ctx, id, angle, x, y, scale) {
    const sp = requestFurn(id, angle);
    if (!sp || !sp.img) return;
    const s = scale || 1;
    const dw = sp.w * s, dh = sp.h * s;
    const px = sp.pivot.x * s, py = sp.pivot.y * s;
    ctx.save();
    if (sp.flipX) {
      ctx.translate(x, y - py);
      ctx.scale(-1, 1);
      ctx.drawImage(sp.img, -(dw - px), 0, dw, dh);
    } else {
      ctx.drawImage(sp.img, x - px, y - py, dw, dh);
    }
    ctx.restore();
  }
  function drawChar(ctx, cat, id, anim, angle, x, y, elapsed, isStatic) {
    const hit = requestChar(cat, id, anim, angle);
    if (!hit || !hit.sheet || !hit.sheet.img || !charManifest) return;
    const spec = hit.sheet.spec;
    const scale = charManifest.scale || 2;
    const frameCount = Math.max(1, spec.frame_count || 1);
    const fps = spec.fps || 12;
    const idx = isStatic ? 0 : (Math.floor(Math.max(0, elapsed) * fps) % frameCount);
    const sx = idx * spec.frame_w;
    const dw = spec.frame_w / scale;
    const dh = spec.frame_h / scale;
    const pivX = (charManifest.pivot_px ? charManifest.pivot_px.x : 200) / scale;
    const pivY = (charManifest.pivot_px ? charManifest.pivot_px.y : 434) / scale;
    ctx.save();
    if (hit.flipX) {
      ctx.translate(x, y - pivY);
      ctx.scale(-1, 1);
      ctx.drawImage(hit.sheet.img, sx, 0, spec.frame_w, spec.frame_h, -(dw - pivX), 0, dw, dh);
    } else {
      ctx.drawImage(hit.sheet.img, sx, 0, spec.frame_w, spec.frame_h, x - pivX, y - pivY, dw, dh);
    }
    ctx.restore();
  }

  function drawPoly(ctx, pts, fill, stroke, lw) {
    ctx.beginPath();
    for (let i = 0; i < pts.length; i++) {
      if (i === 0) ctx.moveTo(pts[i].x, pts[i].y);
      else ctx.lineTo(pts[i].x, pts[i].y);
    }
    ctx.closePath();
    if (fill) { ctx.fillStyle = fill; ctx.fill(); }
    if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = lw || 1.8; ctx.stroke(); }
  }

  function drawRoom(ctx, floor) {
    const RW = floor.roomTilesW, RH = floor.roomTilesH, WH = floor.wallHeightPt, SLAB_H = 26;
    const top = isoToScreen(0, 0);
    const right = isoToScreen(RW, 0);
    const left = isoToScreen(0, RH);
    const bottom = isoToScreen(RW, RH);
    const topT = { x: top.x, y: top.y - WH };
    const leftT = { x: left.x, y: left.y - WH };
    const rightT = { x: right.x, y: right.y - WH };

    const slabMap = {
      oak_plank:       ['#DFC097', '#C49A6C', '#A87D52'],
      cream_marble:    ['#F3EBDF', '#DED2C1', '#C7B9A5'],
      blush_checker:   ['#F5E8E1', '#DEC9C0', '#C7AFA5'],
      slate_porcelain: ['#707479', '#5A5E63', '#484C51'],
      sage_ceramic:    ['#CFD9CF', '#B2BEB2', '#98A699'],
      travertine_sand: ['#E8DCC8', '#CFC0A9', '#B7A68D'],
    };
    const slabColors = slabMap[floor.tileStyle] || slabMap.oak_plank;
    const slatMap = {
      warm_oak:   ['#CC9C6C', '#946840'],
      space_gray: ['#60646C', '#383C42'],
      sage_green: ['#5E7A74', '#364842'],
      warm_beige: ['#D9CEC1', '#9C8E7E'],
    };
    const slatColors = slatMap[floor.wallSlatStyle] || slatMap.warm_oak;

    ctx.save();
    ctx.beginPath();
    ctx.moveTo(top.x, top.y); ctx.lineTo(right.x, right.y); ctx.lineTo(bottom.x, bottom.y); ctx.lineTo(left.x, left.y);
    ctx.closePath();
    ctx.fillStyle = slabColors[0];
    ctx.fill();
    ctx.clip();

    const oakSp = floor.tileStyle === 'oak_plank' ? requestFurn('floor_tile_oak_plank', 'SE') : null;
    if (oakSp && oakSp.img) {
      for (let tx = 0; tx < RW; tx++) {
        for (let ty = 0; ty < RH; ty++) {
          const c = isoToScreen(tx + 0.5, ty + 0.5);
          ctx.drawImage(oakSp.img, c.x - 64, c.y - 36.5, 128, 73);
        }
      }
    } else {
      for (let tx = 0; tx < RW; tx++) {
        for (let ty = 0; ty < RH; ty++) {
          const pN = isoToScreen(tx, ty), pE = isoToScreen(tx + 1, ty), pS = isoToScreen(tx + 1, ty + 1), pW = isoToScreen(tx, ty + 1);
          let fill = '#F7F1E7';
          if (floor.tileStyle === 'blush_checker') fill = (tx + ty) % 2 === 0 ? '#FAF4EC' : '#ECD7CE';
          else if (floor.tileStyle === 'slate_porcelain') fill = ['#707479', '#686C71', '#76797D', '#6C7074'][(tx * 7 + ty * 3) % 4];
          else if (floor.tileStyle === 'sage_ceramic') fill = ['#CFD9CF', '#C6D2C7', '#D5DED5', '#CAD5CB'][(tx * 5 + ty * 11) % 4];
          else if (floor.tileStyle === 'travertine_sand') fill = ['#E8DCC8', '#E1D4BF', '#ECE2D0', '#E4D7C3'][(tx * 3 + ty * 7) % 4];
          else fill = ['#F7F1E7', '#F2E9DC', '#F5EFE4', '#EFE6D8'][(tx * 3 + ty * 5) % 4];
          drawPoly(ctx, [pN, pE, pS, pW], fill, null);
        }
      }
      ctx.strokeStyle = floor.tileStyle === 'slate_porcelain' ? 'rgba(156,154,150,0.45)' : 'rgba(186,170,152,0.52)';
      ctx.lineWidth = 1;
      for (let tx = 1; tx < RW; tx++) {
        const a = isoToScreen(tx, 0), b = isoToScreen(tx, RH);
        ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
      }
      for (let ty = 1; ty < RH; ty++) {
        const a = isoToScreen(0, ty), b = isoToScreen(RW, ty);
        ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
      }
    }
    ctx.restore();

    drawPoly(ctx, [left, bottom, { x: bottom.x, y: bottom.y + SLAB_H }, { x: left.x, y: left.y + SLAB_H }], slabColors[1], '#4A3528', 1.8);
    drawPoly(ctx, [bottom, right, { x: right.x, y: right.y + SLAB_H }, { x: bottom.x, y: bottom.y + SLAB_H }], slabColors[2], '#4A3528', 1.8);

    // Walls + 3D cutaway end faces
    drawPoly(ctx, [left, top, topT, leftT], '#FFF9EE', '#4A3528', 2);
    drawPoly(ctx, [left, top, { x: top.x, y: top.y - 12 }, { x: left.x, y: left.y - 12 }], '#EFE4D2', null);
    drawPoly(ctx, [top, right, rightT, topT], slatColors[0], '#4A3528', 2);
    const slatN = Math.max(48, RW * 4);
    ctx.strokeStyle = slatColors[1];
    ctx.lineWidth = 1.1;
    ctx.globalAlpha = 0.62;
    for (let i = 1; i < slatN; i++) {
      const f = i / slatN;
      const bx = top.x + (right.x - top.x) * f;
      const by = top.y + (right.y - top.y) * f;
      ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx, by - WH); ctx.stroke();
    }
    ctx.globalAlpha = 1;

    const capLift = 10;
    const lOutT = { x: leftT.x - 10, y: leftT.y - capLift + 5 };
    const lOutB = { x: left.x - 10, y: left.y + SLAB_H - capLift + 5 };
    drawPoly(ctx, [leftT, lOutT, lOutB, { x: left.x, y: left.y + SLAB_H }], '#E4D7C4', '#4A3528', 1.8);
    const rOutT = { x: rightT.x + 10, y: rightT.y - capLift + 5 };
    const rOutB = { x: right.x + 10, y: right.y + SLAB_H - capLift + 5 };
    drawPoly(ctx, [rightT, rOutT, rOutB, { x: right.x, y: right.y + SLAB_H }], '#D8CAB6', '#4A3528', 1.8);
    drawPoly(ctx, [leftT, topT, { x: topT.x, y: topT.y - capLift }, lOutT], '#F0E6D6', '#4A3528', 1.6);
    drawPoly(ctx, [topT, rightT, rOutT, { x: topT.x, y: topT.y - capLift }], '#F0E6D6', '#4A3528', 1.6);

    const wp = (tx, ty, lift) => { const b = isoToScreen(tx, ty); return { x: b.x, y: b.y - lift }; };
    [wp(0, RH * 0.71, 150), wp(0, RH * 0.45, 150)].forEach((p) => drawFurn(ctx, 'wall_sconce_classic', 'SE', p.x, p.y, 1));
    const mir = wp(0, RH * 0.58, 56); drawFurn(ctx, 'wall_mirror_oval', 'SE', mir.x, mir.y, 1);
    const win = wp(0, RH * 0.22, 28); drawFurn(ctx, 'wall_window_sunlit', 'SE', win.x, win.y, 1);
    [wp(2.2, 0, 172), wp(5.2, 0, 172)].forEach((p) => drawFurn(ctx, 'wall_sconce_classic', 'SW', p.x, p.y, 1));
    const art = wp(Math.min(RW - 5, floor.woodSlatEndTx + 2.2), 0, 62); drawFurn(ctx, 'wall_art_zen', 'SW', art.x, art.y, 1.2);
    const rack = wp(Math.max(6, RW - 2.6), 0, 58); drawFurn(ctx, 'wall_polish_rack', 'SW', rack.x, rack.y, 1.15);

    drawFurn(ctx, 'waiting_rug_circular', 'SE', floor.waitingRugAnchor.x, floor.waitingRugAnchor.y, 1.12);
  }

  function drawAquarium(ctx, pos, elapsed, isStatic) {
    const s = 1.2;
    const base = requestFurn('fish_tank_cabinet_base', 'SE');
    if (!base || !base.img) return;
    drawFurn(ctx, 'fish_tank_cabinet_base', 'SE', pos.x, pos.y, s);
    const ox = pos.x - base.pivot.x * s;
    const oy = pos.y - base.pivot.y * s;
    const p00 = { x: 12 * s, y: 187.5 * s };
    const p10 = { x: 198 * s, y: 94 * s };
    const p01 = { x: 66 * s, y: 217 * s };
    const tankH = 104 * s;
    const tp = (u, v, z) => ({
      x: ox + p00.x + u * (p10.x - p00.x) + v * (p01.x - p00.x),
      y: oy + p00.y + u * (p10.y - p00.y) + v * (p01.y - p00.y) - z * tankH,
    });
    [0.32, 0.53, 0.73].forEach((u) => {
      const pt = tp(u, 0.48, 0);
      drawFurn(ctx, 'aquarium_plant_cluster', 'SE', pt.x, pt.y, s * 0.9);
    });
    ctx.strokeStyle = 'rgba(255,255,255,0.65)';
    ctx.lineWidth = 1;
    for (const b of aquarium.bubbles) {
      const pt = tp(b.x, b.v, 1 - b.y);
      ctx.beginPath(); ctx.arc(pt.x, pt.y, b.r, 0, Math.PI * 2); ctx.stroke();
    }
    for (const f of aquarium.fishes) {
      const pt = tp(f.x, f.v, 1 - f.y);
      const hit = requestChar('fish', f.species, 'swim', 'SE');
      if (!hit || !hit.sheet || !hit.sheet.img) continue;
      const spec = hit.sheet.spec;
      const fi = isStatic ? 0 : (Math.floor(f.phase) % Math.max(1, spec.frame_count || 1));
      const dw = spec.frame_w * 0.5 * f.scale * s;
      const dh = spec.frame_h * 0.5 * f.scale * s;
      ctx.save();
      ctx.translate(pt.x, pt.y);
      if (f.vx < 0) ctx.scale(-1, 1);
      ctx.drawImage(hit.sheet.img, fi * spec.frame_w, 0, spec.frame_w, spec.frame_h, -dw / 2, -dh / 2, dw, dh);
      ctx.restore();
    }
    drawFurn(ctx, 'fish_tank_glass_front', 'SE', pos.x, pos.y, s);
  }

  function stepAgents(floor, dt, isStatic) {
    if (isStatic) return;
    for (const b of aquarium.bubbles) { b.y -= dt * 0.22; if (b.y < 0.05) b.y = 0.92; }
    for (const f of aquarium.fishes) {
      f.phase += dt * 5.2;
      f.x += f.vx * dt;
      f.y += f.vy * dt + Math.sin(f.phase * 0.4) * 0.0008;
      if (f.x < 0.12) { f.x = 0.12; f.vx = Math.abs(f.vx); }
      if (f.x > 0.88) { f.x = 0.88; f.vx = -Math.abs(f.vx); }
      if (f.y < 0.18) { f.y = 0.18; f.vy = Math.abs(f.vy); }
      if (f.y > 0.78) { f.y = 0.78; f.vy = -Math.abs(f.vy); }
    }
    const nodes = floor.roamNodes || [];
    const edges = floor.roamEdges || [];
    if (nodes.length === 0) return;
    const idleTechs = (floor.techs || []).filter((t) => t.queueState === 'idle');
    const idleIdSet = new Set(idleTechs.map((t) => t.id));
    for (const key of agents.keys()) {
      if (!idleIdSet.has(key)) agents.delete(key);
    }
    const speed = 70;
    idleTechs.forEach((tech, idx) => {
      let ag = agents.get(tech.id);
      if (!ag || ag.to >= nodes.length || ag.from >= nodes.length) {
        const start = (idx * 3) % nodes.length;
        const nextList = edges[start] && edges[start].length ? edges[start] : [start];
        const next = nextList[0];
        const sp = nodes[start], np = nodes[next];
        ag = { pos: { x: sp.x, y: sp.y }, from: start, to: next, facing: isoFacing(np.x - sp.x, np.y - sp.y), pause: idx * 0.35, anim: 'walk' };
        agents.set(tech.id, ag);
      }
      if (ag.pause > 0) { ag.pause = Math.max(0, ag.pause - dt); ag.anim = 'idle'; return; }
      const target = nodes[ag.to];
      const dx = target.x - ag.pos.x, dy = target.y - ag.pos.y;
      const dist = Math.hypot(dx, dy);
      const step = speed * dt;
      if (dist <= Math.max(1, step)) {
        ag.pos = { x: target.x, y: target.y };
        const arrived = ag.to;
        const neigh = edges[arrived] && edges[arrived].length ? edges[arrived] : [arrived];
        const forward = neigh.filter((n) => n !== ag.from);
        const pool = forward.length ? forward : neigh;
        ag.from = arrived;
        ag.to = pool[Math.floor(Math.random() * pool.length)];
        ag.pause = Math.random() < 0.42 ? 0.9 + Math.random() * 1.6 : 0;
        ag.anim = ag.pause > 0 ? 'idle' : 'walk';
      } else {
        ag.pos.x += (dx / dist) * step;
        ag.pos.y += (dy / dist) * step;
        ag.facing = isoFacing(dx, dy);
        ag.anim = 'walk';
      }
    });
  }

  function resizeCanvas() {
    if (!$canvas || !$floorPanel || $floorPanel.classList.contains('hidden')) return;
    const rect = $floorPanel.getBoundingClientRect();
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(1, Math.floor(rect.width * dpr));
    const h = Math.max(1, Math.floor(rect.height * dpr));
    if ($canvas.width !== w || $canvas.height !== h) {
      $canvas.width = w;
      $canvas.height = h;
    }
  }
  window.addEventListener('resize', function() {
    resizeCanvas();
    syncAnimationLoop();
  });
  if (typeof ResizeObserver !== 'undefined' && $floorPanel) {
    new ResizeObserver(function() {
      resizeCanvas();
      syncAnimationLoop();
    }).observe($floorPanel);
  }

  function renderFloor(elapsed) {
    if (!fctx || !$canvas || !currentState || !currentState.floor || currentState.isLocked || currentState.displayMode !== 'floor_and_roster') return;
    const floor = currentState.floor;
    const isStatic = floor.renderMode === 'static';
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const vw = $canvas.width / dpr;
    const vh = $canvas.height / dpr;
    if (vw <= 1 || vh <= 1) return;

    fctx.save();
    fctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    fctx.clearRect(0, 0, vw, vh);

    const b = floor.roomBounds;
    const pad = 16;
    const scale = Math.min((vw - pad * 2) / Math.max(1, b.w), (vh - pad * 2) / Math.max(1, b.h));
    const ox = vw * 0.5 - (b.x + b.w * 0.5) * scale;
    const oy = vh * 0.5 - (b.y + b.h * 0.5) * scale;
    fctx.translate(ox, oy);
    fctx.scale(scale, scale);

    drawRoom(fctx, floor);

    const items = [];
    const push = (y, fn) => items.push({ y, fn });

    (floor.cornerPlants || []).forEach((pl) => push(pl.pos.y, () => drawFurn(fctx, pl.id, pl.angle, pl.pos.x, pl.pos.y, pl.scale)));
    (floor.pedicureCaddies || []).forEach((c) => push(c.y, () => drawFurn(fctx, 'pedicure_side_caddy', 'SW', c.x, c.y, 1)));

    const busyBySeat = Object.create(null);
    (floor.techs || []).forEach((t) => {
      if (t.seatType !== null && t.seatIndex !== null && t.seatIndex !== undefined) {
        busyBySeat[t.seatType + '_' + t.seatIndex] = t;
      }
    });

    // Pedicure stations (locked 5-layer draw order)
    (floor.pedicureStations || []).forEach((p, idx) => {
      const occ = busyBySeat['pedicure_chair_' + idx];
      push(p.y, () => {
        drawFurn(fctx, 'pedicure_platform_module', 'SW', p.x, p.y + 12.5, 1);
        drawFurn(fctx, 'pedicure_chair_basin', 'SW', p.x, p.y, 1);
        if (occ && occ.clientPresetId) {
          drawChar(fctx, 'client', occ.clientPresetId, 'seated_pedi', 'SW', p.x - 3, p.y - 2, elapsed, isStatic);
        }
        const tx = p.x - 94.5, ty = p.y + 47.0;
        drawFurn(fctx, 'pedicure_tech_stool', 'SW', tx - 11.5, ty + 5.5, 1);
        if (occ) {
          drawChar(fctx, 'tech', occ.presetId, 'seated_work', 'NE', tx, ty, elapsed, isStatic);
        }
      });
    });

    // Nail desk stations (locked 5-layer draw order)
    (floor.nailStations || []).forEach((d, idx) => {
      const occ = busyBySeat['nail_desk_' + idx] || busyBySeat['pedicure_overflow_' + idx];
      push(d.y, () => {
        const tx = d.x + 37.5, ty = d.y - 24.5;
        const cx = d.x - 43.5, cy = d.y + 11.5;
        drawFurn(fctx, 'nail_tech_stool', 'SW', tx + 13.0, ty - 1.0, 1);
        drawFurn(fctx, 'nail_desk_unit', 'SW', d.x, d.y, 1);
        if (occ) {
          drawChar(fctx, 'tech', occ.presetId, 'seated_work', 'SW', tx, ty, elapsed, isStatic);
        }
        drawFurn(fctx, 'nail_client_chair', 'NE', cx - 7.5, cy + 14.0, 1);
        if (occ && occ.clientPresetId) {
          drawChar(fctx, 'client', occ.clientPresetId, 'seated_nail', 'NE', cx, cy, elapsed, isStatic);
        }
      });
    });

    // Waiting chairs (locked 2-layer draw order)
    (floor.waitingChairs || []).forEach((w, idx) => {
      const cid = (floor.waitingClientPresetIds || [])[idx];
      push(w.y, () => {
        drawFurn(fctx, 'waiting_massage_chair', 'SW', w.x, w.y, 1);
        if (cid) {
          drawChar(fctx, 'client', cid, 'seated_waiting', 'SW', w.x - 5.5, w.y + 0.5, elapsed, isStatic);
        }
      });
    });

    // Aquarium, Altar, Fountain, Reception
    push(floor.aquariumAnchor.y, () => drawAquarium(fctx, floor.aquariumAnchor, elapsed, isStatic));
    if (floor.altarStyle && floor.altarStyle !== 'none') {
      push(floor.ongDiaAltarAnchor.y, () => drawFurn(fctx, 'altar_ong_dia_' + floor.altarStyle, 'SE', floor.ongDiaAltarAnchor.x, floor.ongDiaAltarAnchor.y, 1.2));
    }
    if (floor.fountainStyle && floor.fountainStyle !== 'none') {
      push(floor.waterFountainAnchor.y, () => drawFurn(fctx, 'fountain_' + floor.fountainStyle, 'SW', floor.waterFountainAnchor.x, floor.waterFountainAnchor.y, 1.08));
    }
    push(floor.receptionDeskAnchor.y, () => {
      const r = floor.receptionDeskAnchor;
      drawFurn(fctx, 'reception_desk', 'SW', r.x, r.y, 1.5);
      drawFurn(fctx, 'reception_pos_tablet', 'SW', r.x - 24, r.y - 44, 0.95);
      drawFurn(fctx, 'reception_flower_vase', 'SW', r.x + 28, r.y - 48, 0.95);
    });

    // Idle roaming technicians
    const idleTechs = (floor.techs || []).filter((t) => t.queueState === 'idle');
    idleTechs.forEach((t, idx) => {
      const ag = agents.get(t.id);
      const fallbackNode = (floor.roamNodes && floor.roamNodes.length) ? floor.roamNodes[(idx * 3) % floor.roamNodes.length] : floor.aquariumAnchor;
      const pos = ag ? ag.pos : fallbackNode;
      const anim = t.tapReactionAnim || (isStatic ? 'idle' : (ag ? ag.anim : 'idle'));
      const facing = t.tapReactionAnim ? 'SE' : (ag ? ag.facing : 'SE');
      push(pos.y, () => drawChar(fctx, 'tech', t.presetId, anim, facing, pos.x, pos.y, elapsed, isStatic));
    });

    items.sort((a, b) => a.y - b.y);
    for (const it of items) it.fn();
    fctx.restore();
  }

  let lastFrameTs = performance.now();
  let rafId = null;

  function shouldAnimateLiveFloor() {
    return Boolean(
      !document.hidden &&
      currentState &&
      currentState.floor &&
      !currentState.isLocked &&
      currentState.displayMode === 'floor_and_roster' &&
      currentState.floor.renderMode !== 'static'
    );
  }

  function scheduleStaticDrawIfNeeded() {
    if (!currentState || !currentState.floor || currentState.isLocked || currentState.displayMode !== 'floor_and_roster') return;
    if (currentState.floor.renderMode === 'static' && !document.hidden) {
      renderFloor(performance.now() / 1000);
    }
  }

  function stopAnimLoop() {
    if (rafId !== null) {
      cancelAnimationFrame(rafId);
      rafId = null;
    }
  }

  function animLoop(now) {
    rafId = null;
    if (!shouldAnimateLiveFloor()) return;
    const dt = Math.min(0.05, Math.max(0.001, (now - lastFrameTs) / 1000));
    lastFrameTs = now;
    stepAgents(currentState.floor, dt, false);
    renderFloor(now / 1000);
    rafId = requestAnimationFrame(animLoop);
  }

  function syncAnimationLoop() {
    if (shouldAnimateLiveFloor()) {
      if (rafId === null) {
        lastFrameTs = performance.now();
        rafId = requestAnimationFrame(animLoop);
      }
    } else {
      stopAnimLoop();
      scheduleStaticDrawIfNeeded();
    }
  }

  // =========================================================================
  // Server-Sent Events Connection + Automatic Reconnect
  // =========================================================================
  function closeStream() {
    if (eventSource) {
      try { eventSource.close(); } catch (e) {}
      eventSource = null;
    }
    if (reconnectTimer) { clearTimeout(reconnectTimer); reconnectTimer = null; }
    if (limitRetryTimer) { clearTimeout(limitRetryTimer); limitRetryTimer = null; }
  }

  function connectStream() {
    closeStream();
    isLimitBlocked = false;
    const url = '/events?k=' + encodeURIComponent(TOKEN) + '&d=' + encodeURIComponent(deviceId);
    const es = new EventSource(url);
    eventSource = es;

    es.addEventListener('state', function(ev) {
      isLimitBlocked = false;
      backoffMs = 1500;
      setReconnecting(false);
      try {
        currentState = JSON.parse(ev.data);
        renderUI(currentState);
        syncAnimationLoop();
      } catch (e) {}
    });

    es.addEventListener('limit', function(ev) {
      isLimitBlocked = true;
      closeStream();
      setReconnecting(false);
      try {
        const info = JSON.parse(ev.data);
        showOverlay(
          '📺',
          info.title || ('Viewer Limit Reached (' + info.active + '/' + info.limit + ')'),
          info.subtitle || 'Please close another viewing screen or upgrade on the front-desk iPad.'
        );
      } catch (e) {
        showOverlay('📺', 'Viewer Limit Reached', 'Please close another viewing screen on the salon Wi-Fi.');
      }
      limitRetryTimer = setTimeout(connectStream, 10000);
    });

    es.addEventListener('unauthorized', function() {
      closeStream();
      setReconnecting(false);
      showOverlay('🔑', 'QR Code Expired', 'Please scan the new QR code on the front-desk iPad.');
    });

    es.onerror = function() {
      if (isLimitBlocked) return;
      closeStream();
      setReconnecting(true);
      reconnectTimer = setTimeout(connectStream, backoffMs);
      backoffMs = Math.min(8000, Math.floor(backoffMs * 1.4));
    };
  }

  document.addEventListener('visibilitychange', function() {
    if (document.visibilityState === 'visible') {
      if (!eventSource) {
        backoffMs = 1500;
        connectStream();
      }
      syncAnimationLoop();
    } else {
      stopAnimLoop();
    }
  });

  // Connect directly to SSE stream (which immediately delivers initial state, avoiding /state vs /events races)
  connectStream();
})();
</script>
</body>
</html>
"""###

        return replacePlaceholdersSinglePass(
            in: template,
            replacements: [
                "__LANG__": safeLang,
                "__TITLE__": safeTitle,
                "__CSS_TOKEN__": safeCssToken,
                "__JS_TOKEN__": safeJsToken,
                "__THEME_COLOR__": initialThemeColor,
                "__ROOT_VARS__": rootVarsCSS
            ]
        )
    }

    private static func replacePlaceholdersSinglePass(in template: String, replacements: [String: String]) -> String {
        var result = ""
        result.reserveCapacity(template.count)
        var index = template.startIndex
        while index < template.endIndex {
            if template[index] == "_" && template[index...].hasPrefix("__") {
                var matched = false
                for (placeholder, value) in replacements where template[index...].hasPrefix(placeholder) {
                    result.append(value)
                    index = template.index(index, offsetBy: placeholder.count)
                    matched = true
                    break
                }
                if matched { continue }
            }
            result.append(template[index])
            index = template.index(after: index)
        }
        return result
    }

    public static func statusPageHTML(title: String, subtitle: String, icon: String = "🔒") -> String {
        let safeTitle = htmlEscape(title)
        let safeSub = htmlEscape(subtitle)
        let safeIcon = htmlEscape(icon)
        return """
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>\(safeTitle)</title>
<style>
* { box-sizing: border-box; pointer-events: none !important; user-select: none !important; }
body { margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 24px; background: #FAF3E8; color: #4A3528; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; text-align: center; }
.card { max-width: 440px; width: 100%; background: #FFFDF9; border: 1px solid #E4D6C3; border-radius: 18px; padding: 28px 22px; box-shadow: 0 10px 28px rgba(74,53,40,0.08); }
.ico { font-size: 2.2rem; margin-bottom: 10px; }
h1 { margin: 0 0 8px; font-size: 1.25rem; }
p { margin: 0; color: #7A6355; line-height: 1.5; font-size: 0.95rem; }
</style>
</head>
<body>
<div class="card">
  <div class="ico">\(safeIcon)</div>
  <h1>\(safeTitle)</h1>
  <p>\(safeSub)</p>
</div>
</body>
</html>
"""
    }

    private static func htmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    private static func jsEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "<", with: "\\u003C")
            .replacingOccurrences(of: ">", with: "\\u003E")
            .replacingOccurrences(of: "/", with: "\\/")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")
    }

    private static func urlQueryEscape(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }
}
