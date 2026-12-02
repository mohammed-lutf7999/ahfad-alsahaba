import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/services/admin_service.dart';
import '../widgets/admin_ui_kit.dart';
import 'owner_thread_viewer_screen.dart';

/// Owner-Only Audit Console tab listing Private Conversations (1-to-1) and
/// Guild/Tribe Chats (`app_admins.role = 'owner'` enforced both client & server).
class OwnerPrivateChatsTab extends StatefulWidget {
  final String? initialUserId;
  final String? initialUserName;

  const OwnerPrivateChatsTab({
    super.key,
    this.initialUserId,
    this.initialUserName,
  });

  @override
  State<OwnerPrivateChatsTab> createState() => _OwnerPrivateChatsTabState();
}

class _OwnerPrivateChatsTabState extends State<OwnerPrivateChatsTab> {
  final _queryCtrl = TextEditingController();
  String _scope = 'private'; // 'private' | 'guild'
  String _filter = 'all';
  String? _userIdFilter;
  String? _userNameFilter;
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _userIdFilter = widget.initialUserId;
    _userNameFilter = widget.initialUserName;
    _load();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final rows = _scope == 'private'
          ? await AdminService().ownerListPrivateConversations(
              query: _queryCtrl.text.trim(),
              filter: _filter,
              userId: _userIdFilter,
            )
          : await AdminService().ownerListGuildChats(
              query: _queryCtrl.text.trim(),
            );
      if (!mounted) return;
      setState(() => _rows = rows);
    } catch (e) {
      if (mounted) showAdminFeedback(context, 'تعذر تحميل الرقابة: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return RefreshIndicator(
      onRefresh: _load,
      color: accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text(
                    '💬 الخاص (1-to-1)',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12),
                  ),
                  selected: _scope == 'private',
                  onSelected: (_) {
                    setState(() => _scope = 'private');
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text(
                    '🛡️ ديوان الكتائب',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12),
                  ),
                  selected: _scope == 'guild',
                  onSelected: (_) {
                    setState(() => _scope = 'guild');
                    _load();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_userIdFilter != null && _scope == 'private')
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '🎯 محادثات اللاعب: ${_userNameFilter ?? _userIdFilter}',
                      style: const TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 16),
                    onPressed: () {
                      setState(() {
                        _userIdFilter = null;
                        _userNameFilter = null;
                      });
                      _load();
                    },
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                child: AdminTextField(
                  controller: _queryCtrl,
                  label: _scope == 'private'
                      ? 'ابحث بالاسم أو كود SAH-XXXX...'
                      : 'ابحث باسم الكتيبة...',
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _load,
                icon: Icon(Icons.search_rounded, color: accent),
              ),
            ],
          ),
          if (_scope == 'private') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final item in const [
                  ('all', 'الكل'),
                  ('reported', 'بلاغات ⚠️'),
                  ('frozen', 'مجمدة ❄️'),
                  ('flagged', 'فلتر 🛡️'),
                ])
                  ChoiceChip(
                    label: Text(item.$2, style: const TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                    selected: _filter == item.$1,
                    onSelected: (_) {
                      setState(() => _filter = item.$1);
                      _load();
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (_loading)
            Center(child: CircularProgressIndicator(color: accent))
          else if (_rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'لا توجد محادثات مطابقة للبحث.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Cairo', color: Colors.white70),
              ),
            )
          else
            for (final r in _rows)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: customTheme.surfaceCard.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: r['has_active_reports'] == true
                        ? Colors.redAccent.withValues(alpha: 0.65)
                        : Colors.white12,
                  ),
                ),
                child: ListTile(
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => _scope == 'private'
                            ? OwnerThreadViewerScreen(
                                conversationKey: r['conversation_key']?.toString(),
                                title:
                                    '💬 ${r['user_a_name'] ?? ''} ↔ ${r['user_b_name'] ?? ''}',
                              )
                            : OwnerThreadViewerScreen(
                                guildId: r['guild_id']?.toString(),
                                title: '🛡️ ${r['guild_name'] ?? ''}',
                              ),
                      ),
                    );
                    if (mounted) _load();
                  },
                  title: Text(
                    _scope == 'private'
                        ? '${r['user_a_name']} ↔ ${r['user_b_name']}'
                        : '🛡️ ${r['guild_name']}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  subtitle: Text(
                    (r['last_message_preview'] ?? '(لا توجد معاينة)').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white54,
                    size: 14,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
