import { escapeHtml } from '../core/ui_utils.js';

export function buildLibraryBrowserTemplate() {
  return `
    <section class="stack-md">
      <div class="panel glass-card">
        <div class="panel-header-row">
          <h2 class="panel-title">📑 متصفح محتوى المكتبة السحابية والإدارة الجماعية</h2>
          <span id="lb-total-badge" class="badge-pill">0 عنصر</span>
        </div>

        <div class="form-row-3 mb-sm">
          <div class="form-group">
            <label class="field-label" for="lb-filter-sec">القسم</label>
            <select id="lb-filter-sec" class="input">
              <option value="">كل الأقسام</option>
            </select>
          </div>
          <div class="form-group">
            <label class="field-label" for="lb-filter-vis">الحالة</label>
            <select id="lb-filter-vis" class="input">
              <option value="all">الكل (مرئي + مخفي)</option>
              <option value="visible">المرئية فقط</option>
              <option value="hidden">المخفية فقط</option>
            </select>
          </div>
          <div class="form-group">
            <label class="field-label" for="lb-filter-search">بحث في العنوان/المحتوى/المصدر/المعرّف</label>
            <input id="lb-filter-search" class="input" type="text" placeholder="ابحث بكلمة مفتاحية..." />
          </div>
        </div>

        <div class="record-actions mb-sm">
          <button id="btn-lb-search" class="btn btn-gold btn-sm" type="button">🔍 بحث وتحديث</button>
          <button id="btn-lb-select-all" class="btn btn-outline btn-sm" type="button">تحديد الصفحة</button>
          <button id="btn-lb-clear-sel" class="btn btn-outline btn-sm" type="button">إلغاء التحديد</button>
          <span id="lb-selected-count" class="code-tag">المحدد: 0</span>
        </div>

        <div class="sub-box stack-sm mb-sm">
          <div class="form-row-3">
            <div class="form-group">
              <label class="field-label" for="lb-bulk-action">الإجراء الجماعي على المحدد</label>
              <select id="lb-bulk-action" class="input">
                <option value="hide">إخفاء العناصر (hide)</option>
                <option value="show">إظهار العناصر (show)</option>
                <option value="move_section">نقل إلى قسم آخر (move_section)</option>
                <option value="delete">حذف نهائي بدون أشباح (delete)</option>
              </select>
            </div>
            <div id="lb-target-sec-wrap" class="form-group hidden">
              <label class="field-label" for="lb-bulk-target-sec">القسم المستهدف للنقل</label>
              <select id="lb-bulk-target-sec" class="input"></select>
            </div>
            <div class="form-group" style="align-self:end;">
              <button id="btn-lb-run-bulk" class="btn btn-gold btn-block btn-sm" type="button">⚡ تنفيذ الإجراء الجماعي</button>
            </div>
          </div>
        </div>

        <div id="lb-list" class="items-list"></div>

        <div class="panel-header-row mt-sm">
          <button id="btn-lb-prev" class="btn btn-outline btn-sm" type="button">السابق</button>
          <span id="lb-page-info" class="muted-text">صفحة 1 من 1</span>
          <button id="btn-lb-next" class="btn btn-outline btn-sm" type="button">التالي</button>
        </div>
      </div>
    </section>

    <section class="stack-md">
      <div class="panel glass-card">
        <div class="panel-header-row">
          <h2 class="panel-title">🛡️ إخفاء / استعادة عنصر مدمج (content.json)</h2>
          <span id="lb-builtin-count" class="badge-pill">0</span>
        </div>
        <p class="muted-text mb-sm">
          لإخفاء قصة أو دعاء أو حديث مدمج داخل التطبيق فورياً (حتى على نسخ <code class="code-tag">1.3.0+24</code>)، اختر القسم وأدخل المعرّف:
        </p>
        <div class="sub-box mb-sm" style="font-size:12px;line-height:1.7;">
          <strong>أمثلة المعرّفات المدمجة:</strong><br>
          • القصص (<code class="code-tag">stories</code>): <code class="code-tag">s1 .. s25</code><br>
          • الأدعية (<code class="code-tag">duas</code>): <code class="code-tag">d1 .. d25</code><br>
          • الحديث (<code class="code-tag">hadith</code>): <code class="code-tag">h1 .. h8</code><br>
          • الحكم (<code class="code-tag">wisdom</code>): <code class="code-tag">w1 .. w6</code> • الطرائف (<code class="code-tag">jokes</code>): <code class="code-tag">j1 .. j5</code> • القرآن (<code class="code-tag">quran</code>): <code class="code-tag">q1, q2_255, q78..</code>
        </div>
        <form id="lb-builtin-hide-form" class="stack-sm">
          <div class="form-row">
            <div class="form-group">
              <label class="field-label" for="lb-builtin-sec">القسم</label>
              <select id="lb-builtin-sec" class="input"></select>
            </div>
            <div class="form-group">
              <label class="field-label" for="lb-builtin-id">معرّف العنصر المدمج</label>
              <input id="lb-builtin-id" class="input ltr-input" type="text" placeholder="مثال: s1 أو d5" pattern="[a-zA-Z0-9_-]{2,80}" required />
            </div>
          </div>
          <button id="btn-lb-builtin-hide" class="btn btn-outline btn-block" type="submit">إخفاء هذا العنصر المدمج</button>
        </form>
        <div id="lb-builtin-list" class="items-list compact-list mt-sm"></div>
      </div>
    </section>
  `;
}

export function renderLibraryBrowserItemsHtml(items, selectedSet) {
  if (!items.length) {
    return '<p class="muted-text">لا توجد عناصر سحابية مطابقة لمعايير البحث الحالية.</p>';
  }
  return items
    .map((item) => {
      const vis = item.is_visible !== false;
      const checked = selectedSet.has(item.id) ? 'checked' : '';
      const preview = (item.content || '').slice(0, 140);
      return `
        <article class="record-card">
          <div class="record-top">
            <div class="record-actions">
              <input type="checkbox" data-lb-select="${escapeHtml(item.id)}" ${checked} />
              <span class="badge-pill">${escapeHtml(item.section_id)}</span>
              <span class="code-tag">${escapeHtml(item.id)}</span>
              <strong>${escapeHtml(item.title)}</strong>
            </div>
            <div class="record-actions">
              <span class="${vis ? 'badge-visible' : 'badge-hidden'}">${vis ? 'مرئي' : 'مخفي'}</span>
              <button class="btn btn-outline btn-sm" type="button" data-lb-edit="${escapeHtml(item.id)}">تعديل</button>
              <button class="btn btn-outline btn-sm" type="button" data-lb-toggle="${escapeHtml(item.id)}" data-lb-next="${vis ? 'false' : 'true'}">${vis ? 'إخفاء' : 'إظهار'}</button>
              <button class="btn btn-danger-outline btn-sm" type="button" data-lb-delete="${escapeHtml(item.id)}">حذف</button>
            </div>
          </div>
          ${item.subtitle ? `<div class="gold-text muted-text">${escapeHtml(item.subtitle)}</div>` : ''}
          <p class="muted-text">${escapeHtml(preview)}${(item.content || '').length > 140 ? '…' : ''}</p>
          ${item.source_ref ? `<span class="muted-text">📚 المصدر: ${escapeHtml(item.source_ref)}</span>` : ''}
        </article>
      `;
    })
    .join('');
}

export function renderHiddenBuiltinLibraryHtml(hiddenItems) {
  if (!hiddenItems.length) {
    return '<p class="muted-text">لا توجد عناصر مدمجة مخفية حالياً.</p>';
  }
  return hiddenItems
    .map(
      (it) => `
      <div class="record-card">
        <div class="record-top">
          <div class="record-actions">
            <span class="badge-pill">${escapeHtml(it.section_id)}</span>
            <span class="code-tag">${escapeHtml(it.id)}</span>
          </div>
          <button
            class="btn btn-outline btn-sm"
            type="button"
            data-lb-restore-builtin="${escapeHtml(it.id)}"
            data-lb-restore-sec="${escapeHtml(it.section_id)}"
          >استعادة</button>
        </div>
      </div>
    `,
    )
    .join('');
}
