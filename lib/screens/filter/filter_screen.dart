import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../utils/api_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/api_client.dart';

class FilterScreen extends StatefulWidget {
  const FilterScreen({super.key});

  @override
  State<FilterScreen> createState() =>
      _FilterScreenState();
}

class _FilterScreenState extends State<FilterScreen> {
  int _ageMin = 18, _ageMax = 35;
  int _heightMin = 150, _heightMax = 200;
  String _city = '';
  String _caste = '';
  String _education = '';
  String _maritalStatus = '';

  List<Map<String, dynamic>> _results = [];
  bool _loading = false;

  final List<String> _chips = [
    'All', 'Age', 'City', 'Caste',
    'Education', 'Marital', 'Height',
  ];
  String _activeChip = 'All';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final response = await ApiClient.get(
          ApiConstants.matches,
          params: {'limit': 50});
      if (mounted) {
        setState(() {
          _results = List<Map<String, dynamic>>.from(
              response.data['profiles'] ?? []);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _applyFilters() async {
    setState(() => _loading = true);
    try {
      final params = <String, dynamic>{'limit': 50};
      if (_ageMin != 18 || _ageMax != 35) {
        params['age_min'] = _ageMin;
        params['age_max'] = _ageMax;
      }
      if (_heightMin != 150 || _heightMax != 200) {
        params['height_min'] = _heightMin;
        params['height_max'] = _heightMax;
      }
      if (_city.isNotEmpty && _city != 'Any City')
        params['city'] = _city;
      if (_caste.isNotEmpty && _caste != 'Any Caste')
        params['caste'] = _caste;
      if (_education.isNotEmpty &&
          _education != 'Any Education')
        params['education'] = _education;
      if (_maritalStatus.isNotEmpty &&
          _maritalStatus != 'Any Status')
        params['marital_status'] = _maritalStatus;

      final response = await ApiClient.get(
          ApiConstants.matches, params: params);
      if (mounted) {
        setState(() {
          _results = List<Map<String, dynamic>>.from(
              response.data['profiles'] ?? []);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
        showAppSnackBar(context, 'Filter failed',
            isError: true);
      }
    }
  }

  void _resetAll() {
    setState(() {
      _ageMin = 18; _ageMax = 35;
      _heightMin = 150; _heightMax = 200;
      _city = ''; _caste = '';
      _education = ''; _maritalStatus = '';
      _activeChip = 'All';
    });
    _loadAll();
  }

  bool get _anyFilterActive =>
      _ageMin != 18 || _ageMax != 35 ||
          _heightMin != 150 || _heightMax != 200 ||
          (_city.isNotEmpty && _city != 'Any City') ||
          (_caste.isNotEmpty && _caste != 'Any Caste') ||
          (_education.isNotEmpty &&
              _education != 'Any Education') ||
          (_maritalStatus.isNotEmpty &&
              _maritalStatus != 'Any Status');

  String _chipLabel(String chip) {
    switch (chip) {
      case 'Age':
        return (_ageMin != 18 || _ageMax != 35)
            ? '$_ageMin-$_ageMax yrs'
            : 'Age';
      case 'City':
        return (_city.isNotEmpty && _city != 'Any City')
            ? _city
            : 'City';
      case 'Caste':
        return (_caste.isNotEmpty &&
            _caste != 'Any Caste')
            ? _caste
            : 'Caste';
      case 'Education':
        return (_education.isNotEmpty &&
            _education != 'Any Education')
            ? _education
            : 'Education';
      case 'Marital':
        return (_maritalStatus.isNotEmpty &&
            _maritalStatus != 'Any Status')
            ? _maritalStatus
            : 'Marital';
      case 'Height':
        return (_heightMin != 150 || _heightMax != 200)
            ? '$_heightMin-${_heightMax}cm'
            : 'Height';
      default:
        return chip;
    }
  }

  bool _isChipActive(String chip) {
    if (chip == 'All') return _activeChip == 'All';
    switch (chip) {
      case 'Age':
        return _ageMin != 18 || _ageMax != 35;
      case 'City':
        return _city.isNotEmpty && _city != 'Any City';
      case 'Caste':
        return _caste.isNotEmpty &&
            _caste != 'Any Caste';
      case 'Education':
        return _education.isNotEmpty &&
            _education != 'Any Education';
      case 'Marital':
        return _maritalStatus.isNotEmpty &&
            _maritalStatus != 'Any Status';
      case 'Height':
        return _heightMin != 150 || _heightMax != 200;
      default:
        return false;
    }
  }

  void _onChipTap(String chip) {
    if (chip == 'All') {
      setState(() => _activeChip = 'All');
      _resetAll();
      return;
    }
    setState(() => _activeChip = chip);
    _showFilterSheet(chip);
  }

  void _showFilterSheet(String chip) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(24)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.only(
              bottom:
              MediaQuery.of(ctx).viewInsets.bottom),
          child: Padding(
            padding:
            const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40, height: 4,
                    margin:
                    const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                        color: AppColors.grey300,
                        borderRadius:
                        BorderRadius.circular(2)),
                  ),
                ),

                // Title + Clear
                Row(
                  children: [
                    Text(
                      chip == 'Marital'
                          ? 'Marital Status'
                          : chip == 'Age'
                          ? 'Age Range'
                          : chip == 'Height'
                          ? 'Height Range'
                          : chip,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    const Spacer(),
                    if (_isChipActive(chip))
                      GestureDetector(
                        onTap: () {
                          setSheet(() {
                            switch (chip) {
                              case 'Age':
                                _ageMin = 18;
                                _ageMax = 35;
                                break;
                              case 'City':
                                _city = '';
                                break;
                              case 'Caste':
                                _caste = '';
                                break;
                              case 'Education':
                                _education = '';
                                break;
                              case 'Marital':
                                _maritalStatus = '';
                                break;
                              case 'Height':
                                _heightMin = 150;
                                _heightMax = 200;
                                break;
                            }
                          });
                          setState(() {});
                        },
                        child: Container(
                          padding:
                          const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.error
                                .withOpacity(0.1),
                            borderRadius:
                            BorderRadius.circular(8),
                          ),
                          child: const Text('Clear',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                color: AppColors.error,
                                fontWeight:
                                FontWeight.w600,
                              )),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),

                // ── Age ──
                if (chip == 'Age') ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            const Text('Min Age',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: AppColors.grey600,
                                )),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<int>(
                              value: _ageMin,
                              decoration: _dec(),
                              style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  color: AppColors.black),
                              items: List.generate(
                                  63, (i) => i + 18)
                                  .map((a) =>
                                  DropdownMenuItem(
                                      value: a,
                                      child:
                                      Text('$a')))
                                  .toList(),
                              onChanged: (v) => setSheet(
                                      () => _ageMin = v!),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 12),
                        child: Text('to',
                            style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                color:
                                AppColors.grey500)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            const Text('Max Age',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: AppColors.grey600,
                                )),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<int>(
                              value: _ageMax,
                              decoration: _dec(),
                              style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  color: AppColors.black),
                              items: List.generate(
                                  63, (i) => i + 18)
                                  .map((a) =>
                                  DropdownMenuItem(
                                      value: a,
                                      child:
                                      Text('$a')))
                                  .toList(),
                              onChanged: (v) => setSheet(
                                      () => _ageMax = v!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],

                // ── Height ──
                if (chip == 'Height') ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            const Text('Min (cm)',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: AppColors.grey600,
                                )),
                            const SizedBox(height: 6),
                            TextFormField(
                              initialValue: '$_heightMin',
                              keyboardType:
                              TextInputType.number,
                              style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  color: AppColors.black),
                              onChanged: (v) =>
                                  setSheet(() =>
                                  _heightMin =
                                      int.tryParse(
                                          v) ??
                                          150),
                              decoration: _dec(),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 12),
                        child: Text('to',
                            style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                color:
                                AppColors.grey500)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            const Text('Max (cm)',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: AppColors.grey600,
                                )),
                            const SizedBox(height: 6),
                            TextFormField(
                              initialValue: '$_heightMax',
                              keyboardType:
                              TextInputType.number,
                              style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  color: AppColors.black),
                              onChanged: (v) =>
                                  setSheet(() =>
                                  _heightMax =
                                      int.tryParse(
                                          v) ??
                                          200),
                              decoration: _dec(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],

                // ── City ──
                if (chip == 'City')
                  _ListPicker(
                    options: [
                      'Any City',
                      ...AppConstants.pakistaniCities
                    ],
                    selected: _city,
                    onSelect: (v) =>
                        setSheet(() => _city = v),
                  ),

                // ── Caste ──
                if (chip == 'Caste')
                  _ListPicker(
                    options: [
                      'Any Caste',
                      ...AppConstants.muslimCastes
                    ],
                    selected: _caste,
                    onSelect: (v) =>
                        setSheet(() => _caste = v),
                  ),

                // ── Education ──
                if (chip == 'Education')
                  _ListPicker(
                    options: [
                      'Any Education',
                      ...AppConstants.educationLevels
                    ],
                    selected: _education,
                    onSelect: (v) =>
                        setSheet(() => _education = v),
                  ),

                // ── Marital ──
                if (chip == 'Marital')
                  _ListPicker(
                    options: [
                      'Any Status',
                      ...AppConstants.maritalStatuses
                    ],
                    selected: _maritalStatus,
                    onSelect: (v) => setSheet(
                            () => _maritalStatus = v),
                  ),

                const SizedBox(height: 20),

                // Apply button
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {});
                      Navigator.pop(context);
                      _applyFilters();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(12)),
                    ),
                    child: const Text('Apply Filter',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.white,
                        )),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dec() => InputDecoration(
    contentPadding: const EdgeInsets.symmetric(
        horizontal: 12, vertical: 10),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(
          color: AppColors.primary, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(
          color: AppColors.primary, width: 2),
    ),
    border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10)),
  );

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
    if (parts.length >= 2)
      return '${parts[0][0]}${parts[1][0]}'
          .toUpperCase();
    return parts[0].isNotEmpty
        ? parts[0][0].toUpperCase()
        : '?';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        automaticallyImplyLeading: false,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            const Text('Find Matches',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.white,
                )),
            if (_anyFilterActive) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius:
                  BorderRadius.circular(10),
                ),
                child: Text(
                  '${_results.length} results',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (_anyFilterActive)
            TextButton(
              onPressed: _resetAll,
              child: const Text('Reset',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.white,
                  )),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh_rounded,
                  color: AppColors.white, size: 22),
              onPressed: _loadAll,
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Filter Chips ──
          Container(
            color: AppColors.white,
            child: Column(
              children: [
                SizedBox(
                  height: 56,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12),
                    itemCount: _chips.length,
                    itemBuilder: (_, i) {
                      final chip = _chips[i];
                      final active = _isChipActive(chip);
                      final selected =
                          _activeChip == chip;
                      final isAll = chip == 'All';

                      return GestureDetector(
                        onTap: () => _onChipTap(chip),
                        child: AnimatedContainer(
                          duration: const Duration(
                              milliseconds: 200),
                          margin:
                          const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 10),
                          padding:
                          const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7),
                          decoration: BoxDecoration(
                            color: (isAll && selected) ||
                                active
                                ? AppColors.primary
                                : AppColors.white,
                            borderRadius:
                            BorderRadius.circular(20),
                            border: Border.all(
                              color: active || selected
                                  ? AppColors.primary
                                  : AppColors.grey200,
                              width: 1.5,
                            ),
                            boxShadow: active || selected
                                ? [
                              BoxShadow(
                                color: AppColors
                                    .primary
                                    .withOpacity(
                                    0.2),
                                blurRadius: 6,
                                offset:
                                const Offset(
                                    0, 2),
                              )
                            ]
                                : [],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isAll
                                    ? Icons.grid_view_rounded
                                    : active
                                    ? Icons.check_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 13,
                                color: (active ||
                                    (isAll && selected))
                                    ? AppColors.white
                                    : AppColors.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _chipLabel(chip),
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  fontWeight:
                                  FontWeight.w600,
                                  color: (active ||
                                      (isAll &&
                                          selected))
                                      ? AppColors.white
                                      : AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_anyFilterActive)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    color: AppColors.primaryLight,
                    child: Row(
                      children: [
                        const Icon(
                            Icons.filter_alt_rounded,
                            size: 14,
                            color: AppColors.primary),
                        const SizedBox(width: 6),
                        Text(
                          '${_results.length} profiles match your filters',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: _resetAll,
                          child: const Text('Clear all',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration
                                    .underline,
                              )),
                        ),
                      ],
                    ),
                  ),
                const Divider(
                    color: AppColors.grey100, height: 1),
              ],
            ),
          ),

          // ── Results ──
          Expanded(
            child: _loading
                ? const Center(
                child: CircularProgressIndicator(
                    color: AppColors.primary))
                : _results.isEmpty
                ? const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No Profiles Found',
              subtitle:
              'Try changing your filters',
            )
                : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _anyFilterActive
                  ? _applyFilters
                  : _loadAll,
              child: ListView.builder(
                padding:
                const EdgeInsets.fromLTRB(
                    14, 12, 14, 20),
                itemCount: _results.length,
                itemBuilder: (_, i) {
                  final r = _results[i];
                  final name =
                      r['full_name'] ?? 'User';
                  final city = r['city'] ?? '';
                  final age = r['age'];
                  final score =
                      r['match_score'] ?? 0;
                  final photoUrl =
                  r['profile_photo'];
                  final userId =
                      r['user_id'] ?? '';
                  final education =
                      r['education'] ?? '';
                  final profession =
                      r['profession'] ?? '';

                  return Container(
                    margin:
                    const EdgeInsets.only(
                        bottom: 12),
                    decoration: BoxDecoration(
                      borderRadius:
                      BorderRadius.circular(
                          14),
                      color: AppColors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withOpacity(0.06),
                          blurRadius: 8,
                          offset:
                          const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        // Photo
                        GestureDetector(
                          onTap: () => Navigator
                              .of(context)
                              .pushNamed(
                            AppRoutes.userDetail,
                            arguments: r,
                          ),
                          child: Stack(
                            children: [
                              Container(
                                height: 180,
                                width: double
                                    .infinity,
                                decoration:
                                BoxDecoration(
                                  borderRadius:
                                  const BorderRadius
                                      .only(
                                    topLeft: Radius
                                        .circular(
                                        14),
                                    topRight: Radius
                                        .circular(
                                        14),
                                  ),
                                  color: _avatarColor(
                                      name)
                                      .withOpacity(
                                      0.13),
                                ),
                                child: photoUrl !=
                                    null
                                    ? ClipRRect(
                                  borderRadius:
                                  const BorderRadius
                                      .only(
                                    topLeft:
                                    Radius.circular(
                                        14),
                                    topRight:
                                    Radius.circular(
                                        14),
                                  ),
                                  child: Image
                                      .network(
                                    photoUrl,
                                    fit: BoxFit
                                        .cover,
                                    errorBuilder:
                                        (_,
                                        __,
                                        ___) =>
                                        _avatarWidget(
                                            name),
                                  ),
                                )
                                    : _avatarWidget(
                                    name),
                              ),
                              Positioned(
                                top: 10, left: 10,
                                child: Container(
                                  padding: const EdgeInsets
                                      .symmetric(
                                      horizontal:
                                      8,
                                      vertical:
                                      3),
                                  decoration:
                                  BoxDecoration(
                                    color: AppColors
                                        .primary,
                                    borderRadius:
                                    BorderRadius
                                        .circular(
                                        20),
                                  ),
                                  child: Text(
                                      '$score% Match',
                                      style: const TextStyle(
                                          fontFamily:
                                          'Inter',
                                          fontSize:
                                          11,
                                          fontWeight:
                                          FontWeight
                                              .w700,
                                          color: AppColors
                                              .white)),
                                ),
                              ),
                              if (city.isNotEmpty)
                                Positioned(
                                  bottom: 8,
                                  left: 10,
                                  child: Row(
                                    children: [
                                      const Icon(
                                          Icons
                                              .location_on_rounded,
                                          color: Colors
                                              .white,
                                          size:
                                          12),
                                      const SizedBox(
                                          width:
                                          3),
                                      Text(
                                        city,
                                        style: const TextStyle(
                                            fontFamily:
                                            'Inter',
                                            fontSize:
                                            11,
                                            color: Colors
                                                .white,
                                            fontWeight:
                                            FontWeight
                                                .w600,
                                            shadows: [
                                              Shadow(
                                                  color: Colors
                                                      .black54,
                                                  blurRadius:
                                                  4)
                                            ]),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Info + Buttons
                        Padding(
                          padding:
                          const EdgeInsets
                              .fromLTRB(
                              12, 10, 12, 12),
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment
                                .start,
                            children: [
                              Text(name,
                                  style: const TextStyle(
                                      fontFamily:
                                      'Inter',
                                      fontSize:
                                      14,
                                      fontWeight:
                                      FontWeight
                                          .w700,
                                      color: AppColors
                                          .black)),
                              const SizedBox(
                                  height: 2),
                              Text(
                                [
                                  if (age != null)
                                    '$age yrs',
                                  if (education
                                      .isNotEmpty)
                                    education,
                                  if (profession
                                      .isNotEmpty)
                                    profession,
                                ].join(' · '),
                                style: const TextStyle(
                                    fontFamily:
                                    'Inter',
                                    fontSize: 11,
                                    color: AppColors
                                        .grey600),
                                overflow:
                                TextOverflow
                                    .ellipsis,
                              ),
                              const SizedBox(
                                  height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 38,
                                      child: OutlinedButton(
                                          onPressed: () =>
                                              Navigator.of(context).pushNamed(
                                                AppRoutes.userDetail,
                                                arguments: r,
                                              ),
                                          style: OutlinedButton.styleFrom(
                                              side: const BorderSide(color: AppColors.primary, width: 1.5),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              padding: EdgeInsets.zero),
                                          child: const Text('View Profile',
                                              style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary))),
                                    ),
                                  ),
                                  const SizedBox(
                                      width: 8),
                                  Expanded(
                                    child: SizedBox(
                                      height: 38,
                                      child: ElevatedButton.icon(
                                          onPressed: () =>
                                              Navigator.of(context).pushNamed(
                                                AppRoutes.chat,
                                                arguments: {
                                                  'name': name,
                                                  'userId': userId,
                                                },
                                              ),
                                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 13, color: AppColors.white),
                                          label: const Text('Message',
                                              style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.white)),
                                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: const EdgeInsets.symmetric(horizontal: 8))),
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
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarWidget(String name) {
    return Center(
      child: Container(
        width: 68, height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _avatarColor(name),
        ),
        child: Center(
          child: Text(_initials(name),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              )),
        ),
      ),
    );
  }
}

// ── LIST PICKER ───────────────────────────────────────────────
class _ListPicker extends StatefulWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;

  const _ListPicker({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  @override
  State<_ListPicker> createState() =>
      _ListPickerState();
}

class _ListPickerState extends State<_ListPicker> {
  String _search = '';
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.options
        .where((o) => o
        .toLowerCase()
        .contains(_search.toLowerCase()))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _ctrl,
          onChanged: (v) =>
              setState(() => _search = v),
          style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: AppColors.black),
          decoration: InputDecoration(
            hintText: 'Search...',
            hintStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppColors.grey400),
            prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.grey400, size: 18),
            suffixIcon: _search.isNotEmpty
                ? GestureDetector(
              onTap: () {
                _ctrl.clear();
                setState(() => _search = '');
              },
              child: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: AppColors.grey400),
            )
                : null,
            contentPadding: const EdgeInsets.symmetric(
                vertical: 10, horizontal: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                  color: AppColors.grey200, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                  color: AppColors.primary, width: 1.5),
            ),
            filled: true,
            fillColor: const Color(0xFFF5F5F5),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 180,
          child: ListView.builder(
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final opt = filtered[i];
              final sel = widget.selected == opt ||
                  (widget.selected.isEmpty && i == 0);
              return GestureDetector(
                onTap: () => widget.onSelect(opt),
                child: AnimatedContainer(
                  duration:
                  const Duration(milliseconds: 150),
                  margin:
                  const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: sel
                        ? AppColors.primaryLight
                        : AppColors.white,
                    borderRadius:
                    BorderRadius.circular(10),
                    border: Border.all(
                      color: sel
                          ? AppColors.primary
                          : AppColors.grey200,
                      width: sel ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(opt,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: sel
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: sel
                                  ? AppColors.primary
                                  : AppColors.black,
                            )),
                      ),
                      if (sel)
                        const Icon(Icons.check_rounded,
                            color: AppColors.primary,
                            size: 16),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}