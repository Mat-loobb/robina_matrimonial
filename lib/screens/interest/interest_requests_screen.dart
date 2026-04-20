import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/interest_service.dart';
import 'package:cached_network_image/cached_network_image.dart';

class InterestRequestsScreen extends StatefulWidget {
  const InterestRequestsScreen({super.key});

  @override
  State<InterestRequestsScreen> createState() =>
      _InterestRequestsScreenState();
}

class _InterestRequestsScreenState
    extends State<InterestRequestsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<Map<String, dynamic>> _received = [];
  List<Map<String, dynamic>> _sent = [];
  List<Map<String, dynamic>> _accepted = [];
  List<Map<String, dynamic>> _cancelled = [];

  bool _isLoading = true;
  bool _hasError = false;
  final Set<String> _respondingIds = {};

  @override
  void initState() {
    super.initState();
    _tabController =
        TabController(length: 4, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    final results = await Future.wait([
      InterestService.getReceived(),
      InterestService.getSent(),
      InterestService.getAccepted(),
      InterestService.getCancelled(),
    ]);

    if (!mounted) return;

    final allSuccess =
    results.every((r) => r['success'] == true);

    if (allSuccess) {
      setState(() {
        _received = List<Map<String, dynamic>>.from(
            results[0]['data'] ?? []);
        _sent = List<Map<String, dynamic>>.from(
            results[1]['data'] ?? []);
        _accepted = List<Map<String, dynamic>>.from(
            results[2]['data'] ?? []);
        _cancelled = List<Map<String, dynamic>>.from(
            results[3]['data'] ?? []);
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _respond(
      String interestId, String action) async {
    setState(() => _respondingIds.add(interestId));

    final result = await InterestService.respondInterest(
      interestId: interestId,
      action: action,
    );

    if (!mounted) return;
    setState(() => _respondingIds.remove(interestId));

    if (result['success']) {
      showAppSnackBar(
          context,
          action == 'accept'
              ? 'Interest accepted!'
              : 'Interest declined');
      _loadAll();
    } else {
      showAppSnackBar(
        context,
        result['message'] ?? 'Action failed',
        isError: true,
      );
    }
  }

  // ✅ Helper — sender ka userDetail args banao
  Map<String, dynamic> _senderArgs(
      Map<String, dynamic> r) {
    return {
      'user_id': r['sender_id'] ??
          r['sender_user_id'] ??
          r['user_id'] ?? '',
      'full_name': r['sender_name'] ??
          r['sender_full_name'] ??
          r['full_name'] ?? 'User',
      'city': r['sender_city'] ?? r['city'] ?? '',
      'age': r['sender_age'] ?? r['age'] ?? 0,
      'match_score': 0,
      'profile_photo': r['sender_photo'] ??
          r['sender_profile_photo'] ??
          r['profile_photo'],
    };
  }

  // ✅ Helper — receiver ka userDetail args banao
  Map<String, dynamic> _receiverArgs(
      Map<String, dynamic> r) {
    return {
      'user_id': r['receiver_id'] ??
          r['receiver_user_id'] ??
          r['user_id'] ?? '',
      'full_name': r['receiver_name'] ??
          r['receiver_full_name'] ??
          r['full_name'] ?? 'User',
      'city': r['receiver_city'] ?? r['city'] ?? '',
      'age': r['receiver_age'] ?? r['age'] ?? 0,
      'match_score': 0,
      'profile_photo': r['receiver_photo'] ??
          r['receiver_profile_photo'] ??
          r['profile_photo'],
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Interest Requests',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.white,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded,
                color: AppColors.white, size: 22),
            onPressed: _loadAll,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.white,
          indicatorWeight: 2.5,
          labelColor: AppColors.white,
          unselectedLabelColor: Colors.white60,
          isScrollable: false,
          labelPadding: EdgeInsets.zero,
          padding: EdgeInsets.zero,
          labelStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
          ),
          tabs: [
            Tab(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: 4),
                    child: Text('Received'),
                  ),
                  if (_received.isNotEmpty)
                    Positioned(
                      right: -2, top: -6,
                      child: Container(
                        width: 14, height: 14,
                        decoration: BoxDecoration(
                          color: Colors.white30,
                          borderRadius:
                          BorderRadius.circular(7),
                        ),
                        child: Center(
                          child: Text(
                            '${_received.length}',
                            style: const TextStyle(
                              fontSize: 8,
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Tab(text: 'Sent'),
            const Tab(text: 'Accepted'),
            const Tab(text: 'Cancelled'),
          ],
        ),
      ),
      body: _isLoading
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
            const Icon(Icons.wifi_off_rounded,
                size: 44,
                color: AppColors.grey300),
            const SizedBox(height: 12),
            const Text(
              'Could not load interests',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppColors.grey500,
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _loadAll,
              child: const Text('Retry',
                  style: TextStyle(
                      color:
                      AppColors.primary)),
            ),
          ],
        ),
      )
          : TabBarView(
        controller: _tabController,
        children: [
          _buildReceived(),
          _buildSent(),
          _buildAccepted(),
          _buildCancelled(),
        ],
      ),
    );
  }

  // ── RECEIVED ──────────────────────────────────────
  Widget _buildReceived() {
    if (_received.isEmpty) {
      return const EmptyState(
        icon: Icons.favorite_border_rounded,
        title: 'No Received Requests',
        subtitle: 'No one has sent you an interest yet',
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _received.length,
        itemBuilder: (_, i) {
          final r = _received[i];
          final interestId = r['id'] ?? '';
          final isResponding =
          _respondingIds.contains(interestId);

          return _RequestCard(
            request: r,
            // ✅ Sender ka profile open karo
            onTap: () =>
                Navigator.of(context).pushNamed(
                  AppRoutes.userDetail,
                  arguments: _senderArgs(r),
                ),
            actions: isResponding
                ? const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                    vertical: 8),
                child: CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 2),
              ),
            )
                : Row(
              children: [
                Expanded(
                  child: _CardButton(
                    text: 'Decline',
                    outlined: true,
                    onPressed: () => _respond(
                        interestId, 'decline'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CardButton(
                    text: 'Accept',
                    onPressed: () => _respond(
                        interestId, 'accept'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── SENT ──────────────────────────────────────────
  Widget _buildSent() {
    if (_sent.isEmpty) {
      return const EmptyState(
        icon: Icons.send_outlined,
        title: 'No Sent Requests',
        subtitle: 'You have not sent any interests yet',
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _sent.length,
        itemBuilder: (_, i) {
          final r = _sent[i];
          // ✅ Sent mein receiver ka profile
          final args = _receiverArgs(r);

          return _RequestCard(
            request: r,
            showStatus: true,
            onTap: () =>
                Navigator.of(context).pushNamed(
                  AppRoutes.userDetail,
                  arguments: args,
                ),
            actions: _CardButton(
              text: 'View Profile',
              onPressed: () =>
                  Navigator.of(context).pushNamed(
                    AppRoutes.userDetail,
                    arguments: args,
                  ),
            ),
          );
        },
      ),
    );
  }

  // ── ACCEPTED ──────────────────────────────────────
  Widget _buildAccepted() {
    if (_accepted.isEmpty) {
      return const EmptyState(
        icon: Icons.check_circle_outline_rounded,
        title: 'No Accepted Requests',
        subtitle: 'No accepted interests yet',
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _accepted.length,
        itemBuilder: (_, i) {
          final r = _accepted[i];
          // ✅ Accepted mein sender ka profile
          final args = _senderArgs(r);
          final senderId =
              r['sender_id'] ?? r['user_id'] ?? '';
          final senderName =
              r['sender_name'] ?? r['full_name'] ?? '';

          return _RequestCard(
            request: r,
            onTap: () =>
                Navigator.of(context).pushNamed(
                  AppRoutes.userDetail,
                  arguments: args,
                ),
            actions: Row(
              children: [
                Expanded(
                  child: _CardButton(
                    text: 'View Profile',
                    onPressed: () =>
                        Navigator.of(context).pushNamed(
                          AppRoutes.userDetail,
                          arguments: args,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _CardButton(
                    text: 'Message',
                    outlined: true,
                    icon: Icons.chat_bubble_outline_rounded,
                    onPressed: () =>
                        Navigator.of(context).pushNamed(
                          AppRoutes.chat,
                          arguments: {
                            'name': senderName,
                            'userId': senderId,
                            'photoUrl': r['sender_photo'] ?? r['sender_profile_photo'] ?? '',
                            'conversationId': '',
                            'lastSeen': '',
                            'userCode': '',
                          },
                        ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── CANCELLED ─────────────────────────────────────
  Widget _buildCancelled() {
    if (_cancelled.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72, height: 72,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.grey100,
              ),
              child: const Icon(Icons.block_rounded,
                  size: 36, color: AppColors.grey400),
            ),
            const SizedBox(height: 14),
            const Text(
              'No Cancelled Requests',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "You haven't cancelled any requests",
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppColors.grey500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _cancelled.length,
        itemBuilder: (_, i) {
          final r = _cancelled[i];
          // ✅ Cancelled mein receiver ka profile
          final args = _receiverArgs(r);

          return _RequestCard(
            request: r,
            showStatus: true,
            onTap: () =>
                Navigator.of(context).pushNamed(
                  AppRoutes.userDetail,
                  arguments: args,
                ),
            actions: _CardButton(
              text: 'View Profile',
              outlined: true,
              onPressed: () =>
                  Navigator.of(context).pushNamed(
                    AppRoutes.userDetail,
                    arguments: args,
                  ),
            ),
          );
        },
      ),
    );
  }
}

// ── REQUEST CARD ──────────────────────────────────────────────
class _RequestCard extends StatelessWidget {
  final Map<String, dynamic> request;
  final Widget actions;
  final bool showStatus;
  final VoidCallback onTap;

  const _RequestCard({
    required this.request,
    required this.actions,
    required this.onTap,
    this.showStatus = false,
  });

  Color get _statusColor {
    final status = (request['status'] ?? '')
        .toString()
        .toLowerCase();
    switch (status) {
      case 'accepted':
        return AppColors.success;
      case 'declined':
      case 'cancelled':
        return AppColors.error;
      default:
        return AppColors.warning;
    }
  }

  String get _displayName =>
      request['sender_name'] ??
          request['sender_full_name'] ??
          request['full_name'] ??
          'Unknown';

  String get _displayCity =>
      request['sender_city'] ??
          request['city'] ??
          '';

  int? get _displayAge =>
      request['sender_age'] ?? request['age'];

  String get _displayPhoto =>
      request['sender_photo'] ??
          request['sender_profile_photo'] ??
          request['profile_photo'] ??
          '';

  @override
  Widget build(BuildContext context) {
    final status = request['status'] ?? '';
    final age = _displayAge;
    final city = _displayCity;
    final photoUrl = _displayPhoto;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey200),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: onTap,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.primaryLight,
                  backgroundImage: photoUrl.isNotEmpty
                      ? CachedNetworkImageProvider(photoUrl)
                      : null,
                  child: photoUrl.isEmpty
                      ? Text(
                    _displayName.isNotEmpty
                        ? _displayName[0]
                        .toUpperCase()
                        : '?',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _displayName,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                          if ((request['sender_verification_status'] ?? 'none').toString().toLowerCase() == 'verified') ...[
                            const SizedBox(width: 4),
                            const BlueTick(size: 14),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (city.isNotEmpty) city,
                          if (age != null) '$age yrs',
                        ].join(' · '),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: AppColors.grey500,
                        ),
                      ),
                      if (showStatus &&
                          status.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding:
                          const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2),
                          decoration: BoxDecoration(
                            color: _statusColor
                                .withValues(alpha: 0.1),
                            borderRadius:
                            BorderRadius.circular(6),
                          ),
                          child: Text(
                            status[0].toUpperCase() +
                                status.substring(1),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _statusColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.grey400, size: 18),
              ],
            ),
          ),
          const SizedBox(height: 10),
          actions,
        ],
      ),
    );
  }
}

// ── CARD BUTTON ───────────────────────────────────────────────
class _CardButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final bool outlined;
  final IconData? icon;

  const _CardButton({
    required this.text,
    required this.onPressed,
    this.outlined = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final style = outlined
        ? OutlinedButton.styleFrom(
      side: const BorderSide(
          color: AppColors.primary, width: 1.5),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8)),
      padding:
      const EdgeInsets.symmetric(vertical: 10),
      minimumSize:
      const Size(double.infinity, 38),
    )
        : ElevatedButton.styleFrom(
      backgroundColor: AppColors.primary,
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8)),
      padding:
      const EdgeInsets.symmetric(vertical: 10),
      minimumSize:
      const Size(double.infinity, 38),
    );

    final textWidget = Text(
      text,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color:
        outlined ? AppColors.primary : AppColors.white,
      ),
    );

    if (outlined) {
      return icon != null
          ? OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon,
            size: 13, color: AppColors.primary),
        label: textWidget,
        style: style,
      )
          : OutlinedButton(
        onPressed: onPressed,
        style: style,
        child: textWidget,
      );
    }

    return icon != null
        ? ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon,
          size: 13, color: AppColors.white),
      label: textWidget,
      style: style,
    )
        : ElevatedButton(
      onPressed: onPressed,
      style: style,
      child: textWidget,
    );
  }
}