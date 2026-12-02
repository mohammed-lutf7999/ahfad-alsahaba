import { escapeHtml } from '../core/ui_utils.js';
import {
  PERMISSION_PRESETS,
  PER_PLAYER_ADVANCED_KEYS,
  PER_PLAYER_PRIMARY_KEYS,
} from './feature_catalog.js';

function renderTriStateRow(item) {
  return `
    <div class="switch-row">
      <div>
        <strong>${escapeHtml(item.title)}</strong>
        <div class="muted-text"><code class="code-tag">${escapeHtml(item.key)}</code></div>
      </div>
      <select class="input compact-select" data-perm-override="${escapeHtml(item.key)}">
        <option value="inherit">وراثة السياسة العامة</option>
        <option value="allow">✅ منح استثنائي</option>
        <option value="deny">🚫 منع فردي</option>
      </select>
    </div>
  `;
}

export function buildPlayerFeatureMatrixHtml() {
  const presetsHtml = Object.entries(PERMISSION_PRESETS)
    .map(([id, p]) => `<button class="btn btn-outline btn-sm" type="button" data-perm-preset="${escapeHtml(id)}">${escapeHtml(p.label)}</button>`)
    .join('');

  const primaryHtml = PER_PLAYER_PRIMARY_KEYS.map(renderTriStateRow).join('');
  const advancedHtml = PER_PLAYER_ADVANCED_KEYS.map(renderTriStateRow).join('');

  return `
    <div class="mt-sm mb-sm">
      <div class="field-label">⚡ قوالب صلاحيات سريعة بنقرة واحدة</div>
      <div class="record-actions mt-xs">${presetsHtml}</div>
    </div>
    <div class="stack-xs mb-sm">
      <div class="field-label">🎛️ الميزات الأساسية (تحكم فردي ثلاثي الحالة)</div>
      ${primaryHtml}
    </div>
    <details class="record-card mb-sm" id="perm-advanced-accordion">
      <summary style="cursor:pointer;font-weight:700;">⚙️ ميزات متقدمة إضافية (${PER_PLAYER_ADVANCED_KEYS.length} ميزة + استثناء الصيانة)</summary>
      <div class="stack-xs mt-sm">${advancedHtml}</div>
    </details>
  `;
}

export function hydratePlayerFeatureMatrix(overrides = {}) {
  const map = overrides && typeof overrides === 'object' ? overrides : {};
  document.querySelectorAll('select[data-perm-override]').forEach((sel) => {
    const k = sel.dataset.permOverride;
    if (map[k] === true) sel.value = 'allow';
    else if (map[k] === false) sel.value = 'deny';
    else sel.value = 'inherit';
  });
}

export function readPlayerFeatureMatrixOverrides() {
  const out = {};
  document.querySelectorAll('select[data-perm-override]').forEach((sel) => {
    const k = sel.dataset.permOverride;
    if (sel.value === 'allow') out[k] = true;
    else if (sel.value === 'deny') out[k] = false;
  });
  return out;
}

export function bindPresetButtons(rootEl) {
  if (!rootEl) return;
  rootEl.querySelectorAll('button[data-perm-preset]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const preset = PERMISSION_PRESETS[btn.dataset.permPreset];
      if (!preset) return;
      hydratePlayerFeatureMatrix(preset.overrides);
      const hostSel = document.getElementById('perm-host-arena');
      if (hostSel && preset.hostArena) hostSel.value = preset.hostArena;
      if (btn.dataset.permPreset === 'social_restricted') {
        const diwanCb = document.getElementById('perm-can-diwan');
        if (diwanCb) diwanCb.checked = false;
      } else if (btn.dataset.permPreset === 'reset') {
        const onlineCb = document.getElementById('perm-can-online');
        const diwanCb = document.getElementById('perm-can-diwan');
        const guildsCb = document.getElementById('perm-can-guilds');
        if (onlineCb) onlineCb.checked = true;
        if (diwanCb) diwanCb.checked = true;
        if (guildsCb) guildsCb.checked = true;
      }
    });
  });
}
