import * as THREE from 'https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js';

const TEXTS = {
  en: {
    frontTitle: 'Fair Turn Ledger Example',
    row1: 'Idle since 9:00 AM · 0 turns',
    row2: 'Classic Manicure ($25) · Walk-In',
    row3: 'Deluxe Pedicure ($55) · Split $20/$35',
    upNext: 'UP NEXT',
    ptsUnit: 'pts',
    frontFoot: 'Illustrative shift example · Resets at midnight',
    flipToBack: 'Click me!',
    backP1: '12 Hand-Crafted 3D-Rendered Tech Avatars',
    backP1m: '6 female + 6 male presets with uniform mode',
    backP2: 'Personalize Your Salon Atmosphere',
    backP2m: '6 floor tiles · 4 wall slats · 3 Ông Địa altars · 7 fountains',
    backP3: 'Zero-Lag Static & Live Modes',
    backP3m: 'Toggle 24fps ambient animations or 0fps Static mode',
    flipToFront: 'Click me!',
  },
  vi: {
    frontTitle: 'Ví dụ bảng điểm chia tua',
    row1: 'Rảnh từ 9:00 sáng · 0 tua',
    row2: 'Classic Manicure ($25) · Vãng lai',
    row3: 'Deluxe Pedicure ($55) · Chia $20/$35',
    upNext: 'TIẾP THEO',
    ptsUnit: 'điểm',
    frontFoot: 'Ví dụ minh họa · Tự đặt lại vào nửa đêm',
    flipToBack: 'Chạm vào tôi!',
    backP1: '12 nhân vật thợ dựng từ 3D sắc nét',
    backP1m: '6 mẫu nữ + 6 mẫu nam kèm chế độ đồng phục tiệm',
    backP2: 'Cá nhân hóa không gian tiệm của bạn',
    backP2m: '6 gạch sàn · 4 nan gỗ · 3 Bàn thờ Ông Địa · 7 đài phun nước',
    backP3: 'Chế độ Động 24fps & Tĩnh tiết kiệm pin',
    backP3m: 'Chuyển đổi giữa sàn tiệm động 24fps hoặc tĩnh bất cứ lúc nào',
    flipToFront: 'Chạm vào tôi!',
  },
};

const AVATAR_FILES = [
  'assets/sprites/avatars/tech_f_01.png',
  'assets/sprites/avatars/tech_m_01.png',
  'assets/sprites/avatars/tech_f_02.png',
  'assets/sprites/avatars/tech_m_02.png',
  'assets/sprites/avatars/tech_f_03.png',
  'assets/sprites/avatars/tech_m_03.png',
];

function roundRectPath(ctx, x, y, w, h, r) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

function drawCircleAvatar(ctx, img, cx, cy, r, bg = '#FFFDF9') {
  ctx.save();
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fillStyle = bg;
  ctx.fill();
  ctx.lineWidth = 3;
  ctx.strokeStyle = '#E4D6C3';
  ctx.stroke();
  ctx.clip();

  if (img && img.complete && img.naturalWidth > 0) {
    const scale = 1.34;
    const size = r * 2 * scale;
    const dx = cx - size / 2;
    const dy = cy + r - size; // bottom-anchored
    ctx.drawImage(img, dx, dy, size, size);
  }
  ctx.restore();
}

function drawPill(ctx, text, x, y, bg, fg, border = null) {
  ctx.save();
  ctx.font = '600 22px "Be Vietnam Pro", -apple-system, sans-serif';
  const tw = ctx.measureText(text).width;
  const pw = tw + 30;
  const ph = 38;
  roundRectPath(ctx, x, y, pw, ph, ph / 2);
  ctx.fillStyle = bg;
  ctx.fill();
  if (border) {
    ctx.lineWidth = 2;
    ctx.strokeStyle = border;
    ctx.stroke();
  }
  ctx.fillStyle = fg;
  ctx.textBaseline = 'middle';
  ctx.fillText(text, x + 15, y + ph / 2 + 1);
  ctx.restore();
  return pw;
}

function drawFrontCanvas(canvas, lang, avatars) {
  const s = TEXTS[lang] || TEXTS.en;
  const W = 1080;
  const H = 820;
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d');

  // Card surface
  ctx.fillStyle = '#FFFDF9';
  roundRectPath(ctx, 0, 0, W, H, 36);
  ctx.fill();

  // Inner border
  ctx.strokeStyle = '#E4D6C3';
  ctx.lineWidth = 3;
  roundRectPath(ctx, 2, 2, W - 4, H - 4, 34);
  ctx.stroke();

  // Header
  ctx.fillStyle = '#4A3528';
  ctx.font = '600 32px "Be Vietnam Pro", -apple-system, sans-serif';
  ctx.textBaseline = 'middle';
  ctx.fillText(s.frontTitle, 52, 74);

  const badgeW = 178;
  drawPill(ctx, '$10 = 1.0 pt', W - 52 - badgeW, 55, '#DDECE7', '#3A665B');

  // Header divider
  ctx.strokeStyle = '#E4D6C3';
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(52, 120);
  ctx.lineTo(W - 52, 120);
  ctx.stroke();

  // Rows
  const rows = [
    { name: 'Kevin', meta: s.row1, pts: `0.0 ${s.ptsUnit}`, avatar: avatars['tech_m_01'], upNext: true },
    { name: 'Bebe', meta: s.row2, pts: `2.5 ${s.ptsUnit}`, avatar: avatars['tech_f_01'], upNext: false },
    { name: 'Johnny', meta: s.row3, pts: `3.5 ${s.ptsUnit}`, avatar: avatars['tech_m_02'], upNext: false },
  ];

  rows.forEach((row, idx) => {
    const ry = 152 + idx * 172;
    const rh = 148;
    roundRectPath(ctx, 52, ry, W - 104, rh, 20);
    ctx.fillStyle = '#FAF3E8';
    ctx.fill();
    if (row.upNext) {
      ctx.strokeStyle = 'rgba(244, 185, 123, 0.9)';
      ctx.lineWidth = 3;
      ctx.stroke();
    }

    drawCircleAvatar(ctx, row.avatar, 114, ry + rh / 2, 40, '#FFFDF9');

    ctx.fillStyle = '#4A3528';
    ctx.font = '600 30px "Be Vietnam Pro", -apple-system, sans-serif';
    ctx.textBaseline = 'alphabetic';
    ctx.fillText(row.name, 174, ry + 64);

    ctx.fillStyle = '#6B5447';
    ctx.font = '400 24px "Be Vietnam Pro", -apple-system, sans-serif';
    ctx.fillText(row.meta, 174, ry + 104);

    ctx.fillStyle = '#4A3528';
    ctx.font = '700 30px "Be Vietnam Pro", -apple-system, sans-serif';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';
    ctx.fillText(row.pts, W - 82, ry + rh / 2);
    ctx.textAlign = 'left';

    if (row.upNext) {
      ctx.font = '600 22px "Be Vietnam Pro", -apple-system, sans-serif';
      const pw = ctx.measureText(s.upNext).width + 30;
      drawPill(ctx, s.upNext, W - 210 - pw, ry + rh / 2 - 19, '#FBE9C4', '#8A5614', 'rgba(244, 185, 123, 0.85)');
    }
  });

  // Footer divider
  ctx.strokeStyle = '#E4D6C3';
  ctx.lineWidth = 2;
  ctx.setLineDash([8, 8]);
  ctx.beginPath();
  ctx.moveTo(52, 696);
  ctx.lineTo(W - 52, 696);
  ctx.stroke();
  ctx.setLineDash([]);

  ctx.fillStyle = '#6B5447';
  ctx.font = '400 22px "Be Vietnam Pro", -apple-system, sans-serif';
  ctx.textBaseline = 'middle';
  ctx.fillText(s.frontFoot, 52, 752);

  ctx.fillStyle = '#537B70';
  ctx.font = '600 23px "Be Vietnam Pro", -apple-system, sans-serif';
  ctx.textAlign = 'right';
  ctx.fillText(s.flipToBack, W - 52, 752);
  ctx.textAlign = 'left';
}

function drawBackCanvas(canvas, lang, avatars) {
  const s = TEXTS[lang] || TEXTS.en;
  const W = 1080;
  const H = 820;
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d');

  ctx.fillStyle = '#FFFDF9';
  roundRectPath(ctx, 0, 0, W, H, 36);
  ctx.fill();

  ctx.strokeStyle = '#E4D6C3';
  ctx.lineWidth = 3;
  roundRectPath(ctx, 2, 2, W - 4, H - 4, 34);
  ctx.stroke();

  // 6 Avatar strip
  const keys = ['tech_f_01', 'tech_m_01', 'tech_f_02', 'tech_m_02', 'tech_f_03', 'tech_m_03'];
  keys.forEach((k, idx) => {
    const cx = 106 + idx * 144;
    drawCircleAvatar(ctx, avatars[k], cx, 114, 52, '#F5ECE0');
  });

  // Divider
  ctx.strokeStyle = '#E4D6C3';
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(52, 200);
  ctx.lineTo(W - 52, 200);
  ctx.stroke();

  // 3 Highlight rows
  const items = [
    { title: s.backP1, meta: s.backP1m },
    { title: s.backP2, meta: s.backP2m },
    { title: s.backP3, meta: s.backP3m },
  ];

  items.forEach((item, idx) => {
    const y = 248 + idx * 148;
    roundRectPath(ctx, 52, y, W - 104, 122, 18);
    ctx.fillStyle = '#FAF3E8';
    ctx.fill();

    ctx.fillStyle = '#4A3528';
    ctx.font = '600 30px "Be Vietnam Pro", -apple-system, sans-serif';
    ctx.textBaseline = 'alphabetic';
    ctx.fillText(item.title, 82, y + 52);

    ctx.fillStyle = '#6B5447';
    ctx.font = '400 24px "Be Vietnam Pro", -apple-system, sans-serif';
    ctx.fillText(item.meta, 82, y + 92);
  });

  // Footer
  ctx.strokeStyle = '#E4D6C3';
  ctx.lineWidth = 2;
  ctx.setLineDash([8, 8]);
  ctx.beginPath();
  ctx.moveTo(52, 696);
  ctx.lineTo(W - 52, 696);
  ctx.stroke();
  ctx.setLineDash([]);

  ctx.fillStyle = '#537B70';
  ctx.font = '600 23px "Be Vietnam Pro", -apple-system, sans-serif';
  ctx.textBaseline = 'middle';
  ctx.textAlign = 'right';
  ctx.fillText(s.flipToFront, W - 52, 752);
  ctx.textAlign = 'left';
}

function createRoundedCardGeometry(width, height, radius, depth) {
  const x = -width / 2;
  const y = -height / 2;
  const shape = new THREE.Shape();
  shape.moveTo(x + radius, y);
  shape.lineTo(x + width - radius, y);
  shape.quadraticCurveTo(x + width, y, x + width, y + radius);
  shape.lineTo(x + width, y + height - radius);
  shape.quadraticCurveTo(x + width, y + height, x + width - radius, y + height);
  shape.lineTo(x + radius, y + height);
  shape.quadraticCurveTo(x, y + height, x, y + height - radius);
  shape.lineTo(x, y + radius);
  shape.quadraticCurveTo(x, y, x + radius, y);

  const geo = new THREE.ExtrudeGeometry(shape, {
    depth,
    bevelEnabled: true,
    bevelSegments: 4,
    steps: 1,
    bevelSize: 0.025,
    bevelThickness: 0.025,
  });
  geo.center();
  return geo;
}

function init2DFallbackFlipCard(canvas) {
  let currentLang = document.documentElement.lang === 'vi' ? 'vi' : 'en';
  let isFlipped = false;
  const avatars = {};

  function draw2D() {
    if (isFlipped) {
      drawBackCanvas(canvas, currentLang, avatars);
    } else {
      drawFrontCanvas(canvas, currentLang, avatars);
    }
  }

  AVATAR_FILES.forEach((src) => {
    const key = src.split('/').pop().replace('.png', '');
    const img = new Image();
    img.onload = draw2D;
    img.src = src;
    avatars[key] = img;
  });

  function toggle() {
    isFlipped = !isFlipped;
    canvas.setAttribute('aria-pressed', isFlipped ? 'true' : 'false');
    window.dispatchEvent(new CustomEvent('fairq:flip', { detail: { flipped: isFlipped } }));
    draw2D();
  }

  canvas.addEventListener('click', toggle);
  canvas.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault();
      toggle();
    }
  });
  window.addEventListener('fairq:langchange', (e) => {
    currentLang = e.detail?.lang === 'vi' ? 'vi' : 'en';
    draw2D();
  });
  document.fonts?.ready?.then(draw2D);
  draw2D();
}

function initThreeFlipCard() {
  const canvas = document.getElementById('proof-flip-canvas');
  if (!canvas) return;

  let renderer;
  try {
    renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'high-performance' });
  } catch {
    init2DFallbackFlipCard(canvas);
    return;
  }

  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(32, 1.25, 0.1, 30);
  camera.position.set(0, 0.06, 5.45);

  // Soft studio lighting
  scene.add(new THREE.HemisphereLight(0xFFFDF9, 0xD8C6B0, 1.15));
  const keyLight = new THREE.DirectionalLight(0xFFF4E0, 0.95);
  keyLight.position.set(3.2, 4.0, 5.2);
  scene.add(keyLight);

  const rimLight = new THREE.DirectionalLight(0xDCEAE6, 0.55);
  rimLight.position.set(-4.0, 2.0, -3.0);
  scene.add(rimLight);

  // Card dimensions matching 1080x820 aspect (~1.317)
  const cardW = 3.68;
  const cardH = 2.80;
  const cardDepth = 0.07;

  const cardGroup = new THREE.Group();
  scene.add(cardGroup);

  const bodyMat = new THREE.MeshStandardMaterial({
    color: 0xEADBC8,
    roughness: 0.52,
    metalness: 0.06,
  });
  const bodyMesh = new THREE.Mesh(
    createRoundedCardGeometry(cardW, cardH, 0.14, cardDepth),
    bodyMat
  );
  cardGroup.add(bodyMesh);

  const frontCanvas = document.createElement('canvas');
  const backCanvas = document.createElement('canvas');
  const frontTex = new THREE.CanvasTexture(frontCanvas);
  frontTex.colorSpace = THREE.SRGBColorSpace;
  frontTex.anisotropy = 8;

  const backTex = new THREE.CanvasTexture(backCanvas);
  backTex.colorSpace = THREE.SRGBColorSpace;
  backTex.anisotropy = 8;

  const faceGeo = new THREE.PlaneGeometry(cardW - 0.03, cardH - 0.03);
  const faceOffset = cardDepth / 2 + 0.028;

  const frontMesh = new THREE.Mesh(
    faceGeo,
    new THREE.MeshBasicMaterial({ map: frontTex, transparent: true })
  );
  frontMesh.position.z = faceOffset;
  cardGroup.add(frontMesh);

  const backMesh = new THREE.Mesh(
    faceGeo,
    new THREE.MeshBasicMaterial({ map: backTex, transparent: true })
  );
  backMesh.position.z = -faceOffset;
  backMesh.rotation.y = Math.PI;
  cardGroup.add(backMesh);

  // Load avatars and render initial textures
  let currentLang = document.documentElement.lang === 'vi' ? 'vi' : 'en';
  const avatars = {};

  let rafId = null;
  let isInViewport = true;

  function redrawTextures() {
    drawFrontCanvas(frontCanvas, currentLang, avatars);
    drawBackCanvas(backCanvas, currentLang, avatars);
    frontTex.needsUpdate = true;
    backTex.needsUpdate = true;
    renderSingleFrame();
  }

  AVATAR_FILES.forEach((src) => {
    const key = src.split('/').pop().replace('.png', '');
    const img = new Image();
    img.onload = () => redrawTextures();
    img.src = src;
    avatars[key] = img;
  });
  document.fonts?.ready?.then(() => redrawTextures());

  // State: angled 3D resting pose + graceful whoosh 540deg (1.5-turn) slow-settle spin
  let isFlipped = false;
  let flipStep = 0;
  let animActive = false;
  let animStart = 0;
  let animFromY = -0.25;
  let animToY = -0.25;
  const ANIM_DURATION = 1.5; // seconds: lively whoosh + slow graceful settle

  let currentRotY = -0.25;
  let currentRotX = 0.08;
  let hoverX = 0;
  let hoverY = 0;

  function easeInOutQuart(x) {
    return x < 0.5 ? 8 * x * x * x * x : 1 - Math.pow(-2 * x + 2, 4) / 2;
  }

  function triggerFlip() {
    flipStep += 1;
    isFlipped = flipStep % 2 === 1;
    canvas.setAttribute('aria-pressed', isFlipped ? 'true' : 'false');
    window.dispatchEvent(new CustomEvent('fairq:flip', { detail: { flipped: isFlipped } }));

    animFromY = currentRotY;
    const baseAngle = isFlipped ? 0.22 : -0.25;
    if (reducedMotion.matches) {
      animToY = flipStep * Math.PI + baseAngle;
      currentRotY = animToY;
      animActive = false;
      renderSingleFrame();
      return;
    }
    animToY = flipStep * Math.PI * 3 + baseAngle; // +540deg per click so it visibly whooshes & lands on opposite side
    animActive = true;
    animStart = performance.now() / 1000;
    syncLoopState();
  }

  canvas.addEventListener('click', triggerFlip);
  canvas.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault();
      triggerFlip();
    }
  });

  canvas.addEventListener('pointermove', (e) => {
    if (reducedMotion.matches) return;
    const r = canvas.getBoundingClientRect();
    const nx = ((e.clientX - r.left) / r.width) * 2 - 1;
    const ny = ((e.clientY - r.top) / r.height) * 2 - 1;
    hoverY = nx * 0.11;
    hoverX = -ny * 0.07;
    syncLoopState();
  });

  canvas.addEventListener('pointerleave', () => {
    hoverX = 0;
    hoverY = 0;
  });

  window.addEventListener('fairq:langchange', (e) => {
    currentLang = e.detail?.lang === 'vi' ? 'vi' : 'en';
    redrawTextures();
  });

  function resize() {
    const w = canvas.clientWidth;
    const h = canvas.clientHeight;
    if (!w || !h) return;
    renderer.setSize(w, h, false);
    const aspect = w / h;
    camera.aspect = aspect;
    camera.updateProjectionMatrix();

    // Ensure the full angled & flipping 3D card always fits horizontally and vertically
    const vFovRad = (camera.fov * Math.PI) / 180;
    const tanHalfV = Math.tan(vFovRad / 2);
    const neededZForHeight = (3.25 / 2) / tanHalfV;
    const neededZForWidth = (4.25 / 2) / (tanHalfV * aspect);
    camera.position.z = Math.max(5.45, neededZForHeight, neededZForWidth);
    renderSingleFrame();
  }

  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
  const clock = new THREE.Clock();

  function updateAndRender() {
    const t = clock.getElapsedTime();
    const nowSec = performance.now() / 1000;

    let whooshLift = 0;
    let whooshTiltZ = 0;
    let whooshDipX = 0;

    if (animActive) {
      const p = Math.min(1, (nowSec - animStart) / ANIM_DURATION);
      const eased = easeInOutQuart(p);
      currentRotY = animFromY + (animToY - animFromY) * eased;

      // Graceful whoosh arc: subtle lift toward viewer + gentle roll that settles cleanly
      const arc = Math.sin(Math.PI * p);
      whooshLift = arc * 0.48;
      whooshTiltZ = arc * (isFlipped ? -0.11 : 0.11);
      whooshDipX = arc * 0.07;

      if (p >= 1) {
        animActive = false;
        currentRotY = animToY;
      }
    } else {
      const baseAngleY = animToY + hoverY;
      const ease = reducedMotion.matches ? 1 : 0.08;
      currentRotY += (baseAngleY - currentRotY) * ease;
    }

    const targetX = 0.08 + hoverX + whooshDipX + (reducedMotion.matches ? 0 : Math.sin(t * 1.1) * 0.016);
    currentRotX += (targetX - currentRotX) * (reducedMotion.matches ? 1 : 0.08);

    cardGroup.rotation.y = currentRotY + (animActive ? 0 : hoverY * 0.15);
    cardGroup.rotation.x = currentRotX;
    cardGroup.rotation.z = whooshTiltZ;
    cardGroup.position.y = (reducedMotion.matches ? 0.06 : 0.06 + Math.sin(t * 1.4) * 0.028) + whooshLift * 0.18;
    cardGroup.position.z = whooshLift;

    renderer.render(scene, camera);
  }

  function renderSingleFrame() {
    updateAndRender();
  }

  function shouldAnimateContinuously() {
    return isInViewport && !document.hidden && (!reducedMotion.matches || animActive);
  }

  function stopLoop() {
    if (rafId !== null) {
      cancelAnimationFrame(rafId);
      rafId = null;
    }
  }

  function animate() {
    rafId = null;
    if (!shouldAnimateContinuously()) return;
    updateAndRender();
    rafId = requestAnimationFrame(animate);
  }

  function syncLoopState() {
    if (shouldAnimateContinuously()) {
      if (rafId === null) {
        clock.getDelta();
        rafId = requestAnimationFrame(animate);
      }
    } else {
      stopLoop();
      if (isInViewport && !document.hidden) renderSingleFrame();
    }
  }

  if (typeof IntersectionObserver !== 'undefined') {
    new IntersectionObserver((entries) => {
      isInViewport = entries[0]?.isIntersecting ?? true;
      syncLoopState();
    }, { threshold: 0.05 }).observe(canvas);
  }

  document.addEventListener('visibilitychange', syncLoopState);
  reducedMotion.addEventListener?.('change', syncLoopState);

  redrawTextures();
  resize();
  window.addEventListener('resize', resize);
  if (typeof ResizeObserver !== 'undefined') {
    new ResizeObserver(resize).observe(canvas);
  }
  syncLoopState();
}

initThreeFlipCard();
