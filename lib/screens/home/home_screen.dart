import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../utils/api_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/match_service.dart';
import '../../services/notification_service.dart';
import '../../services/api_client.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../matches/matches_screen.dart';
import '../inbox/inbox_screen.dart';
import '../filter/filter_screen.dart';
import '../profile/my_profile_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';


class CallState extends ChangeNotifier {
  bool _isInCall = false;
  String _calleeName = '';
  String _callType = 'audio';
  VoidCallback? _onEndCallback;

  bool get isInCall => _isInCall;
  String get calleeName => _calleeName;
  String get callType => _callType;

  void startCall(String name, String type, {VoidCallback? onEnd}) {
    _isInCall = true;
    _calleeName = name;
    _callType = type;
    _onEndCallback = onEnd;
    notifyListeners();
  }

  void endCall() {
    _onEndCallback?.call();
    _isInCall = false;
    _calleeName = '';
    _onEndCallback = null;
    notifyListeners();
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  int _unreadNotifs = 0;
  // FIX: separate counts — msgs + missed calls = inbox badge
  int _unreadMsgs = 0;
  int _missedCalls = 0;
  bool _inboxTabOpened = false; // track karo inbox tab khula ya nahi
  int get _inboxCount => _unreadMsgs + _missedCalls;

  @override
  void initState() {
    super.initState();
    _setupNotifications();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProfileProvider>().loadMyProfile();
      _loadDotCounts();
    });
  }

  Future<void> _setupNotifications() async {
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      String? token = await messaging.getToken();
      print("🔥 HOME TOKEN: $token");
    } catch (e) {
      print("Notification error: $e");
    }
  }

  Future<void> _loadDotCounts() async {
    // Notification unread count
    try {
      final notifResult = await NotificationService.getNotifications();
      if (notifResult['success'] && mounted) {
        final notifs = List.from(notifResult['data'] ?? []);
        setState(() => _unreadNotifs = notifs.where((n) => n['is_read'] == false).length);
      }
    } catch (_) {}

    // FIX: Unread messages — total count
    try {
      final convResult = await ApiClient.get(ApiConstants.conversations);
      if (mounted) {
        final convs = List.from(convResult.data ?? []);
        int total = 0;
        for (final c in convs) { total += (c['unread_count'] ?? 0) as int; }
        setState(() => _unreadMsgs = total);
      }
    } catch (_) {}

    // FIX: Missed calls — sirf tab load karo jab inbox tab nahi khula
    if (!_inboxTabOpened) {
      try {
        final callResult = await ApiClient.get('/calls/history');
        if (mounted && !_inboxTabOpened) {
          final calls = List.from(callResult.data ?? []);
          final missed = calls.where((c) =>
          c['status'] == 'missed' &&
              c['is_outgoing'] == false &&
              (c['is_seen'] == false || c['is_seen'] == null)).length;
          setState(() => _missedCalls = missed);
        }
      } catch (_) {}
    }
  }

  Future<bool> _onWillPop() async {
    if (_selectedIndex != 0) { setState(() => _selectedIndex = 0); return false; }
    return true;
  }

  void _onTabTap(int i) {
    setState(() {
      _selectedIndex = i;
      // FIX: Inbox tab open → clear counts permanently
      if (i == 2) {
        _unreadMsgs = 0;
        _missedCalls = 0;
        _inboxTabOpened = true; // ab dobara reload nahi hoga
      }
    });
    // Inbox tab pe reload mat karo — counts clear ho gaye
    if (i != 2) _loadDotCounts();
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = context.watch<ProfileProvider>();
    final photoUrl = profileProvider.myProfile?['profile_photo'];

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            _HomeTab(
              onGoToMatches: () => setState(() => _selectedIndex = 1),
              unreadNotifs: _unreadNotifs,
              profilePhotoUrl: photoUrl,
              onNotifRead: () => setState(() => _unreadNotifs = 0),
            ),
            const MatchesScreen(),
            const InboxScreen(),
            const FilterScreen(),
            const MyProfileScreen(),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            border: const Border(top: BorderSide(color: AppColors.grey200, width: 1)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, -2))],
          ),
          child: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onTabTap,
            selectedItemColor: AppColors.primary,
            unselectedItemColor: AppColors.grey400,
            type: BottomNavigationBarType.fixed,
            backgroundColor: AppColors.white,
            elevation: 0,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            iconSize: 26,
            selectedLabelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 11),
            items: [
              const BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home_rounded), label: 'Home'),
              const BottomNavigationBarItem(icon: Icon(Icons.favorite_border_rounded), activeIcon: Icon(Icons.favorite_rounded), label: 'Matches'),

              // FIX: Inbox badge with number
              BottomNavigationBarItem(
                  icon: Stack(clipBehavior: Clip.none, children: [
                    const Icon(Icons.chat_bubble_outline_rounded),
                    if (_inboxCount > 0) Positioned(right: -6, top: -4,
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                            child: Text(_inboxCount > 99 ? '99+' : '$_inboxCount',
                                style: const TextStyle(fontFamily: 'Inter', fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white),
                                textAlign: TextAlign.center))),
                  ]),
                  activeIcon: Stack(clipBehavior: Clip.none, children: [
                    const Icon(Icons.chat_bubble_rounded),
                    if (_inboxCount > 0) Positioned(right: -6, top: -4,
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                            child: Text(_inboxCount > 99 ? '99+' : '$_inboxCount',
                                style: const TextStyle(fontFamily: 'Inter', fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white),
                                textAlign: TextAlign.center))),
                  ]),
                  label: 'Inbox'),

              const BottomNavigationBarItem(icon: Icon(Icons.tune_outlined), activeIcon: Icon(Icons.tune_rounded), label: 'Filter'),

              BottomNavigationBarItem(
                  icon: _NavProfileIcon(photoUrl: photoUrl, isActive: false),
                  activeIcon: _NavProfileIcon(photoUrl: photoUrl, isActive: true),
                  label: 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavProfileIcon extends StatelessWidget {
  final String? photoUrl;
  final bool isActive;
  const _NavProfileIcon({this.photoUrl, required this.isActive});

  @override
  Widget build(BuildContext context) {
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return Container(
          width: 28, height: 28,
          decoration: BoxDecoration(shape: BoxShape.circle,
              border: Border.all(color: isActive ? AppColors.primary : AppColors.grey400, width: isActive ? 2 : 1.5)),
          child: ClipOval(child: Image.network(photoUrl!, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Icon(isActive ? Icons.person_rounded : Icons.person_outline_rounded,
                  size: 20, color: isActive ? AppColors.primary : AppColors.grey400))));
    }
    return Icon(isActive ? Icons.person_rounded : Icons.person_outline_rounded,
        size: 26, color: isActive ? AppColors.primary : AppColors.grey400);
  }
}

class ActiveCallBanner extends StatelessWidget {
  final String calleeName, callType;
  final VoidCallback onTap, onEnd;
  const ActiveCallBanner({super.key, required this.calleeName, required this.callType, required this.onTap, required this.onEnd});

  @override
  Widget build(BuildContext context) {
    return Material(color: Colors.transparent,
        child: GestureDetector(onTap: onTap,
            child: Container(width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: const Color(0xFF1B7A3E),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 2))]),
                child: Row(children: [
                  Container(width: 32, height: 32,
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), shape: BoxShape.circle),
                      child: Icon(callType == 'video' ? Icons.videocam_rounded : Icons.call_rounded, color: Colors.white, size: 16)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(calleeName, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white, decoration: TextDecoration.none)),
                    Text(callType == 'video' ? 'Video call in progress' : 'Audio call in progress',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: Colors.white.withOpacity(0.8), decoration: TextDecoration.none)),
                  ])),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                      child: const Text('Return', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white, decoration: TextDecoration.none))),
                  const SizedBox(width: 8),
                  GestureDetector(onTap: onEnd,
                      child: Container(width: 32, height: 32,
                          decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                          child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 15))),
                ]))));
  }
}

class _HomeTab extends StatefulWidget {
  final VoidCallback onGoToMatches;
  final int unreadNotifs;
  final String? profilePhotoUrl;
  final VoidCallback onNotifRead;

  const _HomeTab({required this.onGoToMatches, required this.unreadNotifs, required this.onNotifRead, this.profilePhotoUrl});

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  List<Map<String, dynamic>> _allMatches = [];
  bool _isLoading = true, _hasError = false;
  int _profileViews = 0, _matchesCount = 0, _interestsCount = 0;

  @override
  void initState() { super.initState(); _loadData(); }

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  Future<void> _loadData() async {
    setState(() { _isLoading = true; _hasError = false; });
    final result = await MatchService.getMatches(limit: 20);
    if (!mounted) return;
    if (result['success']) {
      final data = result['data'];
      setState(() { _allMatches = List<Map<String, dynamic>>.from(data['profiles'] ?? []); _matchesCount = data['total'] ?? 0; _isLoading = false; });
    } else {
      setState(() { _isLoading = false; _hasError = true; });
    }
    try {
      final viewsResult = await ApiClient.get(ApiConstants.profileViews);
      if (mounted && viewsResult.data != null) setState(() => _profileViews = viewsResult.data['stats']?['total'] ?? 0);
    } catch (_) {}
    try {
      final interestResult = await ApiClient.get(ApiConstants.receivedInterests);
      if (mounted && interestResult.data != null) setState(() => _interestsCount = List.from(interestResult.data ?? []).length);
    } catch (_) {}
  }

  List<Map<String, dynamic>> get _filtered {
    if (_searchQuery.trim().isEmpty) return _allMatches;
    return _allMatches.where((p) => (p['city'] ?? '').toString().toLowerCase().contains(_searchQuery.toLowerCase())).toList();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final firstName = auth.fullName?.split(' ').first ?? 'User';
    final matches = _filtered;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadData,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.primary,
            automaticallyImplyLeading: false,
            toolbarHeight: 60,
            flexibleSpace: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  GestureDetector(
                      onTap: () => Navigator.of(context).pushNamed(AppRoutes.myProfile),
                      child: Container(width: 40, height: 40,
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white30, width: 2)),
                          child: widget.profilePhotoUrl != null && widget.profilePhotoUrl!.isNotEmpty
                              ? ClipOval(child: Image.network(widget.profilePhotoUrl!, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: AppColors.white, size: 22)))
                              : const Icon(Icons.person_rounded, color: AppColors.white, size: 22))),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Assalamu Alaikum, $firstName',
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.white))),
                  // FIX: Notification bell with count number
                  GestureDetector(
                      onTap: () {
                        widget.onNotifRead();
                        Navigator.of(context).pushNamed(AppRoutes.notifications);
                      },
                      child: Stack(clipBehavior: Clip.none, children: [
                        const Icon(Icons.notifications_outlined, color: AppColors.white, size: 26),
                        if (widget.unreadNotifs > 0)
                          Positioned(right: -4, top: -4,
                              child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                  child: Text(widget.unreadNotifs > 99 ? '99+' : '${widget.unreadNotifs}',
                                      style: const TextStyle(fontFamily: 'Inter', fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white),
                                      textAlign: TextAlign.center))),
                      ])),
                ]),
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _AiMatchCard(),
                const SizedBox(height: 14),
                Row(children: [
                  _StatBox(label: 'Profile Views', count: _profileViews, onTap: () => Navigator.of(context).pushNamed(AppRoutes.profileViews)),
                  const SizedBox(width: 10),
                  _StatBox(label: 'Matches', count: _matchesCount, onTap: widget.onGoToMatches),
                  const SizedBox(width: 10),
                  _StatBox(label: 'Interests', count: _interestsCount, onTap: () => Navigator.of(context).pushNamed(AppRoutes.interestRequests)),
                ]),
                const SizedBox(height: 14),
                SizedBox(height: 42,
                    child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                        decoration: InputDecoration(
                            hintText: 'Search by city...',
                            hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
                            prefixIcon: const Icon(Icons.location_on_outlined, color: AppColors.grey500, size: 18),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? GestureDetector(onTap: () { _searchCtrl.clear(); setState(() => _searchQuery = ''); },
                                child: const Icon(Icons.close_rounded, color: AppColors.grey400, size: 16))
                                : null,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                            filled: true, fillColor: AppColors.white))),
                const SizedBox(height: 18),
                Row(children: [
                  Text(_searchQuery.isNotEmpty ? 'Results in "$_searchQuery"' : "Today's Matches",
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.black)),
                  const Spacer(),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                      child: Text('${matches.length}', style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.white))),
                ]),
                const SizedBox(height: 14),
              ]),
            ),
          ),

          if (_isLoading)
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: AppColors.primary))))
          else if (_hasError)
            SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
                child: Column(children: [
                  const Icon(Icons.wifi_off_rounded, size: 44, color: AppColors.grey300),
                  const SizedBox(height: 12),
                  const Text('Could not load matches', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500)),
                  const SizedBox(height: 12),
                  TextButton(onPressed: _loadData, child: const Text('Retry', style: TextStyle(color: AppColors.primary))),
                ])))
          else if (matches.isEmpty)
              SliverToBoxAdapter(child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(children: [
                    const Icon(Icons.location_off_outlined, size: 44, color: AppColors.grey300),
                    const SizedBox(height: 12),
                    Text(_searchQuery.isNotEmpty ? 'No profiles in "$_searchQuery"' : 'No matches found',
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500)),
                  ])))
            else
              SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList(delegate: SliverChildBuilderDelegate(
                          (context, i) {
                        final p = matches[i];
                        return _HomeProfileCard(
                          profile: p,
                          onMessage: () => Navigator.of(context).pushNamed(AppRoutes.chat, arguments: {'name': p['full_name'] ?? '', 'userId': p['user_id'] ?? ''}),
                          onViewProfile: () => Navigator.of(context).pushNamed(AppRoutes.userDetail, arguments: p),
                          onInterest: () => showAppSnackBar(context, 'Interest sent to ${p['full_name']}!'),
                        );
                      },
                      childCount: matches.length))),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _AiMatchCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))]),
        child: Row(children: [
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('AI Match Score', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.white)),
            SizedBox(height: 4),
            Text('Based on your preferences', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: Colors.white70)),
          ])),
          CircularPercentIndicator(radius: 34, lineWidth: 5, percent: 0.87,
              center: const Text('87%', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.white)),
              progressColor: AppColors.white, backgroundColor: Colors.white24, circularStrokeCap: CircularStrokeCap.round),
        ]));
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final int count;
  final VoidCallback onTap;
  const _StatBox({required this.label, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
        child: GestureDetector(onTap: onTap,
            child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                    color: AppColors.white, borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primaryMint),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)]),
                child: Column(children: [
                  Text('$count', style: const TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  const SizedBox(height: 2),
                  Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: AppColors.grey600), textAlign: TextAlign.center),
                ]))));
  }
}

class _HomeProfileCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  final VoidCallback onMessage, onViewProfile, onInterest;
  const _HomeProfileCard({required this.profile, required this.onMessage, required this.onViewProfile, required this.onInterest});

  Color _avatarColor() {
    final name = profile['full_name'] ?? '';
    const colors = [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF388E3C), Color(0xFF43A047), Color(0xFF1565C0), Color(0xFF6A1B9A), Color(0xFF4527A0), Color(0xFFAD1457)];
    return colors[name.length % colors.length];
  }

  String _initials() {
    final name = (profile['full_name'] ?? '').trim();
    final parts = name.split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  @override
  Widget build(BuildContext context) {
    final name = profile['full_name'] ?? 'Unknown';
    final city = profile['city'] ?? '';
    final age = profile['age'];
    final education = profile['education'] ?? '';
    final profession = profile['profession'] ?? '';
    final score = profile['match_score'] ?? 0;
    final photoUrl = profile['profile_photo'];

    return Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: AppColors.white,
            boxShadow: [BoxShadow(color: AppColors.black.withOpacity(0.07), blurRadius: 10, offset: const Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(onTap: onViewProfile,
              child: Stack(children: [
                Container(height: 190, width: double.infinity,
                    decoration: BoxDecoration(
                        borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
                        color: _avatarColor().withOpacity(0.13)),
                    child: photoUrl != null
                        ? ClipRRect(borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
                        child: Image.network(photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _avatarWidget()))
                        : _avatarWidget()),
                Positioned(top: 10, left: 10,
                    child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                        child: Text('$score% Match', style: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.white)))),
                if (city.isNotEmpty)
                  Positioned(bottom: 8, left: 10,
                      child: Row(children: [
                        const Icon(Icons.location_on_rounded, color: AppColors.white, size: 12),
                        const SizedBox(width: 3),
                        Text(city, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.white, fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.black54, blurRadius: 4)])),
                      ])),
              ])),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black)),
              const SizedBox(height: 2),
              Text([if (age != null) '$age yrs', if (education.isNotEmpty) education, if (profession.isNotEmpty) profession].join(' · '),
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey600), overflow: TextOverflow.ellipsis),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: SizedBox(height: 40,
                    child: OutlinedButton(onPressed: onViewProfile,
                        style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.primary, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: EdgeInsets.zero),
                        child: const Text('View Profile', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary))))),
                const SizedBox(width: 8),
                Expanded(child: SizedBox(height: 40,
                    child: ElevatedButton.icon(onPressed: onMessage,
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: AppColors.white),
                        label: const Text('Message', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.white)),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: const EdgeInsets.symmetric(horizontal: 8))))),
              ]),
            ]),
          ),
        ]));
  }

  Widget _avatarWidget() {
    return Center(child: Container(width: 68, height: 68,
        decoration: BoxDecoration(shape: BoxShape.circle, color: _avatarColor()),
        child: Center(child: Text(_initials(), style: const TextStyle(fontFamily: 'Inter', fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white)))));
  }
}