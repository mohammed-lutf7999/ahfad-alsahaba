import { escapeHtml, formatDateDisplay } from '../core/ui_utils.js';

export function buildOwnerChatsTemplate() {
  return `
    <section class="stack-md">
      <div class="panel glass-card">
        <div class="panel-header-row">
          <h2 class="panel-title">🔒 رقابة المالك الحصرية (المحادثات الخاصة والكتائب)</h2>
          <span class="badge-pill">👑 Owner Only</span>
        </div>
        <p class="muted-text mb-sm">كل عملية فحص أو إجراء رقابي تُوثَّق تلقائياً في سجل التدقيق وفق سياسة الخصوصية المعتمدة.</p>
        <div class="subtabs-bar mb-sm">
          <button class="subtab-btn active" data-owner-scope="private" type="button">💬 المحادثات الخاصة (1-to-1)</button>
          <button class="subtab-btn" data-owner-scope="guild" type="button">🛡️ محادثات الكتائب (القبائل)</button>
        </div>

        <div id="owner-user-filter-banner" class="selected-pill hidden mb-sm">
          <span id="owner-user-filter-text"></span>
          <button id="btn-owner-clear-user-filter" class="btn btn-outline btn-sm" type="button">إلغاء التصفية ✖</button>
        </div>

        <div id="owner-private-controls" class="stack-sm mb-sm">
          <div class="search-row">
            <input id="owner-chat-query" class="input" type="text" placeholder="ابحث باسم اللاعب، كود SAH-XXXX أو كلمة في آخر رسالة..." />
            <select id="owner-chat-filter" class="input" style="max-width: 170px;">
              <option value="all">الكل</option>
              <option value="reported">بلاغات نشطة ⚠️</option>
              <option value="frozen">محادثات مجمدة ❄️</option>
              <option value="flagged">مخالفات فلتر 🛡️</option>
            </select>
            <button id="btn-owner-chat-search" class="btn btn-gold btn-sm" type="button">بحث</button>
          </div>
        </div>

        <div id="owner-guild-controls" class="search-row mb-sm hidden">
          <input id="owner-guild-query" class="input" type="text" placeholder="ابحث باسم الكتيبة (القبيلة)..." />
          <button id="btn-owner-guild-search" class="btn btn-gold btn-sm" type="button">بحث</button>
        </div>

        <div id="owner-conversations-list" class="items-list"></div>
      </div>
    </section>

    <section class="panel glass-card">
      <div class="panel-header-row">
        <h2 id="owner-viewer-title" class="panel-title">📜 عارض تفاصيل المحادثة</h2>
        <span id="owner-viewer-status-pill" class="badge-pill">اختر محادثة</span>
      </div>
      <div id="owner-viewer-actions" class="record-actions mb-sm hidden"></div>
      <div id="owner-viewer-search-row" class="search-row mb-sm hidden">
        <input id="owner-thread-search" class="input" type="text" placeholder="ابحث بكلمة داخل نص هذه المحادثة..." />
        <button id="btn-owner-thread-search" class="btn btn-outline btn-sm" type="button">بحث داخلي</button>
      </div>
      <div id="owner-viewer-reports" class="stack-sm mb-sm"></div>
      <div id="owner-viewer-messages" class="items-list">
        <p class="muted-text">اختر محادثة من القائمة اليمنى لفحص أطرافها وسجل الحوار الكامل وإجراء الرقابة.</p>
      </div>
    </section>
  `;
}

export function renderPrivateThreadsListHtml(threads, selectedKey) {
  if (!threads.length) {
    return '<p class="muted-text">لا توجد محادثات خاصة مطابقة لمعايير البحث الحالية.</p>';
  }
  return threads
    .map((t) => {
      const active = t.conversation_key === selectedKey ? 'selected-card' : '';
      const flags = [
        t.has_active_reports ? `<span class="badge-pill danger-pill">⚠️ ${escapeHtml(t.open_reports_count || 1)} بلاغ</span>` : '',
        t.is_frozen ? '<span class="badge-pill danger-pill">❄️ مجمدة</span>' : '',
        Number(t.ethics_flag_count || 0) > 0 ? `<span class="badge-pill">🛡️ ${escapeHtml(t.ethics_flag_count)}</span>` : '',
      ].filter(Boolean).join(' ');

      return `
        <article class="record-card ${active} ${t.has_active_reports ? 'danger-tint' : ''}">
          <div class="record-top">
            <div>
              <strong>${escapeHtml(t.user_a_name)} (${escapeHtml(t.user_a_code || '—')}) ↔ ${escapeHtml(t.user_b_name)} (${escapeHtml(t.user_b_code || '—')})</strong>
              <div class="muted-text">${escapeHtml(t.message_count || 0)} رسالة • آخر نشاط: ${escapeHtml(formatDateDisplay(t.last_message_at))}</div>
            </div>
            <div class="record-actions">${flags}</div>
          </div>
          <div class="quote-box mt-xs">${escapeHtml(t.last_message_preview || '(لا توجد معاينة)')}</div>
          <div class="record-actions mt-xs">
            <button class="btn btn-gold btn-sm" type="button" data-owner-open-thread="${escapeHtml(t.conversation_key)}">فحص الحوار 🔍</button>
          </div>
        </article>
      `;
    })
    .join('');
}

export function renderGuildChatsListHtml(guilds, selectedId) {
  if (!guilds.length) {
    return '<p class="muted-text">لا توجد كتائب مسجلة مطابقة للبحث.</p>';
  }
  return guilds
    .map((g) => `
      <article class="record-card ${g.guild_id === selectedId ? 'selected-card' : ''}">
        <div class="record-top">
          <div>
            <strong>🛡️ ${escapeHtml(g.guild_name)}</strong>
            <div class="muted-text">${escapeHtml(g.members_count || 0)} عضو • رسائل 24س: ${escapeHtml(g.messages_24h || 0)}</div>
          </div>
          <button class="btn btn-gold btn-sm" type="button" data-owner-open-guild="${escapeHtml(g.guild_id)}">فحص ديوان الكتيبة 🔍</button>
        </div>
        ${g.last_message_preview ? `<div class="quote-box mt-xs">${escapeHtml(g.last_message_preview)}</div>` : ''}
      </article>
    `)
    .join('');
}

export function renderPrivateThreadMessagesHtml(conv, messages) {
  if (!messages.length) {
    return '<p class="muted-text">لا توجد رسائل نشطة في هذه المحادثة (قد تكون انتهت مدة TTL).</p>';
  }
  const nameOf = (uid) => (uid === conv.user_a_id ? conv.user_a_name : conv.user_b_name);
  return messages
    .map((m) => {
      const isA = m.sender_id === conv.user_a_id;
      const tags = [
        m.is_reported ? '<span class="badge-pill danger-pill">🚨 مُبلَّغ عنها</span>' : '',
        m.preserved_until ? '<span class="badge-pill">🧊 محفوظة للدليل</span>' : '',
        m.is_deleted_by_admin ? '<span class="badge-pill">🗑️ محذوفة إدارياً</span>' : '',
        m.message_kind && m.message_kind !== 'text' ? `<span class="badge-pill">${escapeHtml(m.message_kind)}</span>` : '',
      ].filter(Boolean).join(' ');

      return `
        <article class="record-card ${m.is_reported ? 'danger-tint' : ''}" style="border-right: 3px solid ${isA ? '#D4AF37' : '#2E8B57'};">
          <div class="record-top">
            <div>
              <strong>${escapeHtml(nameOf(m.sender_id))}</strong>
              <span class="muted-text"> • ${escapeHtml(formatDateDisplay(m.created_at))}</span>
            </div>
            <div class="record-actions">${tags}</div>
          </div>
          <div class="quote-box mt-xs">${escapeHtml(m.content)}</div>
          ${!m.is_deleted_by_admin ? `
            <div class="record-actions mt-xs">
              <button class="btn btn-danger-outline btn-sm" type="button" data-owner-del-pm="${escapeHtml(m.id)}">حذف هذه الرسالة 🗑️</button>
            </div>
          ` : ''}
        </article>
      `;
    })
    .join('');
}

export function renderGuildMessagesHtml(messages) {
  if (!messages.length) {
    return '<p class="muted-text">لا توجد رسائل في ديوان هذه الكتيبة خلال آخر 24 ساعة.</p>';
  }
  return messages
    .map((m) => `
      <article class="record-card">
        <div class="record-top">
          <div>
            <strong>${escapeHtml(m.display_name || 'فارس')} (${escapeHtml(m.player_code || '—')})</strong>
            <span class="muted-text"> • ${escapeHtml(formatDateDisplay(m.created_at))}</span>
          </div>
          <div class="record-actions">
            <button class="btn btn-danger-outline btn-sm" type="button" data-owner-del-guild-msg="${escapeHtml(m.id)}">حذف</button>
            <button class="btn btn-outline btn-sm" type="button" data-owner-mute-guild-user="${escapeHtml(m.user_id)}">كتم 24س</button>
          </div>
        </div>
        ${m.reply_preview ? `<div class="muted-text">↩️ رد على: ${escapeHtml(m.reply_preview)}</div>` : ''}
        <div class="quote-box mt-xs">${escapeHtml(m.content)}</div>
      </article>
    `)
    .join('');
}
