import { exec as ksuExec, toast, getPackagesInfo } from 'kernelsu';
import { CardSwap } from './card-swap.js';
import { LiquidToggle } from './liquid-toggle.js';
const modeCardSwap = CardSwap();

/* === PATHS SESUAI customize.sh & module.prop === */
const MODULE_DIR = "/data/adb/modules/project_oblivion";
const CONF_DIR = "/data/adb/project_oblivion";
const CONFIG_FILE_PATH = `${CONF_DIR}/config.prop`;
const GAMELIST_PATH = `${CONF_DIR}/gamelist.txt`;
const BLACKLIST_PATH = `${CONF_DIR}/blacklist.txt`;
const WHITELIST_PATH = `${CONF_DIR}/whitelist.txt`;
const SERVICE_FILE_PATH = `${MODULE_DIR}/service.sh`;

/* === BUILT-IN CASTLE OBLIVION VECTOR BANNER (SVG DATA URI) === */
const CASTLE_OBLIVION_SVG = `
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 320" width="800" height="320">
  <defs>
    <linearGradient id="sky" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#070B16"/>
      <stop offset="50%" stop-color="#111C33"/>
      <stop offset="100%" stop-color="#1C2847"/>
    </linearGradient>
    <linearGradient id="spire" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFFFFF"/>
      <stop offset="55%" stop-color="#CBD8F0"/>
      <stop offset="100%" stop-color="#5B729E" stop-opacity="0.25"/>
    </linearGradient>
    <linearGradient id="cyanGlow" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#5CE1E6" stop-opacity="0"/>
      <stop offset="50%" stop-color="#5CE1E6" stop-opacity="0.85"/>
      <stop offset="100%" stop-color="#F5C869" stop-opacity="0"/>
    </linearGradient>
    <radialGradient id="halo" cx="50%" cy="45%" r="48%">
      <stop offset="0%" stop-color="#5CE1E6" stop-opacity="0.28"/>
      <stop offset="60%" stop-color="#8B5CF6" stop-opacity="0.08"/>
      <stop offset="100%" stop-color="#070B16" stop-opacity="0"/>
    </radialGradient>
  </defs>

  <rect width="800" height="320" fill="url(#sky)"/>
  <circle cx="560" cy="145" r="220" fill="url(#halo)"/>

  <g transform="translate(560,150)" fill="none" stroke="#5CE1E6" stroke-opacity="0.24">
    <circle r="108" stroke-width="1.5" stroke-dasharray="6 6"/>
    <circle r="86" stroke-width="1"/>
    <polygon points="0,-96 83,48 -83,48" stroke-width="1"/>
    <polygon points="0,96 83,-48 -83,-48" stroke-width="1"/>
  </g>

  <g fill="url(#spire)">
    <polygon points="560,28 538,145 524,320 596,320 582,145"/>
    <polygon points="560,16 553,42 567,42" fill="#F5C869"/>
    <polygon points="492,72 478,165 468,320 516,320 506,165" opacity="0.85"/>
    <polygon points="438,118 426,195 418,320 458,320 450,195" opacity="0.65"/>
    <polygon points="628,72 614,165 604,320 652,320 642,165" opacity="0.85"/>
    <polygon points="682,118 670,195 662,320 702,320 694,195" opacity="0.65"/>
  </g>

  <!-- Floating Memory Cards -->
  <g transform="translate(665,78) rotate(14)">
    <rect x="0" y="0" width="44" height="64" rx="6" fill="#131B2E" stroke="#F5C869" stroke-width="1.8"/>
    <rect x="5" y="5" width="34" height="54" rx="3" fill="none" stroke="#5CE1E6" stroke-opacity="0.45" stroke-width="1"/>
    <path d="M22 21l3 6 6-2-4 5 4 5-6-2-3 6-3-6-6 2 4-5-4-5 6 2 3-6z" fill="#F5C869"/>
  </g>
  <g transform="translate(425,62) rotate(-16)">
    <rect x="0" y="0" width="38" height="56" rx="5" fill="#131B2E" stroke="#5CE1E6" stroke-width="1.5"/>
    <path d="M12 33h14v2H12v-2zm0-2l-1-7 4 3 4-5 4 5 4-3-1 7H12z" fill="#5CE1E6"/>
  </g>

  <g fill="#FFFFFF" opacity="0.75">
    <circle cx="95" cy="65" r="1.5"/><circle cx="210" cy="48" r="2"/><circle cx="340" cy="82" r="1.5"/>
    <circle cx="745" cy="58" r="2"/><circle cx="715" cy="215" r="1.5"/><circle cx="385" cy="240" r="1.8"/>
  </g>

  <g transform="translate(36, 132)">
    <path d="M0 14h22v2.5H0V14zm0-2.5L-1.5 2l6.5 4.8L11 -1l6 7.8L23.5 2 22 11.5H0z" fill="#F5C869" transform="translate(2, -16)"/>
    <text x="34" y="-2" fill="#F5C869" font-family="sans-serif" font-size="13" font-weight="700" letter-spacing="3">CASTLE OBLIVION // 忘却の城</text>
    <text x="0" y="42" fill="#FFFFFF" font-family="sans-serif" font-size="37" font-weight="800" letter-spacing="1.5">PROJECT OBLIVION</text>
    <rect x="0" y="56" width="340" height="2" fill="url(#cyanGlow)"/>
    <text x="0" y="82" fill="#CBD8F0" font-family="sans-serif" font-size="15" font-weight="500" letter-spacing="1">MediaTek Kernel &amp; Memory Deck Engine</text>
  </g>
</svg>
`.trim();

const DEFAULT_BANNER_SRC = "data:image/svg+xml;utf8," + encodeURIComponent(CASTLE_OBLIVION_SVG);

/* === I18N === */
let currentTranslations = {};
const tt = (key, fallback) => currentTranslations[key] || fallback;
const LANG_NAMES = { en: 'English', id: 'Bahasa Indonesia'};

const HOME_TITLE = 'Project Oblivion';
let currentNav = null;
function setHeaderTitle(text) {
  const small = document.getElementById('bar-title-small');
  const large = document.getElementById('bar-title-large');
  if (small) small.textContent = text;
  if (large) large.textContent = text;
}

const infoContentFallback = {
  mode: { title: "Operation Mode", text: "Auto: Triggers performance & Big-Core pinning only when a game in gamelist.txt is active.\nPerformance: Locks maximum performance profile continuously.\nPowersave: Limits frequencies to conserve battery." },
  ramLock: { title: "Manual DDR / RAM Lock", text: "Locks DRAM/DDR memory controller frequency to prevent bandwidth drops during heavy 3D gaming." },
  liteMode: { title: "Lite Mode", text: "Applies lighter CPU/GPU governor tuning while preserving thermal headroom for daily usage." },
  thermalOff: { title: "Disable Thermal While Gaming", text: "Stops thermal throttling while a game is running. The phone can get very hot, which wears or swells the battery. Failsafe restores it at battery 48°C or CPU 95°C." },
  netTweak: { title: "Network Tweak", text: "Uses BBR congestion control while gaming, only if the kernel provides it." },
  renderer: { title: "UI Renderer", text: "Renderer for Android UI. Does not change the API a game itself uses. Reopen apps to apply; switch back if you see glitches." },
  autoScan: { title: "Auto Game Detection", text: "Automatically scans newly installed games and adds them to gamelist.txt (respecting blacklist.txt)." },
  autoDnd: { title: "Auto Do Not Disturb", text: "Automatically enables Do Not Disturb mode while a linked game is in the foreground." },
  killBg: { title: "Kill Background Apps", text: "Frees up RAM by stopping non-essential background apps while protecting apps in whitelist.txt." },
  ioSched: { title: "I/O Scheduler", text: "Selects the block storage queue scheduler (e.g., mq-deadline, bfq, kyber, none) for faster asset loading." },
  zramAlgo: { title: "ZRAM Algorithm", text: "Sets ZRAM swap compression algorithm (e.g., lz4, zstd, lzo-rle). LZ4 offers lowest latency for gaming." },
  zramSize: { title: "ZRAM Capacity", text: "Configures ZRAM swap size in megabytes. Set to Default (0 MB) to keep stock kernel size." }
};

async function loadLanguage(lang) {
  try {
    const response = await fetch(`assets/lang/${lang}.json`);
    if (!response.ok) throw new Error("Translation not found");
    currentTranslations = await response.json();
    localStorage.setItem('po_lang', lang);
    applyTranslations();
    updateLanguageUI(lang);
  } catch(e) {}
}

function applyTranslations() {
  document.querySelectorAll('[data-i18n]').forEach(el => {
    const key = el.getAttribute('data-i18n');
    if (currentTranslations[key]) {
      if (el.tagName === 'INPUT' && el.type === 'text') el.placeholder = currentTranslations[key];
      else el.innerHTML = currentTranslations[key];
    }
  });
}

function updateLanguageUI(lang) {
  const dd = dropdowns['lang-select'];
  if (dd) dd.setValue(lang, false);
  if (currentNav) setHeaderTitle(currentNav.title());
}

window.showInfo = function(key) {
  const content = (currentTranslations.infoModals && currentTranslations.infoModals[key]) || infoContentFallback[key];
  if (content) {
    document.getElementById('modal-title').innerText = content.title;
    renderInfoText(document.getElementById('modal-text'), content.text);
    document.getElementById('info-modal').classList.add('show');
  }
};

function renderInfoText(el, text) {
  if (!el) return;
  el.innerHTML = '';
  const lines = String(text).split('\n').map(s => s.trim()).filter(Boolean);
  const rows = lines.map(line => {
    const i = line.indexOf(':');
    return (i > 0 && i <= 24 && line.slice(i + 1).trim())
      ? { label: line.slice(0, i).trim(), desc: line.slice(i + 1).trim() }
      : { label: null, desc: line };
  });
  if (rows.some(r => r.label)) {
    const box = document.createElement('div');
    box.className = 'm-modal-rows';
    rows.forEach(r => {
      const row = document.createElement('div');
      row.className = 'm-modal-row' + (r.label ? '' : ' plain');
      const desc = document.createElement('span');
      desc.className = 'm-modal-desc';
      desc.textContent = r.desc;
      if (r.label) {
        const label = document.createElement('span');
        label.className = 'm-modal-label';
        label.textContent = r.label;
        row.append(label, desc);
      } else {
        row.appendChild(desc);
      }
      box.appendChild(row);
    });
    el.appendChild(box);
  } else {
    lines.forEach(line => {
      const p = document.createElement('p');
      p.className = 'm-modal-p';
      p.textContent = line;
      el.appendChild(p);
    });
  }
}

window.closeModal = function() {
  document.getElementById('info-modal')?.classList.remove('show');
};

window.openExternalLink = async function(uri, event) {
  event.preventDefault();
  try { await ksuExec(`am start -a android.intent.action.VIEW -d '${uri}' || true`); }
  catch (e) { toast(`Error: ${e.message}`); }
};

/* === KERNELSU / APATCH SHELL CORE === */
async function exec(command) {
  const { errno, stdout, stderr } = await ksuExec(command);
  if (errno !== 0) throw new Error(stderr || `Exit ${errno}`);
  return stdout.trim();
}

async function detectHardwareSubtitle() {
  try {
    const soc = await exec("getprop ro.board.platform || getprop ro.hardware || echo 'MEDIATEK'");
    const sub = document.getElementById("soc-subtitle");
    if (sub && soc) sub.textContent = `CASTLE OBLIVION · ${soc.toUpperCase()}`;
  } catch (e) {}
}

async function updateBannerIndicators() {
  const statusEl = document.getElementById("status-indicator");
  const pidEl = document.getElementById("pid-indicator");
  if (!statusEl || !pidEl) return;

  try {
    const probe = await exec(`
      p="$(pidof oblivd 2>/dev/null | awk '{print $1}')"
      if [ -n "$p" ] && [ "$(cat "/proc/$p/comm" 2>/dev/null)" != "oblivd" ]; then p=""; fi
      if [ -z "$p" ] && [ -r "${CONF_DIR}/oblivd.pid" ]; then
        candidate="$(tr -cd '0-9' < "${CONF_DIR}/oblivd.pid" 2>/dev/null)"
        if [ -n "$candidate" ] && [ "$(cat "/proc/$candidate/comm" 2>/dev/null)" = "oblivd" ]; then p="$candidate"; fi
      fi
      mode="$(awk -F= '$1 == "mode" { value=$2 } END { print value }' "${CONFIG_FILE_PATH}" 2>/dev/null | tr '[:upper:]' '[:lower:]')"
      profile="$(tr -d '\r\n' < "${CONF_DIR}/active_profile" 2>/dev/null | tr '[:upper:]' '[:lower:]')"
      printf 'PID=%s\nMODE=%s\nPROFILE=%s\n' "$p" "$mode" "$profile"
    `);
    const fields = Object.fromEntries(probe.split('\n').map(line => {
      const index = line.indexOf('=');
      return index < 0 ? ['', ''] : [line.slice(0, index), line.slice(index + 1)];
    }));
    const cleanPid = (fields.PID || '').trim();
    const configuredMode = (fields.MODE || '').trim();
    const activeProfile = (fields.PROFILE || '').trim();
    const validModes = ['auto', 'performance', 'balance', 'powersave'];
    const validProfiles = ['gaming', 'performance', 'balance', 'powersave'];
    const modeVal = validModes.includes(configuredMode) ? configuredMode : (dropdowns['mode-select']?.value || 'auto');
    const shownProfile = modeVal === 'auto' && validProfiles.includes(activeProfile) ? activeProfile : modeVal;

    pidEl.innerText = cleanPid ? `PID: ${cleanPid}` : 'PID: NULL';
    if (!cleanPid) {
      statusEl.innerText = currentTranslations.statusStandby || 'Standby 💠';
      statusEl.style.color = 'var(--kh-gold)';
      statusEl.dataset.mode = 'standby';
      return;
    }

    const labels = {
      performance: currentTranslations.statusPerf || 'Performance ⚡',
      powersave: currentTranslations.statusSave || 'Powersave 🌙',
      balance: currentTranslations.statusActive || 'Balance ✨',
      gaming: currentTranslations.statusGaming || 'Gaming 🎮',
      auto: currentTranslations.statusActive || 'Auto Active ✨'
    };
    statusEl.innerText = labels[shownProfile] || labels.auto;
    statusEl.style.color = shownProfile === 'powersave' ? '#F2F6FF' : 'var(--m-primary)';
    statusEl.dataset.mode = shownProfile;
    delete statusEl.dataset.error;
  } catch (e) {
    // Query gagal tidak boleh disamakan dengan daemon berhenti.
    statusEl.dataset.error = 'status-unavailable';
  }
}
async function setConfigValue(key, value) {
  try {
    const cmd = `
      mkdir -p "${CONF_DIR}";
      if [ ! -f "${CONFIG_FILE_PATH}" ]; then touch "${CONFIG_FILE_PATH}"; fi;
      if grep -q "^${key}=" "${CONFIG_FILE_PATH}"; then
        sed -i "s|^${key}=.*|${key}=${value}|" "${CONFIG_FILE_PATH}"
      else
        echo "${key}=${value}" >> "${CONFIG_FILE_PATH}"
      fi
    `;
    await exec(cmd);
    toast(currentTranslations.toastSaved || `Saved: ${key}=${value}`);
  } catch(e) {
    toast(`Failed: ${e.message}`);
  }
}

/* === LOAD config.prop === */
async function loadConfigProp() {
  try {
    const out = await exec(`cat ${CONFIG_FILE_PATH} || true`);
    const cfg = {
      mode: "auto",
      ram_lock: "0",
      lite_mode: "0",
      auto_dnd: "0",
      kill_bg: "0",
      auto_scan: "1",
      io_sched: "default",
      zram_algo: "default",
      zram_size_mb: "0",
      color_r: "100",
      color_g: "100",
      color_b: "100",
      color_sat: "100",
      pointer_speed: "0",
      renderer: "skiagl",
      net_tweak: "0",
      thermal_off: "0"
    };

    out.split("\n").forEach(line => {
      const t = line.trim();
      if (!t || t.startsWith("#") || !t.includes("=")) return;
      const idx = t.indexOf("=");
      const k = t.slice(0, idx).trim();
      const v = t.slice(idx + 1).trim();
      if (k in cfg) cfg[k] = v;
    });

    dropdowns['mode-select']?.setValue(cfg.mode, false);
    modeCardSwap.setMode(cfg.mode, false);
    document.getElementById("ram-lock-switch").checked = (cfg.ram_lock === "1");
    document.getElementById("lite-mode-switch").checked = (cfg.lite_mode === "1");
    document.getElementById("auto-scan-switch").checked = (cfg.auto_scan === "1");
    document.getElementById("auto-dnd-switch").checked = (cfg.auto_dnd === "1");
    document.getElementById("kill-bg-switch").checked = (cfg.kill_bg === "1");
    document.getElementById("thermal-off-switch").checked = (cfg.thermal_off === "1");
    document.getElementById("net-tweak-switch").checked = (cfg.net_tweak === "1");
    dropdowns['renderer-select']?.setValue(cfg.renderer, false);

    dropdowns['io-select']?.setValue(cfg.io_sched, false);
    dropdowns['zram-algo-select']?.setValue(cfg.zram_algo, false);
    dropdowns['zram-size-select']?.setValue(cfg.zram_size_mb, false);

    setSliderUI("pointer", cfg.pointer_speed, "");
    setSliderUI("color-sat", cfg.color_sat, "%");
    setSliderUI("color-r", cfg.color_r, "%");
    setSliderUI("color-g", cfg.color_g, "%");
    setSliderUI("color-b", cfg.color_b, "%");
  } catch(e) {}
}

function setSliderUI(prefix, val, suffix) {
  const slider = document.getElementById(`${prefix}-slider`);
  const badge = document.getElementById(`${prefix}-val`);
  if (slider) slider.value = val;
  if (badge) badge.textContent = `${val}${suffix}`;
}

/* === DYNAMIC I/O & ZRAM OPTIONS === */
async function populateKernelOptions() {
  // I/O Schedulers
  let ioList = ["default"];
  try {
    const rawIo = await exec("cat /sys/block/sda/queue/scheduler /sys/block/mmcblk0/queue/scheduler 2>/dev/null | head -n1 || true");
    if (rawIo) {
      rawIo.replace(/[\[\]]/g, "").split(/\s+/).filter(Boolean).forEach(s => {
        if (!ioList.includes(s)) ioList.push(s);
      });
    }
  } catch(e) {}
  if (ioList.length === 1) ioList.push("mq-deadline", "kyber", "bfq", "none");
  dropdowns['io-select']?.setOptions(ioList.map(v => ({ value: v, label: v })));

  // ZRAM Algorithms
  let algoList = ["default"];
  try {
    const rawAlgo = await exec("cat /sys/block/zram0/comp_algorithm 2>/dev/null || true");
    if (rawAlgo) {
      rawAlgo.replace(/[\[\]]/g, "").split(/\s+/).filter(Boolean).forEach(a => {
        if (!algoList.includes(a)) algoList.push(a);
      });
    }
  } catch(e) {}
  if (algoList.length === 1) algoList.push("lz4", "zstd", "lzo-rle", "lzo");
  dropdowns['zram-algo-select']?.setOptions(algoList.map(v => ({ value: v, label: v })));
}

/* === DROPDOWN COMPONENT === */
const dropdowns = {};
let _allDd = [];
function closeAllDropdowns() { _allDd.forEach(d => d.close()); }

class MiuixDropdown {
  constructor(id, onChange) {
    this.id = id;
    this.root = document.getElementById(id);
    this.onChange = onChange || (() => {});
    this.value = null;
    this.options = [];
    this.menu = document.createElement('div');
    this.menu.className = 'm-dd-menu';
    this.scrim = document.createElement('div');
    this.scrim.className = 'm-dd-scrim';
    document.body.appendChild(this.scrim);
    document.body.appendChild(this.menu);
    this.scrim.addEventListener('pointerdown', (e) => { e.preventDefault(); this.close(); });
    this.scrim.addEventListener('click', () => this.close());
    this.menu.addEventListener('pointerdown', (e) => e.stopPropagation());
    this.menu.addEventListener('click', (e) => e.stopPropagation());
    this.root.addEventListener('click', (e) => { e.stopPropagation(); this.open(); });
    _allDd.push(this);
  }

  setOptions(options) {
    this.options = options;
    this.menu.innerHTML = '';
    options.forEach(opt => {
      const item = document.createElement('div');
      item.className = 'm-dd-item';
      const label = document.createElement('span');
      label.textContent = opt.label;
      const check = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
      check.setAttribute('class', 'm-icon');
      const use = document.createElementNS('http://www.w3.org/2000/svg', 'use');
      use.setAttribute('href', '#i-check');
      check.appendChild(use);
      item.append(label, check);
      item.addEventListener('click', () => {
        this.setValue(opt.value, true);
        this.close();
      });
      this.menu.appendChild(item);
    });
    this._refresh();
    this._updateLabel();
  }

  setValue(value, fire) {
    this.value = value;
    this._updateLabel();
    this._refresh();
    if (fire) this.onChange(value);
  }

  _updateLabel() {
    const opt = this.options.find(o => o.value === this.value);
    const valEl = this.root.querySelector('.m-dd-val');
    if (valEl) valEl.textContent = opt ? opt.label : (this.value || '');
  }

  _refresh() {
    this.menu.querySelectorAll('.m-dd-item').forEach((el, i) => {
      el.classList.toggle('selected', !!this.options[i] && this.options[i].value === this.value);
    });
  }

  open() {
    closeAllDropdowns();
    this.menu.style.visibility = 'hidden';
    this.menu.style.left = '0px';
    this.menu.style.top = '0px';
    this.menu.classList.add('open');
    this.scrim.classList.add('open');
    const r = this.root.getBoundingClientRect();
    const mw = this.menu.offsetWidth, mh = this.menu.offsetHeight;
    const vw = window.innerWidth, vh = window.innerHeight;
    let left = r.right - mw;
    if (left < 8) left = 8;
    if (left + mw > vw - 8) left = Math.max(8, vw - 8 - mw);
    let top = r.bottom + 6, upward = false;
    if (top + mh > vh - 12) { top = Math.max(12, r.top - mh - 6); upward = true; }
    this.menu.classList.toggle('upward', upward);
    this.menu.style.left = left + 'px';
    this.menu.style.top = top + 'px';
    this.menu.style.visibility = '';
  }

  close() {
    this.menu.classList.remove('open');
    this.scrim.classList.remove('open');
    this.menu.style.visibility = '';
  }
}

// Menutup dropdown dengan area luar, tombol Back/Escape, atau saat halaman digulir.
document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') closeAllDropdowns();
});
window.addEventListener('scroll', closeAllDropdowns, { passive: true });
window.addEventListener('resize', closeAllDropdowns, { passive: true });

/* === MEMORY DECK: gamelist.txt, blacklist.txt & whitelist.txt === */
let cachedApps = [];
let gamePackages = new Set();
let blacklistPackages = new Set();
let whitelistPackages = new Set();
let currentEditingPkg = null;

function parsePkgList(raw) {
  const set = new Set();
  raw.split('\n').forEach(l => {
    const clean = l.replace(/#.*/, '').trim();
    if (clean) set.add(clean);
  });
  return set;
}

async function saveLists() {
  const gameContent = `# Daftar game otomatis & manual\n${Array.from(gamePackages).join('\n')}\n`;
  const blackContent = `# Aplikasi non-game yang dikecualikan\n${Array.from(blacklistPackages).join('\n')}\n`;
  const whiteContent = `${Array.from(whitelistPackages).join('\n')}\n`;

  try {
    await exec(`mkdir -p "${CONF_DIR}"`);
    await exec(`printf %s '${gameContent.replace(/'/g, "'\\''")}' > ${GAMELIST_PATH}`);
    await exec(`printf %s '${blackContent.replace(/'/g, "'\\''")}' > ${BLACKLIST_PATH}`);
    await exec(`printf %s '${whiteContent.replace(/'/g, "'\\''")}' > ${WHITELIST_PATH}`);
  } catch (err) {
    toast(`Failed to save list: ${err.message}`);
  }
}

async function loadAppsData() {
  try {
    gamePackages = parsePkgList(await exec(`cat ${GAMELIST_PATH} || true`));
    blacklistPackages = parsePkgList(await exec(`cat ${BLACKLIST_PATH} || true`));
    whitelistPackages = parsePkgList(await exec(`cat ${WHITELIST_PATH} || true`));

    const t = await exec("pm list packages -3");
    let thirdPartyPkgs = new Set();
    if (t) {
      t.split("\n").forEach(e => {
        const pkg = e.replace("package:", "").trim();
        if (pkg) thirdPartyPkgs.add(pkg);
      });
    }

    const allPkgsOut = await exec("pm list packages -U");
    let rawPackages = [];

    if (allPkgsOut) {
      allPkgsOut.split("\n").forEach(line => {
        const match = line.match(/^package:(.+)\s+uid:(\d+)$/);
        if (match && thirdPartyPkgs.has(match[1])) {
          rawPackages.push({
            packageName: match[1],
            uid: match[2],
            appLabel: match[1]
          });
        }
      });
    }

    await Promise.all(rawPackages.map(async (pkgObj) => {
      try {
        const query = JSON.stringify([pkgObj.packageName]);
        let info = await getPackagesInfo(query);
        if (typeof info === 'string') info = JSON.parse(info);
        if (Array.isArray(info) && info.length > 0) {
          const appData = info[0];
          const label = appData.appLabel || appData.label || appData.appName;
          if (label) pkgObj.appLabel = label;
        }
      } catch (err) {}
    }));

    cachedApps = rawPackages;
    renderAppList();
  } catch(e) {
    const container = document.getElementById("appList");
    if(container) container.innerHTML = `<div class="m-state error">Error scanning deck: ${e.message}</div>`;
  }
}

function makeIcon(ref, cls) {
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('class', 'm-icon' + (cls ? ' ' + cls : ''));
  const use = document.createElementNS('http://www.w3.org/2000/svg', 'use');
  use.setAttribute('href', ref);
  svg.appendChild(use);
  return svg;
}

function renderAppList() {
  const container = document.getElementById("appList");
  const searchInput = document.getElementById("app-search");
  if (!container || !searchInput) return;

  const query = searchInput.value.toLowerCase().trim();

  let filtered = cachedApps.filter(pkg => {
    const name = (pkg.appLabel || pkg.packageName).toLowerCase();
    const id = pkg.packageName.toLowerCase();
    return name.includes(query) || id.includes(query);
  });

  filtered.sort((a, b) => {
    const aActive = gamePackages.has(a.packageName);
    const bActive = gamePackages.has(b.packageName);
    if (aActive && !bActive) return -1;
    if (!aActive && bActive) return 1;
    const aWhite = whitelistPackages.has(a.packageName);
    const bWhite = whitelistPackages.has(b.packageName);
    if (aWhite && !bWhite) return -1;
    if (!aWhite && bWhite) return 1;
    return (a.appLabel || a.packageName).localeCompare(b.appLabel || b.packageName);
  });

  container.innerHTML = "";
  if (filtered.length === 0) {
    container.innerHTML = `<div class="m-state">${currentTranslations.noApps || "No memory cards found."}</div>`;
    return;
  }

  const fragment = document.createDocumentFragment();

  filtered.forEach((pkg) => {
    const isGame = gamePackages.has(pkg.packageName);
    const isWhite = whitelistPackages.has(pkg.packageName);
    const labelText = pkg.appLabel || pkg.packageName;

    const item = document.createElement('div');
    item.className = 'm-pref m-app-row';

    const img = document.createElement('img');
    img.className = 'm-app-icon';
    img.src = `ksu://icon/${pkg.packageName}`;
    img.alt = 'icon';

    img.onerror = async () => {
      if (img.dataset.fallbackAttempted) return;
      img.dataset.fallbackAttempted = "true";
      try {
        if (window.ksu && typeof window.ksu.getPackagesIcons === 'function') {
          let result = window.ksu.getPackagesIcons(JSON.stringify([pkg.packageName]));
          if (result instanceof Promise) result = await result;
          if (result) {
            const icons = typeof result === 'string' ? JSON.parse(result) : result;
            if (icons && icons[pkg.packageName]) {
              img.src = "data:image/png;base64," + icons[pkg.packageName];
              return;
            }
          }
        }
      } catch(e) {}
      img.src = "data:image/svg+xml;charset=UTF-8,%3csvg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 24 24%22 fill=%22none%22 stroke=%22%235CE1E6%22 stroke-width=%221.5%22%3e%3crect x=%225%22 y=%222%22 width=%2214%22 height=%2220%22 rx=%223%22/%3e%3cpath d=%22M12 8l1.5 3 3-1-2 2.5 2 2.5-3-1-1.5 3-1.5-3-3 1 2-2.5-2-2.5 3 1z%22/%3e%3c/svg%3e";
    };

    const textGroup = document.createElement('div');
    textGroup.className = 'm-pref-text';

    const labelEl = document.createElement('span');
    labelEl.className = 'm-app-label';
    const labelTextEl = document.createElement('span');
    labelTextEl.className = 'label-text';
    labelTextEl.textContent = labelText;
    labelEl.appendChild(labelTextEl);

    if (isGame) {
      const badge = document.createElement('span');
      badge.className = 'm-badge';
      badge.textContent = 'GAME';
      labelEl.appendChild(badge);
    }
    if (isWhite) {
      const wBadge = document.createElement('span');
      wBadge.className = 'm-badge wl';
      wBadge.textContent = 'SAFE';
      labelEl.appendChild(wBadge);
    }

    const pkgEl = document.createElement('span');
    pkgEl.className = 'm-app-pkg';
    pkgEl.textContent = pkg.packageName;

    textGroup.append(labelEl, pkgEl);
    const chevron = makeIcon('#i-arrowright', 'm-arrow');
    item.append(img, textGroup, chevron);

    item.addEventListener('click', () => {
      openGameSettings(pkg, img.src);
    });

    fragment.appendChild(item);
  });

  container.appendChild(fragment);
}

function openGameSettings(pkg, iconSrc) {
  currentEditingPkg = pkg.packageName;
  document.getElementById('as-app-name').textContent = pkg.appLabel || pkg.packageName;
  document.getElementById('as-app-pkg').textContent = pkg.packageName;
  document.getElementById('as-app-icon').src = iconSrc;

  document.getElementById('as-game-switch').checked = gamePackages.has(pkg.packageName);
  document.getElementById('as-whitelist-switch').checked = whitelistPackages.has(pkg.packageName);

  document.getElementById('appSettingsOverlay').classList.add('active');
}

/* === SETTINGS: CUSTOM BANNER === */
const BANNER_BACKUP_GLOB = "/data/adb/po_banner.*";
const MAX_BANNER_SIZE = 5 * 1024 * 1024;
let bannerIsCustom = false;
let bannerDirCache = null;

async function detectBannerDir() {
  if (bannerDirCache) return bannerDirCache;
  const hint = (decodeURIComponent(location.pathname).match(/\/(webroot|webui)\//) || [])[1];
  const order = hint === 'webui'
    ? [`${MODULE_DIR}/webui`, `${MODULE_DIR}/webroot`]
    : [`${MODULE_DIR}/webroot`, `${MODULE_DIR}/webui`];
  try {
    const out = await exec(
      `for d in ${order.join(' ')}; do if [ -f "$d/index.html" ]; then echo "$d"; break; fi; done`
    );
    if (out.trim()) { bannerDirCache = out.trim(); return bannerDirCache; }
  } catch (e) {}
  bannerDirCache = `${MODULE_DIR}/webroot`;
  return bannerDirCache;
}

function setBannerSrc(src, isCustom) {
  bannerIsCustom = !!isCustom;
  const home = document.getElementById('home-banner-img');
  const prev = document.getElementById('banner-preview');
  [home, prev].forEach(el => { if (el) el.src = src; });
  const resetRow = document.getElementById('banner-reset-row');
  if (resetRow) resetRow.style.display = isCustom ? '' : 'none';
}

function attachBannerFallback(el) {
  el?.addEventListener('error', () => {
    if (!bannerIsCustom) return;
    let cached = null;
    try { cached = localStorage.getItem('po_banner_data'); } catch (e) {}
    if (cached && el.src !== cached) setBannerSrc(cached, true);
    else {
      try { localStorage.removeItem('po_banner_custom'); } catch (e) {}
      setBannerSrc(DEFAULT_BANNER_SRC, false);
    }
  });
}

function bannerExt(file) {
  const m = (file.name || '').toLowerCase().match(/\.(png|jpe?g|gif|webp|bmp|avif|ico)$/);
  if (m) return m[1] === 'jpeg' ? 'jpg' : m[1];
  if (file.type === 'image/png') return 'png';
  if (file.type === 'image/gif') return 'gif';
  if (file.type === 'image/webp') return 'webp';
  return 'png';
}

async function writeBannerFile(b64, ext) {
  const CH = 90000;
  const decodedBytes = Math.floor(b64.length / 4) * 3
    - (b64.endsWith('==') ? 2 : b64.endsWith('=') ? 1 : 0);
  const dir = await detectBannerDir();
  const targets = [
    `${dir}/banner_custom.${ext}`,
    `/data/adb/po_banner.${ext}`
  ];
  try {
    await exec(`mkdir -p ${dir}`);
    for (const target of targets) {
      await exec(`: > ${target}.b64`);
      for (let i = 0; i < b64.length; i += CH) {
        await exec(`printf '%s' '${b64.slice(i, i + CH)}' >> ${target}.b64`);
      }
      await exec(`base64 -d ${target}.b64 > ${target} && rm -f ${target}.b64`);
    }
    const size = await exec(`wc -c < ${targets[0]}`);
    return parseInt(size.trim(), 10) === decodedBytes;
  } catch (e) {
    return false;
  }
}

async function initCustomBanner() {
  const home = document.getElementById('home-banner-img');
  const prev = document.getElementById('banner-preview');
  attachBannerFallback(home);
  attachBannerFallback(prev);

  try {
    const dir = await detectBannerDir();
    let f = (await exec(`ls ${dir}/banner_custom.* 2>/dev/null | head -n1`)).trim();
    if (!f) {
      await exec(`b=$(ls ${BANNER_BACKUP_GLOB} 2>/dev/null | head -n1); if [ -n "$b" ]; then cp "$b" "${dir}/banner_custom.\${b##*.}"; fi`);
      f = (await exec(`ls ${dir}/banner_custom.* 2>/dev/null | head -n1`)).trim();
    }
    if (f) {
      setBannerSrc(f.split('/').pop() + '?t=' + Date.now(), true);
      return;
    }
  } catch (e) {}

  let cached = null;
  try { cached = localStorage.getItem('po_banner_data'); } catch (e) {}
  if (cached) { setBannerSrc(cached, true); return; }

  setBannerSrc(DEFAULT_BANNER_SRC, false);
}

async function handleBannerUpload(file) {
  if (!file) return;
  const typeOk = /^image\//.test(file.type) || /\.(png|jpe?g|gif|webp|bmp|avif|ico)$/i.test(file.name || '');
  if (!typeOk) { toast(tt('bannerBadType', 'Unsupported image format')); return; }
  if (file.size > MAX_BANNER_SIZE) { toast(tt('bannerTooBig', 'Image must be 5 MB or smaller')); return; }

  const dataUrl = await new Promise(res => {
    const r = new FileReader();
    r.onload = () => res(r.result);
    r.onerror = () => res(null);
    r.readAsDataURL(file);
  });
  if (!dataUrl) { toast(tt('bannerReadFailed', 'Failed to read file')); return; }

  setBannerSrc(dataUrl, true);
  toast(tt('bannerSaving', 'Forging banner...'));

  try { localStorage.setItem('po_banner_data', dataUrl); } catch (e) {}

  const b64 = dataUrl.slice(dataUrl.indexOf(',') + 1);
  const ok = await writeBannerFile(b64, bannerExt(file));
  if (ok) {
    try { localStorage.setItem('po_banner_custom', '1'); } catch (e) {}
    toast(tt('bannerSaved', 'Banner updated'));
  } else {
    toast(tt('bannerSaveFailed', 'Failed to save banner'));
  }
}

async function resetCustomBanner() {
  try {
    const dir = await detectBannerDir();
    await exec(`rm -f ${dir}/banner_custom.* ${MODULE_DIR}/webroot/banner_custom.* ${MODULE_DIR}/webui/banner_custom.* ${BANNER_BACKUP_GLOB} 2>/dev/null`);
  } catch (e) {}
  try {
    localStorage.removeItem('po_banner_custom');
    localStorage.removeItem('po_banner_data');
  } catch (e) {}
  setBannerSrc(DEFAULT_BANNER_SRC, false);
  toast(tt('bannerReset', 'Restored Castle Oblivion banner'));
}

function applyMonetState(on) {
  document.documentElement.setAttribute('data-monet', on ? 'on' : 'off');
  try { localStorage.setItem('po_monet', on ? '1' : '0'); } catch (e) {}
}

function applyBlurState(enabled, mode) {
  const m = mode === 'progressive' ? 'progressive' : 'gaussian';
  document.body.classList.toggle('blur-on', !!enabled);
  document.body.classList.toggle('blur-gaussian', !!enabled && m === 'gaussian');
  document.body.classList.toggle('blur-progressive', !!enabled && m === 'progressive');
  const modeGroup = document.getElementById('blur-mode-group');
  if (modeGroup) modeGroup.style.display = enabled ? '' : 'none';
  localStorage.setItem('po_blur', enabled ? m : 'off');
}

/* === INIT === */
async function init() {
  LiquidToggle.mount(document);
  const savedLang = localStorage.getItem('po_lang') || 'en';
  loadLanguage(savedLang);

  /* --- Dropdowns --- */
  dropdowns['mode-select'] = new MiuixDropdown('mode-select', async (value) => {
    await setConfigValue("mode", value);
    modeCardSwap.setMode(value, false);
    updateBannerIndicators();
  });
  dropdowns['mode-select'].setOptions([
    { value: "auto", label: "Auto (Memory Deck)" },
    { value: "performance", label: "Performance (Always On)" },
    { value: "powersave", label: "Powersave" }
  ]);
  modeCardSwap.init({
    onSelect: (value) => dropdowns['mode-select'].setValue(value, true)
  });

  dropdowns['renderer-select'] = new MiuixDropdown('renderer-select', async (value) => {
    await setConfigValue("renderer", value);
  });
  dropdowns['renderer-select'].setOptions([
    { value: "skiagl", label: "SkiaGL" },
    { value: "skiavk", label: "SkiaVK" },
    { value: "system", label: "System" }
  ]);

  dropdowns['io-select'] = new MiuixDropdown('io-select', async (value) => {
    await setConfigValue("io_sched", value);
  });
  dropdowns['io-select'].setOptions([{ value: "default", label: "default" }]);

  dropdowns['zram-algo-select'] = new MiuixDropdown('zram-algo-select', async (value) => {
    await setConfigValue("zram_algo", value);
  });
  dropdowns['zram-algo-select'].setOptions([{ value: "default", label: "default" }]);

  dropdowns['zram-size-select'] = new MiuixDropdown('zram-size-select', async (value) => {
    await setConfigValue("zram_size_mb", value);
  });
  dropdowns['zram-size-select'].setOptions([
    { value: "0", label: "Default (0 MB)" },
    { value: "2048", label: "2048 MB (2 GB)" },
    { value: "3072", label: "3072 MB (3 GB)" },
    { value: "4096", label: "4096 MB (4 GB)" },
    { value: "6144", label: "6144 MB (6 GB)" },
    { value: "8192", label: "8192 MB (8 GB)" }
  ]);

  dropdowns['blur-mode-select'] = new MiuixDropdown('blur-mode-select', (value) => {
    const blurSwitch = document.getElementById('blur-switch');
    if (blurSwitch && blurSwitch.checked) applyBlurState(true, value);
  });
  dropdowns['blur-mode-select'].setOptions([
    { value: 'gaussian', label: tt('blurGaussian', 'Gaussian') },
    { value: 'progressive', label: tt('blurProgressive', 'Progressive') }
  ]);

  dropdowns['lang-select'] = new MiuixDropdown('lang-select', (value) => {
    if (value) loadLanguage(value);
  });
  dropdowns['lang-select'].setOptions(
    Object.keys(LANG_NAMES).map(code => ({ value: code, label: LANG_NAMES[code] }))
  );
  if (LANG_NAMES[savedLang]) dropdowns['lang-select'].setValue(savedLang, false);

  /* --- Modal Info --- */
  document.getElementById('close-info-modal')?.addEventListener('click', window.closeModal);
  document.querySelectorAll('.m-scrim').forEach(el => {
    el.addEventListener('click', (e) => { if(e.target === el) window.closeModal(); });
  });

  /* --- Navigation --- */
  const navTabs = [
    { btn: 'openMain', view: 'mainMenu', title: () => HOME_TITLE },
    { btn: 'openGameList', view: 'gameListMenu', title: () => tt('navApps', 'Memory Deck') },
    { btn: 'openSettings', view: 'settingsMenu', title: () => tt('navSettings', 'Settings') }
  ];
  const switchTab = (active) => {
    currentNav = active;
    navTabs.forEach(t => {
      document.getElementById(t.btn)?.classList.toggle('active', t === active);
      document.getElementById(t.view)?.classList.toggle('hidden', t !== active);
    });
    setHeaderTitle(active.title());
    window.scrollTo({ top: 0, behavior: 'smooth' });
    window.updateBarFade?.();
  };
  navTabs.forEach(t => {
    document.getElementById(t.btn)?.addEventListener('click', () => switchTab(t));
  });

  const smallTitle = document.getElementById('bar-title-small');
  const FADE_START = 4, FADE_SPAN = 44;
  let fadePending = false;
  window.updateBarFade = () => {
    fadePending = false;
    if (!smallTitle) return;
    const p = Math.max(0, Math.min(1, (window.scrollY - FADE_START) / FADE_SPAN));
    smallTitle.style.opacity = p.toFixed(3);
  };
  window.addEventListener('scroll', () => {
    if (!fadePending) { fadePending = true; requestAnimationFrame(window.updateBarFade); }
  }, { passive: true });
  window.updateBarFade();

  /* --- Engine Switches (config.prop) --- */
  document.getElementById("ram-lock-switch")?.addEventListener('change', (e) => setConfigValue("ram_lock", e.target.checked ? "1" : "0"));
  document.getElementById("thermal-off-switch")?.addEventListener('change', (e) => setConfigValue("thermal_off", e.target.checked ? "1" : "0"));
  document.getElementById("net-tweak-switch")?.addEventListener('change', (e) => setConfigValue("net_tweak", e.target.checked ? "1" : "0"));
  document.getElementById("lite-mode-switch")?.addEventListener('change', (e) => setConfigValue("lite_mode", e.target.checked ? "1" : "0"));
  document.getElementById("auto-scan-switch")?.addEventListener('change', (e) => setConfigValue("auto_scan", e.target.checked ? "1" : "0"));
  document.getElementById("auto-dnd-switch")?.addEventListener('change', (e) => setConfigValue("auto_dnd", e.target.checked ? "1" : "0"));
  document.getElementById("kill-bg-switch")?.addEventListener('change', (e) => setConfigValue("kill_bg", e.target.checked ? "1" : "0"));

  /* --- Calibration Sliders (config.prop) --- */
  const bindSlider = (prefix, configKey, suffix) => {
    const slider = document.getElementById(`${prefix}-slider`);
    const badge = document.getElementById(`${prefix}-val`);
    if (!slider) return;
    slider.addEventListener('input', () => {
      if (badge) badge.textContent = `${slider.value}${suffix}`;
    });
    slider.addEventListener('change', () => {
      setConfigValue(configKey, slider.value);
    });
  };
  bindSlider("pointer", "pointer_speed", "");
  bindSlider("color-sat", "color_sat", "%");
  bindSlider("color-r", "color_r", "%");
  bindSlider("color-g", "color_g", "%");
  bindSlider("color-b", "color_b", "%");

  document.getElementById("btn-reset-color")?.addEventListener('click', async () => {
    setSliderUI("pointer", "0", "");
    setSliderUI("color-sat", "100", "%");
    setSliderUI("color-r", "100", "%");
    setSliderUI("color-g", "100", "%");
    setSliderUI("color-b", "100", "%");
    await setConfigValue("pointer_speed", "0");
    await setConfigValue("color_sat", "100");
    await setConfigValue("color_r", "100");
    await setConfigValue("color_g", "100");
    await setConfigValue("color_b", "100");
  });

  /* --- Links --- */
  document.getElementById('dev-btn-github')?.addEventListener('click', (e) => window.openExternalLink('https://github.com', e));
  document.getElementById('dev-btn-telegram')?.addEventListener('click', (e) => window.openExternalLink('https://t.me', e));

  /* --- Search --- */
  const searchInput = document.getElementById("app-search");
  const searchClear = document.getElementById("app-search-clear");
  searchInput?.addEventListener("input", () => {
    if (searchClear) searchClear.hidden = !searchInput.value;
    renderAppList();
  });
  searchClear?.addEventListener("click", () => {
    if (searchInput) searchInput.value = "";
    searchClear.hidden = true;
    renderAppList();
    searchInput?.focus();
  });

  /* --- Banner & Appearance --- */
  const bannerFileInput = document.getElementById('banner-file');
  document.getElementById('banner-change-row')?.addEventListener('click', () => bannerFileInput?.click());
  document.getElementById('banner-preview-row')?.addEventListener('click', () => bannerFileInput?.click());
  document.getElementById('banner-reset-row')?.addEventListener('click', resetCustomBanner);
  bannerFileInput?.addEventListener('change', async () => {
    const f = bannerFileInput.files && bannerFileInput.files[0];
    bannerFileInput.value = '';
    await handleBannerUpload(f);
  });

  const monetSwitch = document.getElementById('monet-switch');
  monetSwitch?.addEventListener('change', () => {
    applyMonetState(monetSwitch.checked);
    toast(monetSwitch.checked ? tt('toastMonetOn', 'Monet colors enabled') : tt('toastMonetOff', 'Monet colors disabled'));
  });
  monetSwitch.checked = localStorage.getItem('po_monet') === '1';
  applyMonetState(monetSwitch.checked);

  const blurSwitch = document.getElementById('blur-switch');
  const savedBlur = localStorage.getItem('po_blur') || 'off';
  const savedBlurMode = savedBlur === 'progressive' ? 'progressive' : 'gaussian';
  blurSwitch?.addEventListener('change', () => {
    applyBlurState(blurSwitch.checked, dropdowns['blur-mode-select']?.value || 'gaussian');
  });
  blurSwitch.checked = savedBlur !== 'off';
  dropdowns['blur-mode-select']?.setValue(savedBlurMode);
  applyBlurState(savedBlur !== 'off', savedBlurMode);

  /* --- Overlay Memory Card Switches --- */
  document.getElementById('btn-close-settings')?.addEventListener('click', () => {
    document.getElementById('appSettingsOverlay').classList.remove('active');
    currentEditingPkg = null;
    renderAppList();
  });

  document.getElementById('as-game-switch')?.addEventListener('change', async (e) => {
    if (!currentEditingPkg) return;
    if (e.target.checked) {
      gamePackages.add(currentEditingPkg);
      blacklistPackages.delete(currentEditingPkg);
    } else {
      gamePackages.delete(currentEditingPkg);
      blacklistPackages.add(currentEditingPkg);
    }
    await saveLists();
    toast(e.target.checked
      ? (currentTranslations.toastAppEnabled || "Added to gamelist.txt")
      : (currentTranslations.toastAppDisabled || "Moved to blacklist.txt"));
  });

  document.getElementById('as-whitelist-switch')?.addEventListener('change', async (e) => {
    if (!currentEditingPkg) return;
    if (e.target.checked) whitelistPackages.add(currentEditingPkg);
    else whitelistPackages.delete(currentEditingPkg);
    await saveLists();
    toast(e.target.checked
      ? (currentTranslations.toastWlEnabled || "Protected in whitelist.txt")
      : (currentTranslations.toastWlDisabled || "Removed from whitelist.txt"));
  });

  /* --- Startup Sequence --- */
  await detectHardwareSubtitle();
  await populateKernelOptions();
  await loadConfigProp();
  await initCustomBanner();

  loadAppsData();
  updateBannerIndicators();
  setInterval(updateBannerIndicators, 5000);
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', init);
} else {
  init();
}