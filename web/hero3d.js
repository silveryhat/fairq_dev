import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const SLAT_PALETTES = {
  warm_oak:   { slat: 0xCC9C6C, back: 0x8F633B },
  space_gray: { slat: 0x60646C, back: 0x363A40 },
  sage_green: { slat: 0x5E7A74, back: 0x364842 },
  warm_beige: { slat: 0xD9CEC1, back: 0x9C8E7E },
};

function makeOakFloorTexture() {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 512;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#DFC097';
  ctx.fillRect(0, 0, 512, 512);

  const plankH = 64;
  const tones = ['#E3C59D', '#D9B68B', '#E7CCA7', '#D4AF83'];
  for (let row = 0; row < 8; row++) {
    const y = row * plankH;
    const offset = (row % 2) * 128;
    for (let col = -1; col < 3; col++) {
      const x = col * 256 + offset;
      ctx.fillStyle = tones[(row * 3 + col + 4) % tones.length];
      ctx.fillRect(x, y, 256, plankH);
      // Subtle wood grain
      ctx.strokeStyle = 'rgba(130, 92, 58, 0.08)';
      ctx.lineWidth = 1.5;
      for (let g = 8; g < plankH; g += 14) {
        ctx.beginPath();
        ctx.moveTo(x, y + g);
        ctx.bezierCurveTo(x + 80, y + g - 2, x + 170, y + g + 2, x + 256, y + g);
        ctx.stroke();
      }
      ctx.strokeStyle = 'rgba(74, 53, 40, 0.18)';
      ctx.lineWidth = 1.5;
      ctx.strokeRect(x, y, 256, plankH);
    }
  }

  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(2.2, 2.0);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function makeSpaWaterTexture() {
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 256;
  const ctx = c.getContext('2d');
  const grad = ctx.createRadialGradient(128, 128, 12, 128, 128, 128);
  grad.addColorStop(0, '#B9ECF6');
  grad.addColorStop(0.55, '#89D5E6');
  grad.addColorStop(1, '#6AC2D8');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 256, 256);

  ctx.strokeStyle = 'rgba(255, 255, 255, 0.55)';
  ctx.lineWidth = 3;
  [36, 70, 102].forEach((r) => {
    ctx.beginPath();
    ctx.arc(128, 128, r, 0.2, Math.PI * 1.45);
    ctx.stroke();
  });

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function initHero3D() {
  const canvas = document.getElementById('hero-3d-canvas');
  const loaderEl = document.getElementById('hero-3d-loader');
  if (!canvas) return;

  const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.06;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();

  const camera = new THREE.PerspectiveCamera(30, 4 / 3.25, 0.1, 40);
  camera.position.set(4.95, 3.9, 5.15);

  const controls = new OrbitControls(camera, canvas);
  controls.enableDamping = true;
  controls.dampingFactor = 0.06;
  controls.enableZoom = false;
  controls.enablePan = false;
  controls.target.set(0.05, 0.40, 0.05);
  controls.minPolarAngle = Math.PI * 0.22;
  controls.maxPolarAngle = Math.PI * 0.43;
  controls.minAzimuthAngle = Math.PI * 0.06;
  controls.maxAzimuthAngle = Math.PI * 0.46;

  // Warm Spa Lighting Rig
  const hemi = new THREE.HemisphereLight(0xFFF9EE, 0xD6BFA3, 1.15);
  scene.add(hemi);

  const sun = new THREE.DirectionalLight(0xFFF1D6, 1.85);
  sun.position.set(-4.2, 6.2, 3.8);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  sun.shadow.camera.near = 1;
  sun.shadow.camera.far = 16;
  const d = 3.2;
  sun.shadow.camera.left = -d;
  sun.shadow.camera.right = d;
  sun.shadow.camera.top = d;
  sun.shadow.camera.bottom = -d;
  sun.shadow.bias = -0.0005;
  scene.add(sun);

  const fill = new THREE.DirectionalLight(0xDCEAE6, 0.52);
  fill.position.set(4.0, 2.5, 4.0);
  scene.add(fill);

  // Diorama Root Group
  const diorama = new THREE.Group();
  scene.add(diorama);

  const roomW = 3.3;
  const roomD = 2.9;
  const wallH = 1.95;
  const wallT = 0.14;
  const slabH = 0.18;

  // 1. Floor Slab + Oak Top
  const floorTopMat = new THREE.MeshStandardMaterial({
    map: makeOakFloorTexture(),
    roughness: 0.72,
    metalness: 0.02,
  });
  const slabSideMat = new THREE.MeshStandardMaterial({ color: 0xC49A6C, roughness: 0.8 });
  const floorMesh = new THREE.Mesh(
    new THREE.BoxGeometry(roomW, slabH, roomD),
    [slabSideMat, slabSideMat, floorTopMat, slabSideMat, slabSideMat, slabSideMat]
  );
  floorMesh.position.set(0, -slabH / 2, 0);
  floorMesh.receiveShadow = true;
  diorama.add(floorMesh);

  // 2. Left Back Wall (Cream Plaster + Sunlit Window + Baseboard)
  const creamWallMat = new THREE.MeshStandardMaterial({ color: 0xFFF9EE, roughness: 0.88 });
  const wallEdgeMat = new THREE.MeshStandardMaterial({ color: 0xE4D7C4, roughness: 0.85 });
  const leftWall = new THREE.Mesh(
    new THREE.BoxGeometry(wallT, wallH, roomD + wallT),
    [creamWallMat, wallEdgeMat, wallEdgeMat, wallEdgeMat, wallEdgeMat, wallEdgeMat]
  );
  leftWall.position.set(-roomW / 2 - wallT / 2, wallH / 2 - slabH * 0.01, -wallT / 2);
  leftWall.receiveShadow = true;
  leftWall.castShadow = true;
  diorama.add(leftWall);

  // Sunlit Window on Left Wall
  const frameMat = new THREE.MeshStandardMaterial({ color: 0xC69A6B, roughness: 0.65 });
  const windowGlassMat = new THREE.MeshBasicMaterial({ color: 0xFFF4D4 });
  const winGroup = new THREE.Group();
  const winGlass = new THREE.Mesh(new THREE.PlaneGeometry(0.92, 1.05), windowGlassMat);
  winGlass.rotation.y = Math.PI / 2;
  winGroup.add(winGlass);
  // Frame bars
  const hBarGeo = new THREE.BoxGeometry(0.05, 0.055, 0.98);
  const vBarGeo = new THREE.BoxGeometry(0.05, 1.1, 0.055);
  [-0.53, 0, 0.53].forEach((y) => {
    const bar = new THREE.Mesh(hBarGeo, frameMat);
    bar.position.y = y;
    winGroup.add(bar);
  });
  [-0.47, 0, 0.47].forEach((z) => {
    const bar = new THREE.Mesh(vBarGeo, frameMat);
    bar.position.z = z;
    winGroup.add(bar);
  });
  winGroup.position.set(-roomW / 2 + 0.015, 1.12, 0.35);
  diorama.add(winGroup);

  // Soft Warm Sunbeam Floor Patch
  const sunbeamGeo = new THREE.PlaneGeometry(1.75, 0.92);
  const sunbeamMat = new THREE.MeshBasicMaterial({
    color: 0xFFE8A8,
    transparent: true,
    opacity: 0.24,
    depthWrite: false,
  });
  const sunbeam = new THREE.Mesh(sunbeamGeo, sunbeamMat);
  sunbeam.rotation.x = -Math.PI / 2;
  sunbeam.position.set(-0.72, 0.004, 0.45);
  diorama.add(sunbeam);

  // 3. Right Back Wall (Backboard + 26 Real 3D Slats, Live-Tintable!)
  const slatBackMat = new THREE.MeshStandardMaterial({ color: SLAT_PALETTES.warm_oak.back, roughness: 0.85 });
  const slatBarMat = new THREE.MeshStandardMaterial({ color: SLAT_PALETTES.warm_oak.slat, roughness: 0.62 });

  const rightWall = new THREE.Mesh(
    new THREE.BoxGeometry(roomW, wallH, wallT),
    [wallEdgeMat, wallEdgeMat, wallEdgeMat, wallEdgeMat, slatBackMat, wallEdgeMat]
  );
  rightWall.position.set(0, wallH / 2, -roomD / 2 - wallT / 2);
  rightWall.receiveShadow = true;
  rightWall.castShadow = true;
  diorama.add(rightWall);

  const slatCount = 26;
  const slatGeo = new THREE.BoxGeometry(0.072, wallH - 0.04, 0.04);
  for (let i = 0; i < slatCount; i++) {
    const frac = (i + 0.5) / slatCount;
    const slat = new THREE.Mesh(slatGeo, slatBarMat);
    slat.position.set(-roomW / 2 + frac * roomW, wallH / 2, -roomD / 2 + 0.018);
    slat.castShadow = true;
    slat.receiveShadow = true;
    diorama.add(slat);
  }

  // 4. Wall Sconce Lamps on Slatted Wall
  const brassMat = new THREE.MeshStandardMaterial({ color: 0xD2A95E, roughness: 0.32, metalness: 0.65 });
  const shadeMat = new THREE.MeshStandardMaterial({
    color: 0xFFF7E2,
    emissive: 0xFFE3A1,
    emissiveIntensity: 0.85,
    roughness: 0.4,
  });
  [-0.78, 0.78].forEach((sx) => {
    const sconce = new THREE.Group();
    const mount = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.055, 0.03, 16), brassMat);
    mount.rotation.x = Math.PI / 2;
    sconce.add(mount);

    const shade = new THREE.Mesh(new THREE.ConeGeometry(0.095, 0.13, 18, 1, false), shadeMat);
    shade.position.set(0, -0.05, 0.11);
    sconce.add(shade);

    const glow = new THREE.PointLight(0xFFE4A3, 0.65, 2.4, 2);
    glow.position.set(0, -0.14, 0.16);
    sconce.add(glow);

    sconce.position.set(sx, 1.56, -roomD / 2 + 0.05);
    diorama.add(sconce);
  });

  // 5. Animated Turquoise Water Surface for the Pedicure Basin
  const waterTex = makeSpaWaterTexture();
  const spaWater = new THREE.Mesh(
    new THREE.CircleGeometry(0.24, 24),
    new THREE.MeshStandardMaterial({
      map: waterTex,
      roughness: 0.18,
      metalness: 0.08,
      transparent: true,
      opacity: 0.92,
    })
  );
  spaWater.rotation.x = -Math.PI / 2;
  spaWater.position.set(0.62, 0.34, -0.12);
  diorama.add(spaWater);

  // 6. Floating Sunlit Dust Motes
  const moteCount = 26;
  const motePositions = new Float32Array(moteCount * 3);
  for (let i = 0; i < moteCount; i++) {
    motePositions[i * 3] = -1.3 + Math.random() * 2.5;
    motePositions[i * 3 + 1] = 0.25 + Math.random() * 1.45;
    motePositions[i * 3 + 2] = -0.9 + Math.random() * 1.9;
  }
  const moteGeo = new THREE.BufferGeometry();
  moteGeo.setAttribute('position', new THREE.BufferAttribute(motePositions, 3));
  const moteMat = new THREE.PointsMaterial({
    color: 0xFFE9AE,
    size: 0.036,
    transparent: true,
    opacity: 0.65,
  });
  const motes = new THREE.Points(moteGeo, moteMat);
  diorama.add(motes);

  // 7. Load Real FairQ Decimated 3D Furniture GLBs
  const gltfLoader = new GLTFLoader();
  const modelSpecs = [
    { file: 'assets/models/pedicure_chair_basin.glb', pos: [0.62, 0.0, -0.58], rotY: 0.0, scale: 1.0 },
    { file: 'assets/models/nail_desk_unit.glb',       pos: [-0.62, 0.0, 0.42], rotY: Math.PI * 0.5, scale: 0.96 },
    { file: 'assets/models/nail_client_chair.glb',    pos: [-0.14, 0.0, 0.42], rotY: -Math.PI * 0.5, scale: 0.96 },
  ];

  let loadedCount = 0;
  const onOneDone = () => {
    loadedCount++;
    if (loadedCount >= modelSpecs.length && loaderEl) {
      loaderEl.classList.add('is-hidden');
    }
  };

  modelSpecs.forEach((spec) => {
    gltfLoader.load(
      spec.file,
      (gltf) => {
        const root = gltf.scene;
        root.position.set(...spec.pos);
        root.rotation.y = spec.rotY;
        root.scale.setScalar(spec.scale);
        root.traverse((obj) => {
          if (obj.isMesh) {
            obj.castShadow = true;
            obj.receiveShadow = true;
          }
        });
        diorama.add(root);
        onOneDone();
      },
      undefined,
      () => onOneDone()
    );
  });

  // Wall Slat Swatch Switcher on the 3D Stage
  const swatchBtns = document.querySelectorAll('.swatch-btn[data-slat]');
  swatchBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      const key = btn.dataset.slat;
      const pal = SLAT_PALETTES[key];
      if (!pal) return;
      slatBarMat.color.setHex(pal.slat);
      slatBackMat.color.setHex(pal.back);
      swatchBtns.forEach((b) => b.classList.toggle('is-active', b === btn));
    });
  });

  // Sync hero 3D wall slats when user changes Wall Slats in the Live Demo too
  const demoSlatSelect = document.getElementById('demo-wall-slats');
  if (demoSlatSelect) {
    demoSlatSelect.addEventListener('change', () => {
      const pal = SLAT_PALETTES[demoSlatSelect.value];
      if (!pal) return;
      slatBarMat.color.setHex(pal.slat);
      slatBackMat.color.setHex(pal.back);
      swatchBtns.forEach((b) => b.classList.toggle('is-active', b.dataset.slat === demoSlatSelect.value));
    });
  }

  // Responsive ResizeObserver
  const resize = () => {
    const rect = canvas.parentElement.getBoundingClientRect();
    const w = Math.max(240, Math.floor(rect.width));
    const h = Math.max(200, Math.floor(rect.height));
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h, false);
  };
  resize();
  new ResizeObserver(resize).observe(canvas.parentElement);

  // Pause rendering when scrolled out of view
  let isVisible = true;
  new IntersectionObserver((entries) => {
    isVisible = entries[0]?.isIntersecting ?? true;
  }, { threshold: 0.05 }).observe(canvas);

  let isDragging = false;
  controls.addEventListener('start', () => { isDragging = true; });
  controls.addEventListener('end', () => { isDragging = false; });

  const clock = new THREE.Clock();
  function animate() {
    requestAnimationFrame(animate);
    if (!isVisible) return;
    const t = clock.getElapsedTime();

    if (!prefersReducedMotion) {
      if (!isDragging) {
        diorama.rotation.y = Math.sin(t * 0.28) * 0.075;
      }
      spaWater.rotation.z = t * 0.35;
      spaWater.position.y = 0.34 + Math.sin(t * 2.2) * 0.004;
      motes.position.y = Math.sin(t * 0.6) * 0.04;
    }

    controls.update();
    renderer.render(scene, camera);
  }
  animate();
}

initHero3D();
