import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/match_service.dart';
import '../../services/interest_service.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() =>
      _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final TextEditingController _searchCtrl =
  TextEditingController();
  String _searchQuery = '';

  List<Map<String, dynamic>> _allMatches = [];
  bool _isLoading = true;
  bool _hasError = false;

  // Track sent interests locally
  final Set<String> _sentInterests = {};
  // Track loading per user
  final Set<String> _interestLoading = {};

  @override
  void initState() {
    super.initState();
    _loadMatches();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ✅ Load from API
  Future<void> _loadMatches() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    final result =
    await MatchService.getMatches(limit: 50);

    if (!mounted) return;

    if (result['success']) {
      setState(() {
        _allMatches = List<Map<String, dynamic>>.from(
            result['data']['profiles'] ?? []);
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  // ✅ Filter by city
  List<Map<String, dynamic>> get _filtered {
    if (_searchQuery.trim().isEmpty) return _allMatches;
    return _allMatches
        .where((m) => (m['city'] ?? '')
        .toString()
        .toLowerCase()
        .contains(_searchQuery.toLowerCase()))
        .toList();
  }

  // ✅ Send interest API
  Future<void> _sendInterest(
      Map<String, dynamic> match) async {
    final userId = match['user_id'] ?? '';
    if (userId.isEmpty) return;

    if (_sentInterests.contains(userId)) {
      showAppSnackBar(
        context,
        'Interest already sent to ${match['full_name']}',
        isError: true,
      );
      return;
    }

    setState(() => _interestLoading.add(userId));

    final result =
    await InterestService.sendInterest(userId);

    if (!mounted) return;
    setState(() => _interestLoading.remove(userId));

    if (result['success']) {
      setState(() => _sentInterests.add(userId));
      showAppSnackBar(
          context,
          'Interest sent to ${match['full_name']}!');
    } else {
      showAppSnackBar(
        context,
        result['message'] ?? 'Failed to send interest',
        isError: true,
      );
    }
  }

  Color _avatarColor(String name) {
    const colors = [
      Color(0xFF1B5E20), Color(0xFF2E7D32),
      Color(0xFF388E3C), Color(0xFF43A047),
      Color(0xFF1565C0), Color(0xFF6A1B9A),
      Color(0xFF4527A0), Color(0xFFAD1457),
    ];
    return colors[name.length % colors.length];
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'
          .toUpperCase();
    }
    return name.isNotEmpty
        ? name[0].toUpperCase()
        : '?';
  }

  @override
  Widget build(BuildContext context) {
    final matches = _filtered;

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        automaticallyImplyLeading: false,
        elevation: 0,
        title: const Text(
          'Matches',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.white,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded,
                color: AppColors.white, size: 22),
            onPressed: _loadMatches,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Search Bar ──
          Padding(
            padding: const EdgeInsets.fromLTRB(
                16, 12, 16, 8),
            child: SizedBox(
              height: 42,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) =>
                    setState(() => _searchQuery = v),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: AppColors.black,
                ),
                decoration: InputDecoration(
                  hintText: 'Search by city...',
                  hintStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppColors.grey400,
                  ),
                  prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      color: AppColors.grey500,
                      size: 18),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? GestureDetector(
                    onTap: () {
                      _searchCtrl.clear();
                      setState(
                              () => _searchQuery = '');
                    },
                    child: const Icon(
                        Icons.close_rounded,
                        color: AppColors.grey400,
                        size: 16),
                  )
                      : null,
                  contentPadding:
                  const EdgeInsets.symmetric(
                      vertical: 10, horizontal: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 2),
                  ),
                  filled: true,
                  fillColor: AppColors.white,
                ),
              ),
            ),
          ),

          // ── Results count ──
          if (_searchQuery.isNotEmpty && !_isLoading)
            Padding(
              padding: const EdgeInsets.only(
                  left: 16, right: 16, bottom: 4),
              child: Row(
                children: [
                  Text(
                    '${matches.length} result${matches.length != 1 ? 's' : ''} for "$_searchQuery"',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      color: AppColors.grey500,
                    ),
                  ),
                ],
              ),
            ),

          // ── Body ──
          Expanded(
            child: _isLoading
                ? const Center(
              child: CircularProgressIndicator(
                  color: AppColors.primary),
            )
                : _hasError
                ? Center(
              child: Column(
                mainAxisAlignment:
                MainAxisAlignment.center,
                children: [
                  const Icon(
                      Icons.wifi_off_rounded,
                      size: 44,
                      color: AppColors.grey300),
                  const SizedBox(height: 12),
                  const Text(
                    'Could not load matches',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: AppColors.grey500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _loadMatches,
                    child: const Text('Retry',
                        style: TextStyle(
                            color: AppColors
                                .primary)),
                  ),
                ],
              ),
            )
                : matches.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment:
                MainAxisAlignment.center,
                children: [
                  const Icon(
                      Icons
                          .search_off_rounded,
                      size: 48,
                      color:
                      AppColors.grey300),
                  const SizedBox(height: 12),
                  Text(
                    _searchQuery.isNotEmpty
                        ? 'No matches in "$_searchQuery"'
                        : 'No matches found',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color:
                      AppColors.grey500,
                    ),
                  ),
                ],
              ),
            )
                : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _loadMatches,
              child: ListView.builder(
                padding:
                const EdgeInsets.symmetric(
                    horizontal: 16),
                itemCount: matches.length,
                itemBuilder: (_, i) {
                  final m = matches[i];
                  final userId =
                      m['user_id'] ?? '';
                  final alreadySent =
                  _sentInterests
                      .contains(userId);
                  final isInterestLoading =
                  _interestLoading
                      .contains(userId);

                  return _MatchCard(
                    match: m,
                    alreadySent: alreadySent,
                    isInterestLoading:
                    isInterestLoading,
                    avatarColor:
                    _avatarColor(
                        m['full_name'] ??
                            ''),
                    initials: _initials(
                        m['full_name'] ?? ''),
                    onViewProfile: () =>
                        Navigator.of(context)
                            .pushNamed(
                          AppRoutes.userDetail,
                          arguments: m,
                        ),
                    onMessage: () =>
                        Navigator.of(context).pushNamed(
                          AppRoutes.chat,
                          arguments: {
                            'name': m['full_name'] ?? '',
                            'userId': userId,
                            'photoUrl': m['profile_photo'] ?? '',
                            'conversationId': '',
                            'lastSeen': '',
                            'userCode': m['user_code'] ?? '',
                          },
                        ),
                    onInterest: () =>
                        _sendInterest(m),
                    onShare: () {
                      Share.share(
                        'Check out ${m['full_name']} from ${m['city']} on Robina Matrimonial!\n'
                            '${m['match_score']}% Match',
                      );
                    },
                    onCancel: () {
                      setState(() {
                        _allMatches.removeWhere(
                                (x) => x['user_id'] == m['user_id']);
                      });
                      showAppSnackBar(
                          context, '${m['full_name']} removed');
                    },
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

// ── MATCH CARD ────────────────────────────────────────────────
class _MatchCard extends StatelessWidget {
  final Map<String, dynamic> match;
  final bool alreadySent;
  final bool isInterestLoading;
  final Color avatarColor;
  final String initials;
  final VoidCallback onViewProfile;
  final VoidCallback onMessage;
  final VoidCallback onInterest;
  final VoidCallback onCancel;
  final VoidCallback onShare;

  const _MatchCard({
    required this.match,
    required this.alreadySent,
    required this.isInterestLoading,
    required this.avatarColor,
    required this.initials,
    required this.onViewProfile,
    required this.onMessage,
    required this.onInterest,
    required this.onCancel,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final name = match['full_name'] ?? 'Unknown';
    final city = match['city'] ?? '';
    final age = match['age'];
    final education = match['education'] ?? '';
    final profession = match['profession'] ?? '';
    final score = match['match_score'] ?? 0;
    final photoUrl = match['profile_photo'];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withOpacity(0.07),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Photo / Avatar ──
          GestureDetector(
            onTap: onViewProfile,
            child: Stack(
              children: [
                Container(
                  height: 180,
                  width: double.infinity,
                  child: AppNetworkImage(
                    url: photoUrl,
                    width: double.infinity,
                    height: 180,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(14),
                      topRight: Radius.circular(14),
                    ),
                    errorWidget: Container(
                      height: 180, width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(14),
                          topRight: Radius.circular(14),
                        ),
                        color: avatarColor.withValues(alpha: 0.13),
                      ),
                      child: _avatarWidget(),
                    ),
                  ),
                ),
                // Match badge
                Positioned(
                  top: 10, left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius:
                      BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$score% Match',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
                // Share button
                Positioned(
                  top: 8, right: 8,
                  child: GestureDetector(
                    onTap: onShare,
                    child: Container(
                      width: 32, height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black
                            .withValues(alpha: 0.25),
                      ),
                      child: const Icon(
                          Icons.share_outlined,
                          color: AppColors.white,
                          size: 15),
                    ),
                  ),
                ),
                // City
                if (city.isNotEmpty)
                  Positioned(
                    bottom: 8, left: 10,
                    child: Row(
                      children: [
                        const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.white,
                            size: 12),
                        const SizedBox(width: 3),
                        Text(
                          city,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            color: AppColors.white,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(
                                  color: Colors.black54,
                                  blurRadius: 4)
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // ── Info + Buttons ──
          Padding(
            padding: const EdgeInsets.fromLTRB(
                12, 10, 12, 12),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                    if ((match['verification_status'] ?? 'none').toString().toLowerCase() == 'verified') ...[
                      const SizedBox(width: 4),
                      const BlueTick(size: 14),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (age != null) '$age yrs',
                    if (education.isNotEmpty) education,
                    if (profession.isNotEmpty) profession,
                  ].join(' · '),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: AppColors.grey600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    // Cancel
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: OutlinedButton(
                          onPressed: onCancel,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                                color: AppColors.grey300,
                                width: 1.5),
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                    7)),
                            padding: EdgeInsets.zero,
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.grey600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Interest
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: isInterestLoading
                            ? const Center(
                          child: SizedBox(
                            width: 18, height: 18,
                            child:
                            CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                            : OutlinedButton.icon(
                          onPressed: onInterest,
                          icon: Icon(
                            alreadySent
                                ? Icons
                                .favorite_rounded
                                : Icons
                                .favorite_border_rounded,
                            size: 12,
                            color: AppColors.primary,
                          ),
                          label: Text(
                            alreadySent
                                ? 'Sent'
                                : 'Interest',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight:
                              FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                          style:
                          OutlinedButton.styleFrom(
                            backgroundColor:
                            alreadySent
                                ? AppColors
                                .primaryLight
                                : AppColors.white,
                            side: const BorderSide(
                                color:
                                AppColors.primary,
                                width: 1.5),
                            shape:
                            RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius
                                    .circular(
                                    7)),
                            padding: const EdgeInsets
                                .symmetric(
                                horizontal: 4),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Message
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: ElevatedButton.icon(
                          onPressed: onMessage,
                          icon: const Icon(
                              Icons
                                  .chat_bubble_outline_rounded,
                              size: 12,
                              color: AppColors.white),
                          label: const Text(
                            'Message',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                            AppColors.primary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                    7)),
                            padding:
                            const EdgeInsets.symmetric(
                                horizontal: 4),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarWidget() {
    return Center(
      child: Container(
        width: 68, height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: avatarColor,
        ),
        child: Center(
          child: Text(
            initials,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}