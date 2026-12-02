import { refreshAudit } from '../core/app_bus.js';
import { broadcastWebControlPing } from '../core/rest_broadcast.js';
import { adminState, getSupabase } from '../core/supabase_client.js';
import { escapeHtml, showToast } from '../core/ui_utils.js';
import {
  buildOwnerChatsTemplate,
  renderGuildChatsListHtml,
  renderGuildMessagesHtml,
  renderPrivateThreadMessagesHtml,
  renderPrivateThreadsListHtml,
} from './mod_owner_chats_view.js';

const state = {
  mounted: false,
  scope: 'private',
  userFilterId: null,
  userFilterName: '',
  selectedThreadKey: null,
  selectedConv: null,
  selectedGuildId: null,
};

function updateUserFilterBanner() {
  const banner = document.getElementById('owner-user-filter-banner');
  const txt = document.getElementById('owner-user-filter-text');
  if (!banner || !txt) return;
  if (state.userFilterId) {
    txt.textContent = `🎯 عرض المحادثات الخاصة للاعب: ${state.userFilterName || state.userFilterId.slice(0, 8)}`;
    banner.classList.remove('hidden');
  } else {
    banner.classList.add('hidden');
  }
}

function setScope(scope) {
  state.scope = scope;
  document.querySelectorAll('button[data-owner-scope]').forEach((b) =>
    b.classList.toggle('active', b.dataset.ownerScope === scope),
  );
  document.getElementById('owner-private-controls')?.classList.toggle('hidden', scope !== 'private');
  document.getElementById('owner-guild-controls')?.classList.toggle('hidden', scope !== 'guild');
  loadOwnerChatsList();
}

async function moderatePrivate(action, extra = {}) {
  const client = getSupabase();
  if (!client || !state.selectedThreadKey) return;
  try {
    const { error } = await client.rpc('owner_moderate_private_conversation', {
      p_action: action,
      p_conversation_key: state.selectedThreadKey,
      p_message_id: extra.messageId || null,
      p_target_user_id: extra.targetUserId || null,
      p_reason: extra.reason || 'إجراء رقابي من المالك عبر لوحة الويب',
    });
    if (error) throw error;
    showToast('تم تنفيذ الإجراء الرقابي وتوثيقه في سجل التدقيق ✅');
    if (action === 'deny_user_private_chat' && extra.targetUserId) {
      broadcastWebControlPing('SINGLE', extra.targetUserId);
    }
    await Promise.all([
      inspectPrivateThread(state.selectedThreadKey),
      loadOwnerChatsList(),
      refreshAudit(),
    ]);
  } catch (err) {
    showToast(`فشل الإجراء الرقابي: ${err.message}`, true);
  }
}

async function moderateGuildMsg(action, messageId = null, userId = null) {
  const client = getSupabase();
  if (!client) return;
  try {
    const { data, error } = await client.rpc('admin_moderate_diwan', {
      p_action: action,
      p_message_id: messageId,
      p_target_user_id: userId,
      p_mute_hours: 24,
      p_reason: 'إجراء رقابي من المالك في ديوان الكتيبة',
    });
    if (error) throw error;
    showToast('تم تنفيذ الإجراء في ديوان الكتيبة ✅');
    if (action === 'mute_user' && userId) {
      broadcastWebControlPing(data?.player_code || 'SINGLE', userId);
    }
    if (state.selectedGuildId) {
      await Promise.all([inspectGuildChat(state.selectedGuildId), refreshAudit()]);
    }
  } catch (err) {
    showToast(`فشل الإجراء: ${err.message}`, true);
  }
}

async function inspectPrivateThread(conversationKey, search = '') {
  const client = getSupabase();
  if (!client || !conversationKey) return;
  state.selectedThreadKey = conversationKey;
  try {
    const { data, error } = await client.rpc('owner_inspect_private_conversation', {
      p_conversation_key: conversationKey,
      p_search: search,
      p_limit: 80,
      p_offset: 0,
    });
    if (error) throw error;
    const conv = data?.conversation;
    const messages = Array.isArray(data?.messages) ? data.messages : [];
    const reports = Array.isArray(data?.reports) ? data.reports : [];
    state.selectedConv = conv;

    document.getElementById('owner-viewer-title').textContent =
      `💬 ${conv.user_a_name} ↔ ${conv.user_b_name}`;
    document.getElementById('owner-viewer-status-pill').textContent =
      conv.is_frozen ? '❄️ محادثة مجمدة' : `${messages.length} رسالة`;

    const actionsEl = document.getElementById('owner-viewer-actions');
    actionsEl.classList.remove('hidden');
    actionsEl.innerHTML = `
      <button class="btn ${conv.is_frozen ? 'btn-gold' : 'btn-danger-outline'} btn-sm" type="button" id="btn-owner-toggle-freeze">
        ${conv.is_frozen ? '🔓 فك تجميد المحادثة' : '❄️ تجميد المحادثة'}
      </button>
      <button class="btn btn-outline btn-sm" type="button" id="btn-owner-deny-a">🚫 منع الخاص عن ${escapeHtml(conv.user_a_name)}</button>
      <button class="btn btn-outline btn-sm" type="button" id="btn-owner-deny-b">🚫 منع الخاص عن ${escapeHtml(conv.user_b_name)}</button>
      ${conv.has_active_reports ? '<button class="btn btn-gold btn-sm" type="button" id="btn-owner-resolve-reports">✅ إغلاق البلاغات</button>' : ''}
    `;

    document.getElementById('btn-owner-toggle-freeze').addEventListener('click', () => {
      if (conv.is_frozen) {
        moderatePrivate('unfreeze_thread', { reason: 'فك تجميد المحادثة من المالك' });
      } else {
        const reason = window.prompt('اكتب سبب تجميد المحادثة (اختياري):', 'تجميد رقابي من المالك');
        if (reason !== null) moderatePrivate('freeze_thread', { reason });
      }
    });
    document.getElementById('btn-owner-deny-a').addEventListener('click', () => {
      if (window.confirm(`منع المحادثات الخاصة نهائياً عن «${conv.user_a_name}»؟`)) {
        moderatePrivate('deny_user_private_chat', { targetUserId: conv.user_a_id, reason: 'سحب صلاحية المحادثات الخاصة' });
      }
    });
    document.getElementById('btn-owner-deny-b').addEventListener('click', () => {
      if (window.confirm(`منع المحادثات الخاصة نهائياً عن «${conv.user_b_name}»؟`)) {
        moderatePrivate('deny_user_private_chat', { targetUserId: conv.user_b_id, reason: 'سحب صلاحية المحادثات الخاصة' });
      }
    });
    document.getElementById('btn-owner-resolve-reports')?.addEventListener('click', () => {
      moderatePrivate('resolve_reports', { reason: 'مراجعة وإغلاق بلاغات المحادثة' });
    });

    document.getElementById('owner-viewer-search-row').classList.remove('hidden');

    const reportsEl = document.getElementById('owner-viewer-reports');
    reportsEl.innerHTML = reports.length
      ? reports.map((r) => `
          <div class="record-card danger-tint">
            <strong>🚨 بلاغ (${escapeHtml(r.status)})</strong> — ${escapeHtml(r.reason)}
          </div>
        `).join('')
      : '';

    const msgEl = document.getElementById('owner-viewer-messages');
    msgEl.innerHTML = renderPrivateThreadMessagesHtml(conv, messages);
    msgEl.querySelectorAll('button[data-owner-del-pm]').forEach((b) =>
      b.addEventListener('click', () => {
        if (window.confirm('تأكيد حذف هذه الرسالة ومسح أثرها من معاينة المحادثة؟')) {
          moderatePrivate('delete_message', { messageId: b.dataset.ownerDelPm, reason: 'حذف رسالة مخالفة من المالك' });
        }
      }),
    );
    await refreshAudit();
  } catch (err) {
    showToast(`تعذر فتح المحادثة: ${err.message}`, true);
  }
}

async function inspectGuildChat(guildId) {
  const client = getSupabase();
  if (!client || !guildId) return;
  state.selectedGuildId = guildId;
  try {
    const { data, error } = await client.rpc('owner_inspect_guild_chat', {
      p_guild_id: guildId,
      p_limit: 80,
    });
    if (error) throw error;
    const g = data?.guild || {};
    const messages = Array.isArray(data?.messages) ? data.messages : [];
    document.getElementById('owner-viewer-title').textContent = `🛡️ ديوان كتيبة: ${g.name || ''}`;
    document.getElementById('owner-viewer-status-pill').textContent = `${g.members_count || 0} عضو • ${messages.length} رسالة`;
    document.getElementById('owner-viewer-actions').classList.add('hidden');
    document.getElementById('owner-viewer-search-row').classList.add('hidden');
    document.getElementById('owner-viewer-reports').innerHTML = '';

    const msgEl = document.getElementById('owner-viewer-messages');
    msgEl.innerHTML = renderGuildMessagesHtml(messages);
    msgEl.querySelectorAll('button[data-owner-del-guild-msg]').forEach((b) =>
      b.addEventListener('click', () => moderateGuildMsg('delete_message', b.dataset.ownerDelGuildMsg)),
    );
    msgEl.querySelectorAll('button[data-owner-mute-guild-user]').forEach((b) =>
      b.addEventListener('click', () => moderateGuildMsg('mute_user', null, b.dataset.ownerMuteGuildUser)),
    );
    await refreshAudit();
  } catch (err) {
    showToast(`تعذر فتح ديوان الكتيبة: ${err.message}`, true);
  }
}

export async function loadOwnerChatsList() {
  if (!adminState.isOwner) return;
  const client = getSupabase();
  if (!client) return;
  const listEl = document.getElementById('owner-conversations-list');
  if (!listEl) return;
  updateUserFilterBanner();

  try {
    if (state.scope === 'private') {
      const { data, error } = await client.rpc('owner_list_private_conversations', {
        p_query: document.getElementById('owner-chat-query')?.value?.trim() || '',
        p_filter: document.getElementById('owner-chat-filter')?.value || 'all',
        p_user_id: state.userFilterId || null,
        p_limit: 40,
        p_offset: 0,
      });
      if (error) throw error;
      const rows = Array.isArray(data) ? data : [];
      listEl.innerHTML = renderPrivateThreadsListHtml(rows, state.selectedThreadKey);
      listEl.querySelectorAll('button[data-owner-open-thread]').forEach((b) =>
        b.addEventListener('click', () => inspectPrivateThread(b.dataset.ownerOpenThread)),
      );
    } else {
      const { data, error } = await client.rpc('owner_list_guild_chats', {
        p_query: document.getElementById('owner-guild-query')?.value?.trim() || '',
        p_limit: 40,
      });
      if (error) throw error;
      const rows = Array.isArray(data) ? data : [];
      listEl.innerHTML = renderGuildChatsListHtml(rows, state.selectedGuildId);
      listEl.querySelectorAll('button[data-owner-open-guild]').forEach((b) =>
        b.addEventListener('click', () => inspectGuildChat(b.dataset.ownerOpenGuild)),
      );
    }
  } catch (err) {
    showToast(`تعذر تحميل قائمة الرقابة: ${err.message}`, true);
  }
}

export function setOwnerUserFilter(userId, displayName = '') {
  state.userFilterId = userId || null;
  state.userFilterName = displayName || '';
  state.scope = 'private';
  setScope('private');
}

export function mountOwnerChatsAudit(container) {
  if (state.mounted || !container) return;
  container.innerHTML = buildOwnerChatsTemplate();
  state.mounted = true;

  container.querySelectorAll('button[data-owner-scope]').forEach((b) =>
    b.addEventListener('click', () => setScope(b.dataset.ownerScope)),
  );
  document.getElementById('btn-owner-chat-search').addEventListener('click', loadOwnerChatsList);
  document.getElementById('owner-chat-filter').addEventListener('change', loadOwnerChatsList);
  document.getElementById('owner-chat-query').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      loadOwnerChatsList();
    }
  });
  document.getElementById('btn-owner-guild-search').addEventListener('click', loadOwnerChatsList);
  document.getElementById('owner-guild-query').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      loadOwnerChatsList();
    }
  });
  document.getElementById('btn-owner-clear-user-filter').addEventListener('click', () => {
    state.userFilterId = null;
    state.userFilterName = '';
    loadOwnerChatsList();
  });
  document.getElementById('btn-owner-thread-search').addEventListener('click', () => {
    if (state.selectedThreadKey) {
      inspectPrivateThread(
        state.selectedThreadKey,
        document.getElementById('owner-thread-search')?.value?.trim() || '',
      );
    }
  });
}
