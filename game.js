const canvas = document.getElementById("game");
const ctx = canvas.getContext("2d");
const scoreEl = document.getElementById("score");
const bestEl = document.getElementById("best");
const overlay = document.getElementById("overlay");
const startButton = document.getElementById("startButton");
const pauseButton = document.getElementById("pauseButton");
const pauseIcon = document.getElementById("pauseIcon");
const jumpButton = document.getElementById("jumpButton");
const slideButton = document.getElementById("slideButton");

const storageKey = "neon-kosu-best";
const state = {
  running: false,
  paused: false,
  gameOver: false,
  width: 0,
  height: 0,
  dpr: 1,
  groundY: 0,
  time: 0,
  lastFrame: 0,
  score: 0,
  best: Number(localStorage.getItem(storageKey) || 0),
  speed: 420,
  spawnTimer: 0,
  pickupTimer: 0,
  shake: 0,
  invincible: 0,
  obstacles: [],
  pickups: [],
  particles: [],
  lanes: [],
};

const runner = {
  x: 74,
  y: 0,
  w: 38,
  h: 64,
  vy: 0,
  onGround: true,
  sliding: false,
  slideTimer: 0,
};

bestEl.textContent = state.best;

function resize() {
  const rect = canvas.getBoundingClientRect();
  state.dpr = Math.min(window.devicePixelRatio || 1, 3);
  state.width = Math.floor(rect.width);
  state.height = Math.floor(rect.height);
  canvas.width = Math.floor(state.width * state.dpr);
  canvas.height = Math.floor(state.height * state.dpr);
  ctx.setTransform(state.dpr, 0, 0, state.dpr, 0, 0);
  state.groundY = Math.floor(state.height * 0.76);
  runner.y = Math.min(runner.y || state.groundY - runner.h, state.groundY - runner.h);
  state.lanes = Array.from({ length: 9 }, (_, i) => ({
    y: state.groundY + 16 + i * 22,
    offset: Math.random() * state.width,
    speed: 0.35 + i * 0.025,
  }));
}

function reset() {
  state.running = true;
  state.paused = false;
  state.gameOver = false;
  state.time = 0;
  state.score = 0;
  state.speed = 420;
  state.spawnTimer = 1.45;
  state.pickupTimer = 2.4;
  state.shake = 0;
  state.invincible = 0;
  state.obstacles = [];
  state.pickups = [];
  state.particles = [];
  runner.y = state.groundY - runner.h;
  runner.vy = 0;
  runner.onGround = true;
  runner.sliding = false;
  runner.slideTimer = 0;
  overlay.classList.add("hidden");
  pauseIcon.textContent = "II";
  scoreEl.textContent = "0";
  state.lastFrame = performance.now();
}

function jump() {
  if (!state.running || state.paused) return;
  if (runner.onGround) {
    runner.vy = -780;
    runner.onGround = false;
    burst(runner.x + runner.w * 0.45, runner.y + runner.h, "#22d3ee", 7);
  }
}

function slide() {
  if (!state.running || state.paused || !runner.onGround) return;
  runner.sliding = true;
  runner.slideTimer = 0.52;
  burst(runner.x + runner.w * 0.5, runner.y + runner.h, "#bef264", 5);
}

function spawnObstacle() {
  const type = Math.random() > 0.55 ? "drone" : "barrier";
  const size = Math.max(34, Math.min(54, state.width * 0.11));
  const obstacle = {
    type,
    x: state.width + 42,
    y: type === "drone" ? state.groundY - 112 : state.groundY - size,
    w: type === "drone" ? size + 18 : size,
    h: type === "drone" ? 34 : size,
    passed: false,
  };
  state.obstacles.push(obstacle);
}

function spawnPickup() {
  state.pickups.push({
    x: state.width + 40,
    y: state.groundY - 150 - Math.random() * 80,
    r: 12,
    phase: Math.random() * Math.PI * 2,
  });
}

function burst(x, y, color, count) {
  for (let i = 0; i < count; i += 1) {
    state.particles.push({
      x,
      y,
      vx: (Math.random() - 0.5) * 220,
      vy: -80 - Math.random() * 180,
      life: 0.42 + Math.random() * 0.22,
      color,
    });
  }
}

function update(dt) {
  if (!state.running || state.paused) return;
  state.time += dt;
  state.speed += dt * 9.5;
  state.score += dt * state.speed * 0.035;
  state.invincible = Math.max(0, state.invincible - dt);
  state.shake = Math.max(0, state.shake - dt * 18);
  scoreEl.textContent = String(Math.floor(state.score));

  runner.vy += 2100 * dt;
  runner.y += runner.vy * dt;
  if (runner.y >= state.groundY - runner.h) {
    runner.y = state.groundY - runner.h;
    runner.vy = 0;
    runner.onGround = true;
  }
  if (runner.slideTimer > 0) {
    runner.slideTimer -= dt;
    if (runner.slideTimer <= 0) runner.sliding = false;
  }

  state.spawnTimer -= dt;
  if (state.spawnTimer <= 0) {
    spawnObstacle();
    state.spawnTimer = Math.max(0.62, 1.35 - state.time * 0.012) + Math.random() * 0.48;
  }

  state.pickupTimer -= dt;
  if (state.pickupTimer <= 0) {
    spawnPickup();
    state.pickupTimer = 3 + Math.random() * 2.2;
  }

  for (const obstacle of state.obstacles) {
    obstacle.x -= state.speed * dt;
    if (!obstacle.passed && obstacle.x + obstacle.w < runner.x) {
      obstacle.passed = true;
      state.score += 25;
    }
  }
  state.obstacles = state.obstacles.filter((obstacle) => obstacle.x + obstacle.w > -80);

  for (const pickup of state.pickups) {
    pickup.x -= state.speed * dt;
    pickup.phase += dt * 8;
  }
  state.pickups = state.pickups.filter((pickup) => pickup.x + pickup.r > -40);

  for (const particle of state.particles) {
    particle.x += particle.vx * dt;
    particle.y += particle.vy * dt;
    particle.vy += 680 * dt;
    particle.life -= dt;
  }
  state.particles = state.particles.filter((particle) => particle.life > 0);

  checkCollisions();
}

function runnerBox() {
  const slideDrop = runner.sliding ? 24 : 0;
  return {
    x: runner.x + 8,
    y: runner.y + 8 + slideDrop,
    w: runner.w - 14,
    h: runner.h - 12 - slideDrop,
  };
}

function intersects(a, b) {
  return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
}

function checkCollisions() {
  const box = runnerBox();
  for (const obstacle of state.obstacles) {
    if (intersects(box, obstacle) && state.invincible <= 0) {
      endGame();
      return;
    }
  }

  for (const pickup of state.pickups) {
    const dx = box.x + box.w / 2 - pickup.x;
    const dy = box.y + box.h / 2 - pickup.y;
    if (Math.hypot(dx, dy) < pickup.r + Math.max(box.w, box.h) * 0.34) {
      const burstX = pickup.x;
      const burstY = pickup.y;
      pickup.x = -100;
      state.score += 140;
      state.invincible = 1.5;
      burst(burstX, burstY, "#bef264", 14);
    }
  }
}

function endGame() {
  state.running = false;
  state.gameOver = true;
  state.shake = 8;
  burst(runner.x + runner.w / 2, runner.y + runner.h / 2, "#fb7185", 18);
  const finalScore = Math.floor(state.score);
  if (finalScore > state.best) {
    state.best = finalScore;
    localStorage.setItem(storageKey, String(state.best));
    bestEl.textContent = String(state.best);
  }
  overlay.classList.remove("hidden");
  overlay.querySelector("p").textContent = "OYUN BİTTİ";
  overlay.querySelector("h1").textContent = `${finalScore} skor`;
  startButton.textContent = "Tekrar Oyna";
}

function togglePause() {
  if (!state.running || state.gameOver) return;
  state.paused = !state.paused;
  pauseIcon.textContent = state.paused ? "▶" : "II";
  if (!state.paused) state.lastFrame = performance.now();
}

function drawBackground() {
  const sky = ctx.createLinearGradient(0, 0, 0, state.height);
  sky.addColorStop(0, "#12223f");
  sky.addColorStop(0.56, "#101827");
  sky.addColorStop(1, "#07111f");
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, state.width, state.height);

  ctx.save();
  ctx.globalAlpha = 0.45;
  ctx.fillStyle = "#22d3ee";
  for (let i = 0; i < 28; i += 1) {
    const x = (i * 83 - state.time * 18) % (state.width + 90);
    const y = 72 + ((i * 47) % Math.max(120, state.groundY - 120));
    ctx.fillRect(x, y, 2, 2);
  }
  ctx.restore();

  drawCityLayer(0.18, 0.35, "#16233a", 72);
  drawCityLayer(0.34, 0.58, "#0b1425", 108);
}

function drawCityLayer(speedFactor, alpha, color, baseHeight) {
  ctx.save();
  ctx.globalAlpha = alpha;
  ctx.fillStyle = color;
  const block = 54;
  const offset = (state.time * state.speed * speedFactor) % block;
  for (let x = -block - offset; x < state.width + block; x += block) {
    const h = baseHeight + ((x * 17) % 70);
    ctx.fillRect(x, state.groundY - h, block - 10, h);
    ctx.fillStyle = "rgba(34, 211, 238, 0.25)";
    ctx.fillRect(x + 12, state.groundY - h + 18, 14, 3);
    ctx.fillRect(x + 30, state.groundY - h + 44, 10, 3);
    ctx.fillStyle = color;
  }
  ctx.restore();
}

function drawGround() {
  ctx.fillStyle = "#07111f";
  ctx.fillRect(0, state.groundY, state.width, state.height - state.groundY);
  ctx.strokeStyle = "#22d3ee";
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(0, state.groundY + 1);
  ctx.lineTo(state.width, state.groundY + 1);
  ctx.stroke();

  for (const lane of state.lanes) {
    ctx.strokeStyle = "rgba(148, 163, 184, 0.22)";
    ctx.lineWidth = 1;
    ctx.beginPath();
    const offset = (lane.offset - state.time * state.speed * lane.speed) % 72;
    for (let x = offset - 72; x < state.width + 72; x += 72) {
      ctx.moveTo(x, lane.y);
      ctx.lineTo(x + 28, lane.y);
    }
    ctx.stroke();
  }
}

function roundRect(x, y, w, h, r) {
  ctx.beginPath();
  ctx.roundRect(x, y, w, h, r);
  ctx.fill();
}

function drawRunner() {
  const bodyH = runner.sliding ? 38 : runner.h;
  const bodyY = runner.sliding ? runner.y + runner.h - bodyH : runner.y;
  const runCycle = runner.onGround ? Math.sin(state.time * 18) : 0;
  const fur = "#f8fafc";
  const furShadow = "#d9e7ef";
  const accent = "#fb7185";
  const eye = "#0f172a";
  ctx.save();
  if (state.invincible > 0 && Math.floor(state.time * 16) % 2 === 0) ctx.globalAlpha = 0.55;

  ctx.strokeStyle = fur;
  ctx.lineWidth = 7;
  ctx.lineCap = "round";
  ctx.beginPath();
  ctx.moveTo(runner.x + 6, bodyY + bodyH - 24);
  ctx.quadraticCurveTo(runner.x - 18, bodyY + bodyH - 42, runner.x + 2, bodyY + bodyH - 54);
  ctx.stroke();

  ctx.fillStyle = furShadow;
  roundRect(runner.x + 3, bodyY + 23, runner.w - 4, bodyH - 24, 12);
  ctx.fillStyle = fur;
  roundRect(runner.x + 1, bodyY + 17, runner.w - 5, bodyH - 23, 13);

  ctx.fillStyle = fur;
  ctx.beginPath();
  ctx.moveTo(runner.x + 9, bodyY + 19);
  ctx.lineTo(runner.x + 13, bodyY + 2);
  ctx.lineTo(runner.x + 22, bodyY + 18);
  ctx.closePath();
  ctx.fill();
  ctx.beginPath();
  ctx.moveTo(runner.x + 25, bodyY + 18);
  ctx.lineTo(runner.x + 34, bodyY + 3);
  ctx.lineTo(runner.x + 36, bodyY + 22);
  ctx.closePath();
  ctx.fill();

  ctx.fillStyle = accent;
  ctx.beginPath();
  ctx.moveTo(runner.x + 12, bodyY + 15);
  ctx.lineTo(runner.x + 14, bodyY + 8);
  ctx.lineTo(runner.x + 18, bodyY + 16);
  ctx.closePath();
  ctx.fill();
  ctx.beginPath();
  ctx.moveTo(runner.x + 29, bodyY + 16);
  ctx.lineTo(runner.x + 33, bodyY + 9);
  ctx.lineTo(runner.x + 34, bodyY + 18);
  ctx.closePath();
  ctx.fill();

  ctx.fillStyle = fur;
  roundRect(runner.x + 4, bodyY + 9, runner.w - 2, 30, 12);
  ctx.fillStyle = eye;
  ctx.fillRect(runner.x + 25, bodyY + 21, 4, 5);
  ctx.fillRect(runner.x + 35, bodyY + 21, 4, 5);
  ctx.fillStyle = accent;
  ctx.beginPath();
  ctx.moveTo(runner.x + 32, bodyY + 27);
  ctx.lineTo(runner.x + 35, bodyY + 30);
  ctx.lineTo(runner.x + 29, bodyY + 30);
  ctx.closePath();
  ctx.fill();

  ctx.strokeStyle = "rgba(15, 23, 42, 0.8)";
  ctx.lineWidth = 1.3;
  ctx.beginPath();
  ctx.moveTo(runner.x + 28, bodyY + 31);
  ctx.lineTo(runner.x + 15, bodyY + 28);
  ctx.moveTo(runner.x + 28, bodyY + 34);
  ctx.lineTo(runner.x + 15, bodyY + 35);
  ctx.moveTo(runner.x + 36, bodyY + 31);
  ctx.lineTo(runner.x + 48, bodyY + 27);
  ctx.moveTo(runner.x + 36, bodyY + 34);
  ctx.lineTo(runner.x + 49, bodyY + 35);
  ctx.stroke();

  ctx.fillStyle = "#bef264";
  const legY = bodyY + bodyH - 4;
  roundRect(runner.x + 8, legY, 8, 13 + runCycle * 2, 4);
  roundRect(runner.x + 25, legY - runCycle * 4, 8, 13, 4);
  ctx.restore();
}

function drawObstacles() {
  for (const obstacle of state.obstacles) {
    if (obstacle.type === "drone") {
      ctx.fillStyle = "#fb7185";
      roundRect(obstacle.x, obstacle.y, obstacle.w, obstacle.h, 8);
      ctx.fillStyle = "#0f172a";
      ctx.fillRect(obstacle.x + 10, obstacle.y + 11, obstacle.w - 20, 5);
      ctx.strokeStyle = "rgba(251, 113, 133, 0.55)";
      ctx.beginPath();
      ctx.arc(obstacle.x + obstacle.w / 2, obstacle.y + obstacle.h / 2, 26, 0, Math.PI * 2);
      ctx.stroke();
    } else {
      ctx.fillStyle = "#f97316";
      roundRect(obstacle.x, obstacle.y, obstacle.w, obstacle.h, 7);
      ctx.fillStyle = "rgba(15, 23, 42, 0.45)";
      ctx.fillRect(obstacle.x + 7, obstacle.y + 8, obstacle.w - 14, 7);
      ctx.fillRect(obstacle.x + 7, obstacle.y + obstacle.h - 14, obstacle.w - 14, 6);
    }
  }
}

function drawPickups() {
  for (const pickup of state.pickups) {
    const y = pickup.y + Math.sin(pickup.phase) * 7;
    ctx.save();
    ctx.translate(pickup.x, y);
    ctx.rotate(state.time * 3);
    ctx.fillStyle = "#bef264";
    ctx.beginPath();
    ctx.moveTo(0, -pickup.r);
    ctx.lineTo(pickup.r, 0);
    ctx.lineTo(0, pickup.r);
    ctx.lineTo(-pickup.r, 0);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
}

function drawParticles() {
  for (const particle of state.particles) {
    ctx.globalAlpha = Math.max(0, particle.life * 1.8);
    ctx.fillStyle = particle.color;
    ctx.fillRect(particle.x, particle.y, 4, 4);
    ctx.globalAlpha = 1;
  }
}

function drawPaused() {
  if (!state.paused) return;
  ctx.fillStyle = "rgba(7, 17, 31, 0.52)";
  ctx.fillRect(0, 0, state.width, state.height);
  ctx.fillStyle = "#f8fafc";
  ctx.font = "900 34px ui-rounded, system-ui";
  ctx.textAlign = "center";
  ctx.fillText("Duraklatıldı", state.width / 2, state.height / 2);
}

function draw() {
  ctx.save();
  if (state.shake > 0) {
    ctx.translate((Math.random() - 0.5) * state.shake, (Math.random() - 0.5) * state.shake);
  }
  drawBackground();
  drawGround();
  drawPickups();
  drawObstacles();
  drawRunner();
  drawParticles();
  ctx.restore();
  drawPaused();
}

function frame(now) {
  const dt = Math.min(0.033, (now - state.lastFrame) / 1000 || 0);
  state.lastFrame = now;
  update(dt);
  draw();
  requestAnimationFrame(frame);
}

function primaryAction() {
  if (!state.running || state.gameOver) {
    overlay.querySelector("p").textContent = "NEON KOSU";
    overlay.querySelector("h1").textContent = "iPhone Endless Runner";
    startButton.textContent = "Başla";
    reset();
    return;
  }
  jump();
}

startButton.addEventListener("click", primaryAction);
pauseButton.addEventListener("click", togglePause);
jumpButton.addEventListener("pointerdown", jump);
slideButton.addEventListener("pointerdown", slide);
window.addEventListener("pointerdown", (event) => {
  if (event.target.closest("button")) return;
  primaryAction();
});
window.addEventListener("keydown", (event) => {
  if (event.code === "Space" || event.code === "ArrowUp") {
    event.preventDefault();
    primaryAction();
  }
  if (event.code === "ArrowDown") {
    event.preventDefault();
    slide();
  }
  if (event.code === "KeyP") togglePause();
});
window.addEventListener("resize", resize);

resize();
draw();
requestAnimationFrame(frame);
