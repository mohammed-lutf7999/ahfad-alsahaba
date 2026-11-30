import { refreshAudit, refreshOverview, toggleEntityVisibility } from '../core/app_bus.js';
import { broadcastWebControlPing } from '../core/rest_broadcast.js';
import { getSupabase } from '../core/supabase_client.js';
import { escapeHtml, showToast } from '../core/ui_utils.js';
import {
  buildLibraryBrowserTemplate,
  renderHiddenBuiltinLibraryHtml,
  renderLibraryBrowserItemsHtml,
} from './cms_library_browser_view.js';

const state = {
  mounted: false,
  busyCount: 0,
  sections: [],
  items: [],
  hiddenBuiltins: [],
  selectedIds: new Set(),
  page: 1,
  pageSize: 25,
  totalCount: 0,
  totalPages: 1,
  onMutated: null,
  onEditItem: null,
};

function isBusy() {
  return state.busyCount > 0;
}

function syncBusyUi() {
  const busy = isBusy();
  const ids = [
    'btn-lb-search',
    'btn-lb-select-all',
    'btn-lb-clear-sel',
    'btn-lb-run-bulk',
    'btn-lb-builtin-hide',
  ];
  ids.forEach((id) => {
    const el = document.getElementById(id);
    if (el) el.disabled = busy;
  });
  const prevBtn = document.getElementById('btn-lb-prev');
  const nextBtn = document.getElementById('btn-lb-next');
  if (prevBtn) prevBtn.disabled = busy || state.page <= 1;
  if (nextBtn) nextBtn.disabled = busy || state.page >= state.totalPages;
  document.querySelectorAll('#lb-list button, #lb-builtin-list button').forEach((b) => {
    b.disabled = busy;
  });
}

function beginBusy() {
  state.busyCount += 1;
  syncBusyUi();
}

function endBusy() {
  state.busyCount = Math.max(0, state.busyCount - 1);
  syncBusyUi();
}

function updateSelectedBadge() {
  const el = document.getElementById('lb-selected-count');
  if (el) el.textContent = `المحدد: ${state.selectedIds.size}`;
}

function renderListAndFooter() {
  const listEl = document.getElementById('lb-list');
  const totalEl = document.getElementById('lb-total-badge');
  const pageInfo = document.getElementById('lb-page-info');
  const builtinList = document.getElementById('lb-builtin-list');
  const builtinCount = document.getElementById('lb-builtin-count');

  if (totalEl) totalEl.textContent = `${state.totalCount} عنصر`;
  if (pageInfo) pageInfo.textContent = `صفحة ${state.page} من ${state.totalPages} (إجمالي ${state.totalCount})`;
  if (listEl) listEl.innerHTML = renderLibraryBrowserItemsHtml(state.items, state.selectedIds);
  if (builtinList) builtinList.innerHTML = renderHiddenBuiltinLibraryHtml(state.hiddenBuiltins);
  if (builtinCount) builtinCount.textContent = String(state.hiddenBuiltins.length);
  updateSelectedBadge();
  syncBusyUi();
}

export function syncLibraryBrowserMeta(sections, hiddenBuiltins = []) {
  state.sections = Array.isArray(sections) ? sections : [];
  state.hiddenBuiltins = Array.isArray(hiddenBuiltins) ? hiddenBuiltins : [];

  const filterSel = document.getElementById('lb-filter-sec');
  const targetSel = document.getElementById('lb-bulk-target-sec');
  const builtinSel = document.getElementById('lb-builtin-sec');
  const optsHtml = state.sections
    .map((s) => `<option value="${escapeHtml(s.id)}">${escapeHtml(s.title)} (${escapeHtml(s.id)})</option>`)
    .join('');

  if (filterSel) {
    const prev = filterSel.value;
    filterSel.innerHTML = '<option value="">كل الأقسام</option>' + optsHtml;
    if (prev && state.sections.some((s) => s.id === prev)) filterSel.value = prev;
  }
  if (targetSel) {
    const prev = targetSel.value;
    targetSel.innerHTML = optsHtml;
    if (prev && state.sections.some((s) => s.id === prev)) targetSel.value = prev;
  }
  if (builtinSel) {
    const prev = builtinSel.value;
    builtinSel.innerHTML = optsHtml;
    if (prev && state.sections.some((s) => s.id === prev)) builtinSel.value = prev;
  }
  if (state.mounted) renderListAndFooter();
}

export async function loadLibraryBrowser({ resetPage = false } = {}) {
  const client = getSupabase();
  if (!client || !state.mounted) return;
  if (resetPage) {
    state.page = 1;
    state.selectedIds.clear();
  }
  const secId = document.getElementById('lb-filter-sec')?.value || null;
  const vis = document.getElementById('lb-filter-vis')?.value || 'all';
  const search = document.getElementById('lb-filter-search')?.value.trim() || '';

  beginBusy();
  try {
    const { data, error } = await client.rpc('admin_browse_library_items', {
      p_section_id: secId || null,
      p_visibility: vis,
      p_search: search,
      p_page: state.page,
      p_page_size: state.pageSize,
    });
    if (error) throw error;
    const rows = Array.isArray(data?.items) ? data.items : [];
    const total = Number(data?.total_count || 0);
    const totalPages = Math.max(1, Number(data?.total_pages || Math.ceil(total / state.pageSize) || 1));
    if (rows.length === 0 && total > 0 && state.page > totalPages) {
      state.page = totalPages;
      endBusy();
      return loadLibraryBrowser();
    }
    state.items = rows;
    state.totalCount = total;
    state.totalPages = totalPages;
    renderListAndFooter();
  } catch (err) {
    showToast(`تعذر تحميل متصفح المكتبة: ${err?.message || err}`, true);
  } finally {
    endBusy();
  }
}

async function runBulkAction(action, ids, targetSectionId = null) {
  const client = getSupabase();
  if (!client || isBusy()) return;
  if (!ids.length) return showToast('حدد عنصراً واحداً على الأقل أولاً.', true);

  if (
    action === 'delete' &&
    !window.confirm(`هل أنت متأكد من الحذف النهائي لعدد (${ids.length}) عنصر؟ سيختفي فوراً من أجهزة اللاعبين.`)
  ) {
    return;
  }

  beginBusy();
  try {
    const { data, error } = await client.rpc('admin_bulk_manage_library_items', {
      p_action: action,
      p_item_ids: ids,
      p_target_section_id: action === 'move_section' ? targetSectionId : null,
    });
    if (error) throw error;
    ids.forEach((id) => state.selectedIds.delete(id));
    showToast(`تم تنفيذ (${action}) على ${data?.affected_count ?? ids.length} عنصر بنجاح ✅`);
    broadcastWebControlPing('ALL');
    await Promise.all([loadLibraryBrowser(), state.onMutated?.(), refreshOverview(), refreshAudit()]);
  } catch (err) {
    showToast(`فشل تنفيذ الإجراء الجماعي: ${err?.message || err}`, true);
  } finally {
    endBusy();
  }
}

async function toggleBuiltinItem(sectionId, itemId, hide) {
  const client = getSupabase();
  if (!client || isBusy()) return;
  beginBusy();
  try {
    const { error } = await client.rpc('admin_toggle_hidden_builtin_library_item', {
      p_section_id: sectionId,
      p_item_id: itemId,
      p_hide: hide,
    });
    if (error) throw error;
    showToast(hide ? `تم إخفاء العنصر المدمج (${itemId}) ✅` : `تمت استعادة العنصر المدمج (${itemId}) ✅`);
    broadcastWebControlPing('ALL');
    await Promise.all([state.onMutated?.(), loadLibraryBrowser(), refreshOverview(), refreshAudit()]);
  } catch (err) {
    showToast(`فشل تحديث العنصر المدمج: ${err?.message || err}`, true);
  } finally {
    endBusy();
  }
}

export function mountLibraryBrowser(container, { onMutated, onEditItem } = {}) {
  if (state.mounted || !container) return;
  state.onMutated = onMutated || null;
  state.onEditItem = onEditItem || null;
  container.innerHTML = buildLibraryBrowserTemplate();
  state.mounted = true;

  const actionSel = document.getElementById('lb-bulk-action');
  actionSel.addEventListener('change', () => {
    document.getElementById('lb-target-sec-wrap')?.classList.toggle('hidden', actionSel.value !== 'move_section');
  });

  document.getElementById('btn-lb-search').addEventListener('click', () => loadLibraryBrowser({ resetPage: true }));
  document.getElementById('lb-filter-sec').addEventListener('change', () => loadLibraryBrowser({ resetPage: true }));
  document.getElementById('lb-filter-vis').addEventListener('change', () => loadLibraryBrowser({ resetPage: true }));
  document.getElementById('lb-filter-search').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      loadLibraryBrowser({ resetPage: true });
    }
  });

  document.getElementById('btn-lb-select-all').addEventListener('click', () => {
    state.items.forEach((it) => state.selectedIds.add(it.id));
    renderListAndFooter();
  });
  document.getElementById('btn-lb-clear-sel').addEventListener('click', () => {
    state.selectedIds.clear();
    renderListAndFooter();
  });
  document.getElementById('btn-lb-run-bulk').addEventListener('click', () => {
    const act = actionSel.value;
    const targetSec = document.getElementById('lb-bulk-target-sec')?.value || null;
    runBulkAction(act, Array.from(state.selectedIds), targetSec);
  });

  document.getElementById('btn-lb-prev').addEventListener('click', () => {
    if (state.page > 1) {
      state.page -= 1;
      loadLibraryBrowser();
    }
  });
  document.getElementById('btn-lb-next').addEventListener('click', () => {
    if (state.page < state.totalPages) {
      state.page += 1;
      loadLibraryBrowser();
    }
  });

  document.getElementById('lb-list').addEventListener('change', (e) => {
    const cb = e.target.closest('input[data-lb-select]');
    if (!cb) return;
    const id = cb.dataset.lbSelect;
    if (cb.checked) state.selectedIds.add(id);
    else state.selectedIds.delete(id);
    updateSelectedBadge();
  });

  document.getElementById('lb-list').addEventListener('click', (e) => {
    const editBtn = e.target.closest('button[data-lb-edit]');
    if (editBtn) {
      const item = state.items.find((i) => i.id === editBtn.dataset.lbEdit);
      if (item) state.onEditItem?.(item);
      return;
    }
    const togBtn = e.target.closest('button[data-lb-toggle]');
    if (togBtn) {
      toggleEntityVisibility('library_item', togBtn.dataset.lbToggle, togBtn.dataset.lbNext === 'true', async () => {
        await Promise.all([loadLibraryBrowser(), state.onMutated?.()]);
      });
      return;
    }
    const delBtn = e.target.closest('button[data-lb-delete]');
    if (delBtn) {
      runBulkAction('delete', [delBtn.dataset.lbDelete]);
    }
  });

  document.getElementById('lb-builtin-hide-form').addEventListener('submit', (e) => {
    e.preventDefault();
    const secId = document.getElementById('lb-builtin-sec').value;
    const itemId = document.getElementById('lb-builtin-id').value.trim();
    if (!secId || !itemId) return;
    document.getElementById('lb-builtin-id').value = '';
    toggleBuiltinItem(secId, itemId, true);
  });

  document.getElementById('lb-builtin-list').addEventListener('click', (e) => {
    const btn = e.target.closest('button[data-lb-restore-builtin]');
    if (!btn) return;
    toggleBuiltinItem(btn.dataset.lbRestoreSec, btn.dataset.lbRestoreBuiltin, false);
  });
}
