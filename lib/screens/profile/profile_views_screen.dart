import 'package:flutter/material.dart';
import 'package:robina_matrimonial/theme/app_theme.dart';
import 'package:robina_matrimonial/utils/app_constants.dart';
import 'package:robina_matrimonial/widgets/common_widgets.dart';
import 'package:robina_matrimonial/services/api_client.dart';
import 'package:robina_matrimonial/utils/api_constants.dart';

class ProfileViewsScreen extends StatefulWidget {
  const ProfileViewsScreen({super.key});

  @override
  State<ProfileViewsScreen> createState() =>
      _ProfileViewsScreenState();
}

class _ProfileViewsScreenState extends State<ProfileViewsScreen> {
  String _activeStat = 'total';
  List<Map<String, dynamic>> _viewers = [];
  bool _isLoading = true;
  int _totalViews = 0;
  int _todayViews = 0;
  int _weekViews = 0;
  final Set<String> _sentInterests = {};

  @override
  void initState() {
    super.initState();
    _loadViews();
  }

  Future<void> _loadViews() async {
    setState(() => _isLoading = true);
    try {
      final result = await ApiClient.get(ApiConstants.profileViews);
      if (mounted && result.data != null) {
        final stats = result.data['stats'] ?? {};
        final viewers = List<Map<String, dynamic>>.from(result.data['viewers'] ?? []);
        setState(() {
          _viewers = viewers;
          _totalViews = stats['total'] ?? 0;
          _todayViews = stats['today'] ?? 0;
          _weekViews = stats['this_week'] ?? 0;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null) return '';
    try {
      final dt = DateTime.parse(timeStr).toLocal();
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
      appBar: const CustomAppBar(title: 'Profile Views'),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
        children: [
          // ── Stats ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                _ViewStat(
                  label: 'Total Views',
                  count: '$_totalViews',
                  isActive: _activeStat == 'total',
                  onTap: () => setState(() => _activeStat = 'total'),
                ),
                const SizedBox(width: 10),
                _ViewStat(
                  label: "Today's Views",
                  count: '$_todayViews',
                  isActive: _activeStat == 'today',
                  onTap: () => setState(() => _activeStat = 'today'),
                ),
                const SizedBox(width: 10),
                _ViewStat(
                  label: 'This Week',
                  count: '$_weekViews',
                  isActive: _activeStat == 'week',
                  onTap: () => setState(() => _activeStat = 'week'),
                ),
              ],
            ),
          ),

          // ── Viewers List ──
          Expanded(
            child: _viewers.isEmpty
                ? const EmptyState(
              icon: Icons.visibility_off_outlined,
              title: 'No Profile Views',
              subtitle: 'No one has viewed your profile yet',
            )
                : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _loadViews,
              child: ListView.builder(
                itemCount: _viewers.length,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemBuilder: (_, i) {
                  final v = _viewers[i];
                  final userId = v['user_id'] ?? '';
                  final name = v['full_name'] ?? 'User';
                  final city = v['city'] ?? '';
                  final photoUrl = v['profile_photo'];
                  final time = _formatTime(v['viewed_at']);
                  final alreadySent = _sentInterests.contains(userId);
                  final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.grey200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primaryLight,
                            backgroundImage: photoUrl != null
                                ? NetworkImage(photoUrl)
                                : null,
                            child: photoUrl == null
                                ? Text(initial, style: const TextStyle(
                              fontFamily: 'Inter', fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ))
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(name, style: const TextStyle(
                                        fontFamily: 'Inter', fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.black,
                                      )),
                                    ),
                                    if ((v['verification_status'] ?? 'none').toString().toLowerCase() == 'verified') ...[
                                      const SizedBox(width: 4),
                                      const BlueTick(size: 13),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (city.isNotEmpty) city,
                                    if (time.isNotEmpty) time,
                                  ].join(' · '),
                                  style: const TextStyle(
                                    fontFamily: 'Inter', fontSize: 11,
                                    color: AppColors.grey500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              SizedBox(
                                height: 30, width: 100,
                                child: ElevatedButton(
                                  onPressed: () => Navigator.of(context).pushNamed(
                                    AppRoutes.userDetail,
                                    arguments: {
                                      'user_id': userId,
                                      'full_name': name,
                                      'city': city,
                                      'age': v['age'] ?? 0,
                                      'match_score': 0,
                                    },
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    elevation: 0,
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(7)),
                                  ),
                                  child: const Text('View Profile', style: TextStyle(
                                    fontFamily: 'Inter', fontSize: 11,
                                    fontWeight: FontWeight.w600, color: AppColors.white,
                                  )),
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 30, width: 100,
                                child: OutlinedButton(
                                  onPressed: () {
                                    if (alreadySent) {
                                      showAppSnackBar(context, 'Interest already sent', isError: true);
                                    } else {
                                      setState(() => _sentInterests.add(userId));
                                      showAppSnackBar(context, 'Interest sent to $name!');
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: alreadySent
                                        ? AppColors.primaryLight
                                        : AppColors.white,
                                    side: const BorderSide(
                                        color: AppColors.primary, width: 1.5),
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(7)),
                                  ),
                                  child: Text(
                                    alreadySent ? 'Sent ✓' : 'Send Interest',
                                    style: const TextStyle(
                                      fontFamily: 'Inter', fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── VIEW STAT ─────────────────────────────────────────────────
class _ViewStat extends StatelessWidget {
  final String label, count;
  final bool isActive;
  final VoidCallback onTap;

  const _ViewStat({
    required this.label,
    required this.count,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isActive ? AppColors.primaryLight : AppColors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? AppColors.primary : AppColors.grey200,
              width: isActive ? 1.5 : 1,
            ),
            boxShadow: isActive
                ? [BoxShadow(color: AppColors.primary.withOpacity(0.1), blurRadius: 6)]
                : [],
          ),
          child: Column(
            children: [
              Text(count, style: TextStyle(
                fontFamily: 'Inter', fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isActive ? AppColors.primary : AppColors.grey600,
              )),
              const SizedBox(height: 3),
              Text(label, style: TextStyle(
                fontFamily: 'Inter', fontSize: 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive ? AppColors.primary : AppColors.grey500,
              ), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}