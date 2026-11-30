import { escapeHtml } from '../core/ui_utils.js';
import { LIBRARY_ICON_OPTIONS } from './library_json_validator.js';

export function buildLibraryIconOptionsHtml() {
  return LIBRARY_ICON_OPTIONS.map(
    ([val, label]) => `<option value="${escapeHtml(val)}">${escapeHtml(label)}</option>`,
  ).join('');
}

export function buildLibraryBulkTemplate() {
  return `
    <div class="panel glass-card mb-md" id="lib-bulk-panel">
      <div class="panel-header-row">
        <h2 class="panel-title">📦 الاستيراد والتصدير الجماعي للمكتبة (JSON)</h2>
        <span id="lib-bulk-badge" class="badge-pill">JSON جاهز</span>
      </div>

      <div class="info-banner mb-sm">
        ℹ️ يدعم الاستيراد 4 صيغ تلقائياً: <strong>ملف هرمي بأقسام فرعية (<code class="code-tag">sub_sections</code>)</strong>، أو <strong>قسم + عناصر</strong>، أو <strong>مصفوفة عناصر</strong>، أو <strong>ملف متعدد الأقسام</strong>. تُرفع كل دفعة باستدعاء واحد وتحديث فوري للاعبين.
      </div>

      <div class="stack-sm">
        <div class="form-row">
          <div class="form-group">
            <label class="field-label" for="lib-bulk-target-mode">وجهة الاستيراد</label>
            <select id="lib-bulk-target-mode" class="input">
              <option value="existing">إضافة إلى قسم موجود</option>
              <option value="new">إنشاء قسم جديد + استيراد محتواه دفعة واحدة</option>
              <option value="multi">استيراد متعدد الأقسام تلقائياً من الملف</option>
            </select>
          </div>
          <div id="lib-bulk-existing-wrap" class="form-group">
            <label class="field-label" for="lib-bulk-existing-sec">القسم المستهدف</label>
            <select id="lib-bulk-existing-sec" class="input"></select>
          </div>
        </div>

        <div id="lib-bulk-new-fields" class="stack-sm hidden">
          <div class="form-row">
            <div class="form-group">
              <label class="field-label" for="lib-bulk-new-id">معرّف القسم الجديد (إنجليزي صغير)</label>
              <input id="lib-bulk-new-id" class="input ltr-input" type="text" placeholder="مثال: companions_stories" />
            </div>
            <div class="form-group">
              <label class="field-label" for="lib-bulk-new-title">اسم القسم العربي</label>
              <input id="lib-bulk-new-title" class="input" type="text" placeholder="مثال: شمائل الصحابة" />
            </div>
          </div>
          <div class="form-row-3">
            <div class="form-group">
              <label class="field-label" for="lib-bulk-new-icon">الأيقونة</label>
              <select id="lib-bulk-new-icon" class="input">${buildLibraryIconOptionsHtml()}</select>
            </div>
            <div class="form-group">
              <label class="field-label" for="lib-bulk-new-color">اللون</label>
              <div class="color-row">
                <input id="lib-bulk-new-color" class="input ltr-input" type="text" value="#D4AF37" />
                <input id="lib-bulk-new-color-picker" class="color-swatch" type="color" value="#d4af37" />
              </div>
            </div>
            <div class="form-group">
              <label class="field-label" for="lib-bulk-new-sort">الترتيب</label>
              <input id="lib-bulk-new-sort" class="input" type="number" value="80" />
            </div>
          </div>
        </div>

        <div class="form-row">
          <div class="form-group">
            <label class="field-label" for="lib-bulk-import-mode">نمط الدمج</label>
            <select id="lib-bulk-import-mode" class="input">
              <option value="append">إضافة وتحديث (يحفظ العناصر السحابية السابقة)</option>
              <option value="replace_section">استبدال سحابة القسم (يحذف السحابي القديم غير الموجود بالملف)</option>
            </select>
          </div>
          <div class="form-group">
            <label class="field-label" for="lib-bulk-file">اختر ملف JSON</label>
            <input id="lib-bulk-file" class="input" type="file" accept=".json,application/json" />
          </div>
        </div>

        <div class="form-group">
          <label class="field-label" for="lib-bulk-paste">أو الصق نص JSON مباشرةً ثم اضغط «فحص النص»</label>
          <textarea id="lib-bulk-paste" class="input ltr-input" rows="3" placeholder='[{"title":"قصة...","subtitle":"قصص الصحابة","content":"...","source_ref":"..."}]'></textarea>
        </div>

        <div id="lib-bulk-report" class="muted-text" style="font-size:13px;line-height:1.7;"></div>

        <div class="record-actions">
          <button id="btn-lib-bulk-parse-paste" class="btn btn-outline btn-sm" type="button">🔍 فحص النص الملصق</button>
          <button id="btn-lib-bulk-upload" class="btn btn-gold btn-sm" type="button" disabled>⬆️ رفع ونشر للمكتبة فوراً</button>
          <button id="btn-lib-bulk-template" class="btn btn-outline btn-sm" type="button">📥 تحميل قالب JSON</button>
          <button id="btn-lib-export-sec" class="btn btn-outline btn-sm" type="button">📤 تصدير القسم</button>
          <button id="btn-lib-export-all" class="btn btn-outline btn-sm" type="button">📤 تصدير الكل</button>
        </div>

        <div id="lib-bulk-progress" class="muted-text" style="font-size:12.5px;"></div>
      </div>
    </div>
  `;
}

export function renderLibraryBulkReportHtml({ detectedFormat, groups, totalItems, errors, warnings }) {
  if (errors.length > 0) {
    const errHtml = errors.slice(0, 8).map((e) => `• ${escapeHtml(e)}`).join('<br>');
    return {
      badgeText: `❌ ${errors.length} خطأ`,
      canUpload: false,
      html: `<strong style="color:#f87171;">أخطاء تمنع الرفع (${errors.length}):</strong><br>${errHtml}`,
    };
  }

  if (totalItems === 0) {
    return { badgeText: 'JSON جاهز', canUpload: false, html: '' };
  }

  const formatLabel = detectedFormat === 'hierarchical_section'
    ? 'ملف هرمي بأقسام فرعية (sub_sections)'
    : detectedFormat === 'multi_section'
      ? `ملف متعدد الأقسام (${groups.length} أقسام)`
      : detectedFormat === 'single_object'
        ? 'ملف قسم + عناصر'
        : 'مصفوفة عناصر';

  const totalSubSections = groups.reduce((acc, g) => acc + (g.subSections?.length || 0), 0);
  const parts = [
    `<strong style="color:#34d399;">✅ تم فحص ${totalItems} عنصراً بنجاح</strong> — ${escapeHtml(formatLabel)}${totalSubSections > 0 ? ` (${totalSubSections} أقسام فرعية)` : ''}.`,
  ];

  const groupSummary = groups
    .map((g) => `<span class="code-tag">${escapeHtml(g.sectionId || 'القسم المحدد')}: ${g.items.length}</span>`)
    .join(' ');
  parts.push(`<div class="mt-xs">${groupSummary}</div>`);

  const allSubs = groups.flatMap((g) => g.subSections || []);
  if (allSubs.length > 0) {
    const subTags = allSubs
      .map((s) => `<span class="badge-pill">${escapeHtml(s.title)} (${s.count})</span>`)
      .join(' ');
    parts.push(`<div class="mt-xs">${subTags}</div>`);
  }

  const previewItems = groups.flatMap((g) => g.items.map((it) => ({ ...it, _sec: g.sectionId }))).slice(0, 3);
  if (previewItems.length > 0) {
    const prevRows = previewItems
      .map((it) => `• <strong>${escapeHtml(it.title)}</strong>${it.subtitle ? ` (${escapeHtml(it.subtitle)})` : ''} — ${escapeHtml(it.content.slice(0, 70))}${it.content.length > 70 ? '…' : ''}`)
      .join('<br>');
    parts.push(`<div class="sub-box mt-xs" style="font-size:12px;"><strong>معاينة سريعة:</strong><br>${prevRows}</div>`);
  }

  if (warnings.length > 0) {
    parts.push(
      `<div style="color:#fbbf24;margin-top:4px;">تنبيهات غير مانعة (${warnings.length}): ` +
        warnings.slice(0, 3).map((w) => escapeHtml(w)).join(' | ') +
        '</div>',
    );
  }

  return {
    badgeText: `✅ ${totalItems} عنصر جاهز`,
    canUpload: true,
    html: parts.join(''),
  };
}
