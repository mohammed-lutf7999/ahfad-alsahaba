import { refreshAudit, refreshOverview } from '../core/app_bus.js';
import { BULK_CHUNK_SIZE } from '../core/config.js';
import { broadcastWebControlPing } from '../core/rest_broadcast.js';
import { getSupabase } from '../core/supabase_client.js';
import { escapeHtml, safeHexColor, showToast } from '../core/ui_utils.js';
import {
  buildLibraryBulkTemplate,
  renderLibraryBulkReportHtml,
} from './cms_library_bulk_view.js';
import {
  buildSampleLibraryJsonTemplate,
  stripUtf8Bom,
  validateLibraryJson,
} from './library_json_validator.js';

const state = {
  mounted: false,
  busy: false,
  sections: [],
  parsed: { detectedFormat: 'single_array', groups: [], totalItems: 0, errors: [], warnings: [] },
  onMutated: null,
};

function setBusy(busy) {
  state.busy = Boolean(busy);
  const uploadBtn = document.getElementById('btn-lib-bulk-upload');
  const parseBtn = document.getElementById('btn-lib-bulk-parse-paste');
  const expSecBtn = document.getElementById('btn-lib-export-sec');
  const expAllBtn = document.getElementById('btn-lib-export-all');
  if (parseBtn) parseBtn.disabled = state.busy;
  if (expSecBtn) expSecBtn.disabled = state.busy;
  if (expAllBtn) expAllBtn.disabled = state.busy;
  if (uploadBtn) {
    uploadBtn.disabled = state.busy || state.parsed.errors.length > 0 || state.parsed.totalItems === 0;
  }
}

function renderReport() {
  const reportEl = document.getElementById('lib-bulk-report');
  const badgeEl = document.getElementById('lib-bulk-badge');
  const uploadBtn = document.getElementById('btn-lib-bulk-upload');
  if (!reportEl || !badgeEl || !uploadBtn) return;

  const summary = renderLibraryBulkReportHtml(state.parsed);
  badgeEl.textContent = summary.badgeText;
  reportEl.innerHTML = summary.html;
  uploadBtn.disabled = state.busy || !summary.canUpload;
}

function syncTargetVisibility() {
  const mode = document.getElementById('lib-bulk-target-mode')?.value || 'existing';
  document.getElementById('lib-bulk-existing-wrap')?.classList.toggle('hidden', mode !== 'existing');
  document.getElementById('lib-bulk-new-fields')?.classList.toggle('hidden', mode !== 'new');
}

function downloadJsonFile(filename, payload) {
  const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function applyParsedJson(rawText) {
  try {
    const raw = JSON.parse(stripUtf8Bom(rawText));
    const result = validateLibraryJson(raw);
    state.parsed = result;

    const modeSel = document.getElementById('lib-bulk-target-mode');
    const existingSel = document.getElementById('lib-bulk-existing-sec');

    if (result.detectedFormat === 'multi_section' && result.groups.length > 1) {
      modeSel.value = 'multi';
    } else if (result.groups.length === 1 && result.groups[0].sectionId) {
      const secId = result.groups[0].sectionId;
      const meta = result.groups[0].sectionMeta;
      const exists = state.sections.some((s) => s.id === secId);
      if (exists) {
        modeSel.value = 'existing';
        existingSel.value = secId;
      } else {
        modeSel.value = 'new';
        document.getElementById('lib-bulk-new-id').value = secId;
        if (meta?.title) document.getElementById('lib-bulk-new-title').value = meta.title;
        if (meta?.icon_name) document.getElementById('lib-bulk-new-icon').value = meta.icon_name;
        if (meta?.color_hex) {
          const hex = safeHexColor(meta.color_hex, '#D4AF37');
          document.getElementById('lib-bulk-new-color').value = hex;
          document.getElementById('lib-bulk-new-color-picker').value = hex.toLowerCase();
        }
        if (meta?.sort_order !== undefined) document.getElementById('lib-bulk-new-sort').value = String(meta.sort_order);
      }
    }
    syncTargetVisibility();
    renderReport();
  } catch (err) {
    state.parsed = {
      detectedFormat: 'single_array',
      groups: [],
      totalItems: 0,
      errors: [`ملف JSON غير صالح: ${err?.message || err}`],
      warnings: [],
    };
    renderReport();
  }
}

async function uploadGroup(client, sectionId, items, importMode, sectionMeta, logEl) {
  let inserted = 0;
  let updated = 0;
  let replacedDeleted = 0;
  for (let i = 0; i < items.length; i += BULK_CHUNK_SIZE) {
    const chunk = items.slice(i, i + BULK_CHUNK_SIZE);
    const chunkMode = i === 0 ? importMode : 'append';
    const chunkMeta = i === 0 ? sectionMeta : null;
    logEl.textContent = `جارٍ رفع (${sectionId}) — الدفعة ${Math.floor(i / BULK_CHUNK_SIZE) + 1} (${Math.min(i + chunk.length, items.length)}/${items.length})...`;
    const { data, error } = await client.rpc('admin_bulk_upsert_library_items', {
      p_section_id: sectionId,
      p_items: chunk,
      p_mode: chunkMode,
      p_section_meta: chunkMeta,
    });
    if (error) throw error;
    inserted += Number(data?.inserted_count || 0);
    updated += Number(data?.updated_count || 0);
    replacedDeleted += Number(data?.replaced_deleted_count || 0);
  }
  return { inserted, updated, replacedDeleted };
}

async function handleBulkUpload() {
  if (state.busy || state.parsed.totalItems === 0 || state.parsed.errors.length > 0) return;
  const client = getSupabase();
  if (!client) return showToast('يرجى تسجيل الدخول كمشرف أولاً.', true);

  const targetMode = document.getElementById('lib-bulk-target-mode').value;
  const importMode = document.getElementById('lib-bulk-import-mode').value;
  const logEl = document.getElementById('lib-bulk-progress');

  if (
    importMode === 'replace_section' &&
    !window.confirm('تحذير: نمط «استبدال سحابة القسم» سيحذف العناصر السحابية القديمة غير الموجودة في هذا الملف. هل تريد المتابعة؟')
  ) {
    return;
  }

  const jobs = [];
  if (targetMode === 'multi') {
    for (const grp of state.parsed.groups) {
      if (!grp.sectionId) {
        return showToast('الوضع متعدد الأقسام يتطلب ملف JSON يحتوي على مفاتيح الأقسام.', true);
      }
      const exists = state.sections.some((s) => s.id === grp.sectionId);
      const meta = !exists
        ? (grp.sectionMeta?.title ? grp.sectionMeta : { title: grp.sectionId, icon_name: 'auto_stories_rounded', color_hex: '#D4AF37', sort_order: 100 })
        : null;
      jobs.push({ sectionId: grp.sectionId, items: grp.items, sectionMeta: meta });
    }
  } else {
    const flatItems = state.parsed.groups.flatMap((g) => g.items);
    if (targetMode === 'new') {
      const secId = document.getElementById('lib-bulk-new-id').value.trim().toLowerCase();
      const title = document.getElementById('lib-bulk-new-title').value.trim();
      if (!/^[a-z0-9_]{2,48}$/.test(secId)) {
        return showToast('معرّف القسم الجديد غير صالح (2–48 حرفاً إنجليزياً صغيراً/أرقاماً/شرطة سفلية).', true);
      }
      if (title.length < 2) {
        return showToast('يرجى إدخال اسم القسم العربي (حرفان على الأقل).', true);
      }
      const meta = {
        title,
        icon_name: document.getElementById('lib-bulk-new-icon').value || 'auto_stories_rounded',
        color_hex: safeHexColor(document.getElementById('lib-bulk-new-color').value, '#D4AF37'),
        sort_order: Number.parseInt(document.getElementById('lib-bulk-new-sort').value || '80', 10) || 80,
        is_visible: true,
      };
      jobs.push({ sectionId: secId, items: flatItems, sectionMeta: meta });
    } else {
      const secId = document.getElementById('lib-bulk-existing-sec').value;
      if (!secId) return showToast('يرجى اختيار القسم المستهدف أولاً.', true);
      jobs.push({ sectionId: secId, items: flatItems, sectionMeta: null });
    }
  }

  setBusy(true);
  try {
    let totalIns = 0;
    let totalUpd = 0;
    let totalDel = 0;
    for (const job of jobs) {
      const r = await uploadGroup(client, job.sectionId, job.items, importMode, job.sectionMeta, logEl);
      totalIns += r.inserted;
      totalUpd += r.updated;
      totalDel += r.replacedDeleted;
    }
    const summary = `✅ نُشر للمكتبة (${jobs.length} قسم): أُضيف ${totalIns} • حُدّث ${totalUpd}${totalDel > 0 ? ` • أُزيل قديم ${totalDel}` : ''}.`;
    logEl.textContent = summary;
    showToast(summary);
    broadcastWebControlPing('ALL');
    await Promise.all([state.onMutated?.(), refreshOverview(), refreshAudit()]);
  } catch (err) {
    const msg = err?.message || String(err);
    logEl.textContent = `❌ فشل الاستيراد: ${msg}`;
    showToast(`فشل استيراد المكتبة: ${msg}`, true);
  } finally {
    setBusy(false);
  }
}

export async function exportLibraryJson(sectionId = null) {
  const client = getSupabase();
  if (!client || state.busy) return;
  setBusy(true);
  try {
    const { data, error } = await client.rpc('admin_export_library_json', {
      p_section_id: sectionId || null,
      p_include_hidden: true,
    });
    if (error) throw error;
    const filename = sectionId ? `library_${sectionId}.json` : 'library_all_cloud.json';
    downloadJsonFile(filename, data);
    showToast(`تم تصدير ${filename} (${data?.total_items ?? 0} عنصر) ✅`);
  } catch (err) {
    showToast(`فشل التصدير: ${err?.message || err}`, true);
  } finally {
    setBusy(false);
  }
}

export function syncLibraryBulkSections(sections) {
  state.sections = Array.isArray(sections) ? sections : [];
  const sel = document.getElementById('lib-bulk-existing-sec');
  if (!sel) return;
  const prev = sel.value;
  sel.innerHTML = state.sections
    .map((s) => `<option value="${escapeHtml(s.id)}">${escapeHtml(s.title)} (${escapeHtml(s.id)})</option>`)
    .join('');
  if (prev && state.sections.some((s) => s.id === prev)) {
    sel.value = prev;
  }
}

export function mountLibraryBulk(mountEl, { onMutated } = {}) {
  if (state.mounted || !mountEl) return;
  state.onMutated = onMutated || null;
  mountEl.innerHTML = buildLibraryBulkTemplate();
  state.mounted = true;

  document.getElementById('lib-bulk-target-mode').addEventListener('change', syncTargetVisibility);
  document.getElementById('lib-bulk-new-color-picker').addEventListener('input', (e) => {
    document.getElementById('lib-bulk-new-color').value = e.target.value.toUpperCase();
  });

  document.getElementById('lib-bulk-file').addEventListener('change', async (ev) => {
    const file = ev.target.files?.[0];
    if (!file) return;
    applyParsedJson(await file.text());
  });

  document.getElementById('btn-lib-bulk-parse-paste').addEventListener('click', () => {
    const rawText = document.getElementById('lib-bulk-paste').value.trim();
    if (!rawText) return showToast('الصق نص JSON أولاً في مربع النص.', true);
    applyParsedJson(rawText);
  });

  document.getElementById('btn-lib-bulk-upload').addEventListener('click', handleBulkUpload);
  document.getElementById('btn-lib-bulk-template').addEventListener('click', () => {
    downloadJsonFile('library_template.json', buildSampleLibraryJsonTemplate());
    showToast('تم تحميل قالب JSON الجاهز ✅');
  });
  document.getElementById('btn-lib-export-sec').addEventListener('click', () => {
    const secId = document.getElementById('lib-bulk-existing-sec')?.value;
    if (!secId) return showToast('اختر قسماً أولاً للتصدير.', true);
    exportLibraryJson(secId);
  });
  document.getElementById('btn-lib-export-all').addEventListener('click', () => exportLibraryJson(null));
}
