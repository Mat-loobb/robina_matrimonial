import 'package:flutter/material.dart';
import 'package:robina_matrimonial/theme/app_theme.dart';
import 'package:robina_matrimonial/utils/app_constants.dart';
import 'package:robina_matrimonial/widgets/common_widgets.dart';
import 'package:robina_matrimonial/services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _notifs = [];
  bool _isLoading = true;
  bool _selectMode = false;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    final result = await NotificationService.getNotifications();
    if (!mounted) return;
    if (result['success']) {
      setState(() {
        _notifs = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markRead(String id) async {
    await NotificationService.markRead(id);
    setState(() {
      final idx = _notifs.indexWhere((n) => n['id'] == id);
      if (idx != -1) _notifs[idx]['is_read'] = true;
    });
  }

  Future<void> _markAllRead() async {
    await NotificationService.markAllRead();
    setState(() {
      for (var n in _notifs) {
        n['is_read'] = true;
      }
    });
    showAppSnackBar(context, 'All marked as read');
  }

  Future<void> _deleteSelected() async {
    for (final id in _selected) {
      await NotificationService.deleteNotification(id);
    }
    setState(() {
      _notifs.removeWhere((n) => _selected.contains(n['id']));
      _selected.clear();
      _selectMode = false;
    });
    showAppSnackBar(context, 'Notifications deleted');
  }

  Future<void> _clearAll() async {
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Clear All',
      message: 'Delete all notifications?',
      confirmText: 'Delete All',
      isDanger: true,
    );
    if (confirm == true) {
      await NotificationService.clearAll();
      setState(() {
        _notifs.clear();
        _selected.clear();
        _selectMode = false;
      });
    }
  }

  int get _unreadCount => _notifs.where((n) => n['is_read'] == false).length;

  IconData _typeIcon(String? type) {
    switch (type) {
      case 'profile_view': return Icons.visibility_outlined;
      case 'interest': return Icons.favorite_border_rounded;
      case 'interest_accepted': return Icons.check_circle_outline_rounded;
      case 'message': return Icons.chat_bubble_outline_rounded;
      default: return Icons.notifications_outlined;
    }
  }

  Color _typeColor(String? type) {
    switch (type) {
      case 'profile_view': return const Color(0xFF1565C0);
      case 'interest': return const Color(0xFFAD1457);
      case 'interest_accepted': return const Color(0xFF2E7D32);
      case 'message': return const Color(0xFF6A1B9A);
      default: return const Color(0xFFE65100);
    }
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null) return '';
    try {
      // ✅ Server UTC time hai — explicitly UTC parse karo phir local mein convert
      DateTime dt = DateTime.parse(timeStr);
      if (!timeStr.contains('Z') && !timeStr.contains('+')) {
        dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, dt.millisecond);
      }
      dt = dt.toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'just now';
      if (diff.inHours < 1) return '${diff.inMinutes}m ago';
      if (diff.inDays < 1) return '${diff.inHours}h ago';
      if (diff.inDays == 1) return 'Yesterday';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: _selectMode
            ? IconButton(
          icon: const Icon(Icons.close_rounded, color: AppColors.white, size: 22),
          onPressed: () => setState(() {
            _selectMode = false;
            _selected.clear();
          }),
        )
            : IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          _selectMode
              ? '${_selected.length} selected'
              : 'Notifications${_unreadCount > 0 ? ' ($_unreadCount)' : ''}',
          style: const TextStyle(
            fontFamily: 'Inter', fontSize: 17,
            fontWeight: FontWeight.w600, color: AppColors.white,
          ),
        ),
        centerTitle: true,
        actions: [
          if (_notifs.isNotEmpty && !_selectMode) ...[
            if (_unreadCount > 0)
              IconButton(
                icon: const Icon(Icons.done_all_rounded, color: AppColors.white, size: 22),
                tooltip: 'Mark all read',
                onPressed: _markAllRead,
              ),
            IconButton(
              icon: const Icon(Icons.checklist_rounded, color: AppColors.white, size: 22),
              onPressed: () => setState(() => _selectMode = true),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.white, size: 22),
              onPressed: _clearAll,
            ),
          ],
          if (_selectMode) ...[
            IconButton(
              icon: Icon(
                _selected.length == _notifs.length
                    ? Icons.deselect_rounded
                    : Icons.select_all_rounded,
                color: AppColors.white, size: 22,
              ),
              onPressed: () => setState(() {
                if (_selected.length == _notifs.length) {
                  _selected.clear();
                } else {
                  _selected.addAll(_notifs.map((n) => n['id'] as String));
                }
              }),
            ),
            IconButton(
              icon: const Icon(Icons.delete_rounded, color: AppColors.white, size: 22),
              onPressed: _selected.isEmpty ? null : _deleteSelected,
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _notifs.isEmpty
          ? const EmptyState(
        icon: Icons.notifications_off_outlined,
        title: 'No Notifications',
        subtitle: 'You have no notifications yet',
      )
          : RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadNotifications,
        child: ListView.builder(
          itemCount: _notifs.length,
          itemBuilder: (_, i) {
            final n = _notifs[i];
            final id = n['id'] as String? ?? '';
            final isRead = n['is_read'] == true;
            final isSelected = _selected.contains(id);
            final type = n['type'] as String?;
            final msg = n['message'] ?? n['body'] ?? '';
            final time = _formatTime(n['created_at']);
            final initial = (n['sender_name'] ?? msg).isNotEmpty
                ? (n['sender_name'] ?? msg)[0].toUpperCase()
                : '!';

            return Dismissible(
              key: ValueKey(id),
              direction: _selectMode
                  ? DismissDirection.none
                  : DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                color: AppColors.error,
                child: const Icon(Icons.delete_outline_rounded,
                    color: AppColors.white, size: 22),
              ),
              onDismissed: (_) async {
                await NotificationService.deleteNotification(id);
                setState(() => _notifs.removeAt(i));
              },
              child: GestureDetector(
                onTap: () {
                  if (_selectMode) {
                    setState(() {
                      if (isSelected) _selected.remove(id);
                      else _selected.add(id);
                    });
                  } else if (!isRead) {
                    _markRead(id);
                  }
                },
                onLongPress: () {
                  if (!_selectMode) {
                    setState(() {
                      _selectMode = true;
                      _selected.add(id);
                    });
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  color: isSelected
                      ? AppColors.primaryLight
                      : isRead ? AppColors.white : const Color(0xFFE8F5E9),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      if (_selectMode) ...[
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 22, height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? AppColors.primary : AppColors.white,
                            border: Border.all(
                              color: isSelected ? AppColors.primary : AppColors.grey300,
                              width: 1.5,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(Icons.check_rounded, size: 13, color: AppColors.white)
                              : null,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: _typeColor(type).withOpacity(0.15),
                            child: Text(initial,
                                style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _typeColor(type),
                                )),
                          ),
                          Positioned(
                            bottom: 0, right: 0,
                            child: Container(
                              width: 16, height: 16,
                              decoration: BoxDecoration(
                                color: _typeColor(type),
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.white, width: 1.5),
                              ),
                              child: Icon(_typeIcon(type), size: 8, color: AppColors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(msg,
                                style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 13,
                                  fontWeight: isRead ? FontWeight.w400 : FontWeight.w600,
                                  color: AppColors.black,
                                )),
                            const SizedBox(height: 3),
                            Text(time,
                                style: const TextStyle(
                                  fontFamily: 'Inter', fontSize: 11,
                                  color: AppColors.grey500,
                                )),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!isRead)
                        Container(
                          width: 8, height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}