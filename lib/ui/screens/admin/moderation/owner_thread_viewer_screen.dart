import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/services/admin_service.dart';
import '../widgets/admin_ui_kit.dart';

/// Owner-Only thread viewer screen for inspecting & moderating a single
/// 1-to-1 private conversation OR a single Guild chat (`app_admins.role = 'owner'`).
class OwnerThreadViewerScreen extends StatefulWidget {
  final String? conversationKey;
  final String? guildId;
  final String title;

  const OwnerThreadViewerScreen({
    super.key,
    this.conversationKey,
    this.guildId,
    required this.title,
  });

  bool get isPrivate => conversationKey != null && conversationKey!.isNotEmpty;

  @override
  State<OwnerThreadViewerScreen> createState() => _OwnerThreadViewerScreenState();
}

class _OwnerThreadViewerScreenState extends State<OwnerThreadViewerScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  Map<String, dynamic>? _header;
  List<Map<String, dynamic>> _messages = const [];
  List<Map<String, dynamic>> _reports = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final res = widget.isPrivate
          ? await AdminService().ownerInspectPrivateConversation(
              conversationKey: widget.conversationKey!,
              search: _searchCtrl.text.trim(),
            )
          : await AdminService().ownerInspectGuildChat(guildId: widget.guildId!);
      if (!mounted) return;
      if (res != null) {
        _header = (res['conversation'] ?? res['guild']) is Map
            ? Map<String, dynamic>.from(
                (res['conversation'] ?? res['guild']) as Map,
              )
            : null;
        final mRaw = res['messages'];
        _messages = mRaw is List
            ? mRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : const [];
        final rRaw = res['reports'];
        _reports = rRaw is List
            ? rRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : const [];
      }
    } catch (e) {
      if (mounted) showAdminFeedback(context, 'تعذر فتح المحادثة: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _moderatePrivate(
    String action, {
    String? messageId,
    String? targetUserId,
    String reason = 'إجراء رقابي من المالك',
  }) async {
    try {
      await AdminService().ownerModeratePrivateConversation(
        action: action,
        conversationKey: widget.conversationKey!,
        messageId: messageId,
        targetUserId: targetUserId,
        reason: reason,
      );
      if (!mounted) return;
      showAdminFeedback(context, 'تم تنفيذ الإجراء وتوثيقه في سجل التدقيق ✅');
      await _load();
    } catch (e) {
      if (mounted) showAdminFeedback(context, 'فشل الإجراء: $e', isError: true);
    }
  }

  Future<void> _moderateGuild(String action, {String? msgId, String? uid}) async {
    try {
      await AdminService().moderateDiwan(
        action: action,
        messageId: msgId,
        targetUserId: uid,
        reason: 'إجراء رقابي من المالك في ديوان الكتيبة',
      );
      if (!mounted) return;
      showAdminFeedback(context, 'تم تنفيذ الإجراء في ديوان الكتيبة ✅');
      await _load();
    } catch (e) {
      if (mounted) showAdminFeedback(context, 'فشل الإجراء: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final conv = _header;
    final isFrozen = conv?['is_frozen'] == true;

    return AdminScaffoldShell(
      title: widget.title,
      subtitle: '👑 فحص المالك الحصري • مُسجَّل تلقائياً بالتدقيق',
      isLoading: _loading,
      onRefresh: _load,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          if (widget.isPrivate && conv != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  backgroundColor: (isFrozen ? const Color(0xFF10B981) : Colors.redAccent)
                      .withValues(alpha: 0.18),
                  label: Text(
                    isFrozen ? '🔓 فك تجميد المحادثة' : '❄️ تجميد المحادثة',
                    style: const TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12),
                  ),
                  onPressed: () => _moderatePrivate(
                    isFrozen ? 'unfreeze_thread' : 'freeze_thread',
                  ),
                ),
                ActionChip(
                  backgroundColor: Colors.orangeAccent.withValues(alpha: 0.16),
                  label: Text(
                    '🚫 منع الخاص عن ${conv['user_a_name'] ?? ''}',
                    style: const TextStyle(fontFamily: 'Cairo', color: Colors.amberAccent, fontSize: 11.5),
                  ),
                  onPressed: () => _moderatePrivate(
                    'deny_user_private_chat',
                    targetUserId: conv['user_a_id']?.toString(),
                  ),
                ),
                ActionChip(
                  backgroundColor: Colors.orangeAccent.withValues(alpha: 0.16),
                  label: Text(
                    '🚫 منع الخاص عن ${conv['user_b_name'] ?? ''}',
                    style: const TextStyle(fontFamily: 'Cairo', color: Colors.amberAccent, fontSize: 11.5),
                  ),
                  onPressed: () => _moderatePrivate(
                    'deny_user_private_chat',
                    targetUserId: conv['user_b_id']?.toString(),
                  ),
                ),
                if (conv['has_active_reports'] == true)
                  ActionChip(
                    backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.2),
                    label: const Text(
                      '✅ إغلاق البلاغات',
                      style: TextStyle(fontFamily: 'Cairo', color: Colors.white, fontSize: 12),
                    ),
                    onPressed: () => _moderatePrivate('resolve_reports'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AdminTextField(
                    controller: _searchCtrl,
                    label: 'بحث بكلمة داخل الحوار...',
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _load,
                  icon: Icon(Icons.search_rounded, color: accent),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (_reports.isNotEmpty) ...[
            for (final r in _reports)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                ),
                child: Text(
                  '🚨 بلاغ (${r['status']}): ${r['reason']}',
                  style: const TextStyle(fontFamily: 'Cairo', color: Colors.amberAccent, fontSize: 12),
                ),
              ),
          ],
          if (_messages.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'لا توجد رسائل نشطة في هذه المحادثة.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Cairo', color: Colors.white70),
              ),
            )
          else
            for (final m in _messages)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: customTheme.surfaceCard.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: m['is_reported'] == true
                        ? Colors.redAccent.withValues(alpha: 0.7)
                        : Colors.white12,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.isPrivate
                                ? (m['sender_id'] == conv?['user_a_id']
                                    ? (conv?['user_a_name'] ?? 'طرف 1').toString()
                                    : (conv?['user_b_name'] ?? 'طرف 2').toString())
                                : '${m['display_name'] ?? 'فارس'} (${m['player_code'] ?? '—'})',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              color: accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        if (m['is_deleted_by_admin'] != true)
                          IconButton(
                            tooltip: 'حذف الرسالة',
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19),
                            onPressed: () {
                              if (widget.isPrivate) {
                                _moderatePrivate(
                                  'delete_message',
                                  messageId: m['id']?.toString(),
                                );
                              } else {
                                _moderateGuild(
                                  'delete_message',
                                  msgId: m['id']?.toString(),
                                );
                              }
                            },
                          ),
                      ],
                    ),
                    Text(
                      (m['content'] ?? '').toString(),
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
