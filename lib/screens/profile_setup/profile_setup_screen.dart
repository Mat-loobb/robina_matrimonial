import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/profile_service.dart';
import '../../providers/auth_provider.dart';

class ProfileSetupScreen extends StatefulWidget {
  // ✅ Edit mode support
  final bool isEditMode;
  final Map<String, dynamic>? existingProfile;

  const ProfileSetupScreen({
    super.key,
    this.isEditMode = false,
    this.existingProfile,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  int _step = 1;
  final int _totalSteps = 6;
  bool _isLoading = false;

  DateTime? _dob;
  String _height = '', _weight = '';
  String _maritalStatus = '', _caste = '', _motherTongue = '';
  String _houseOwnership = '', _houseSize = '';
  String _country = '', _city = '';
  String _sect = '';
  String _familyStatus = '', _familyValues = '', _siblings = '';
  String _education = '', _employment = '', _income = '';
  final TextEditingController _institutionCtrl = TextEditingController();
  final TextEditingController _professionCtrl = TextEditingController();
  String _dietary = '', _exercise = '', _smoking = '', _livingStyle = '';
  File? _profilePhoto;
  int _prefAgeMin = 18, _prefAgeMax = 35;
  List<String> _prefCaste = [];
  String _prefEducation = '', _prefCity = '';
  String _prefMarital = '', _prefFamily = '';

  @override
  void initState() {
    super.initState();
    // ✅ Edit mode mein existing data load karo
    if (widget.isEditMode && widget.existingProfile != null) {
      _loadExistingData(widget.existingProfile!);
    }
  }

  void _loadExistingData(Map<String, dynamic> p) {
    // Step 1
    if (p['date_of_birth'] != null) {
      try { _dob = DateTime.parse(p['date_of_birth']); } catch (_) {}
    }
    _height = p['height_cm'] != null ? '${p['height_cm'].toString()} cm' : '';
    _weight = p['weight_kg'] != null ? '${p['weight_kg'].toString()} kg' : '';
    _maritalStatus = p['marital_status'] ?? '';
    _caste = p['caste'] ?? '';
    _motherTongue = p['mother_tongue'] ?? '';

    // Step 2
    _houseOwnership = p['house_ownership'] ?? '';
    _houseSize = p['house_size'] ?? '';
    _country = p['country'] ?? '';
    _city = p['city'] ?? '';

    // Step 3
    _sect = p['sect'] ?? '';
    _familyStatus = p['family_status'] ?? '';
    _familyValues = p['family_values'] ?? '';
    _siblings = p['siblings_count']?.toString() ?? '';

    // Step 4
    _education = p['education'] ?? '';
    _institutionCtrl.text = p['institution_name'] ?? '';
    _professionCtrl.text = p['profession'] ?? '';
    _employment = p['employment_status'] ?? '';
    _income = p['annual_income'] ?? '';

    // Step 5
    _dietary = p['dietary_preference'] ?? '';
    _exercise = p['exercise_habits'] ?? '';
    _smoking = p['smoking'] ?? '';
    _livingStyle = p['living_style'] ?? '';

    // Step 6 — ✅ int.tryParse se safe conversion
    _prefAgeMin = int.tryParse(p['pref_age_min']?.toString() ?? '') ?? 18;
    _prefAgeMax = int.tryParse(p['pref_age_max']?.toString() ?? '') ?? 35;
    if (p['pref_caste'] != null) {
      _prefCaste = List<String>.from(p['pref_caste']);
    }
    _prefEducation = p['pref_education'] ?? '';
    _prefCity = p['pref_city'] ?? '';
    _prefMarital = p['pref_marital_status'] ?? '';
    _prefFamily = p['pref_family_status'] ?? '';
  }

  @override
  void dispose() {
    _institutionCtrl.dispose();
    _professionCtrl.dispose();
    super.dispose();
  }

  void _next() async {
    setState(() => _isLoading = true);

    Map<String, dynamic> result = {'success': true};

    switch (_step) {
      case 1:
        result = await ProfileService.saveStep1(
          dateOfBirth: _dob != null
              ? '${_dob!.year}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}'
              : null,
          heightCm: _height.isNotEmpty ? int.tryParse(_height.replaceAll(' cm', '')) : null,
          weightKg: _weight.isNotEmpty ? int.tryParse(_weight.replaceAll(' kg', '')) : null,
          maritalStatus: _maritalStatus.isNotEmpty ? _maritalStatus : null,
          caste: _caste.isNotEmpty ? _caste : null,
          motherTongue: _motherTongue.isNotEmpty ? _motherTongue : null,
        );
        break;
      case 2:
        result = await ProfileService.saveStep2(
          houseOwnership: _houseOwnership.isNotEmpty ? _houseOwnership : null,
          houseSize: _houseSize.isNotEmpty ? _houseSize : null,
          country: _country.isNotEmpty ? _country : null,
          city: _city.isNotEmpty ? _city : null,
        );
        break;
      case 3:
        result = await ProfileService.saveStep3(
          sect: _sect.isNotEmpty ? _sect : null,
          familyStatus: _familyStatus.isNotEmpty ? _familyStatus : null,
          familyValues: _familyValues.isNotEmpty ? _familyValues : null,
          siblingsCount: _siblings.isNotEmpty ? _siblings : null,
        );
        break;
      case 4:
        result = await ProfileService.saveStep4(
          education: _education.isNotEmpty ? _education : null,
          institutionName: _institutionCtrl.text.trim().isNotEmpty ? _institutionCtrl.text.trim() : null,
          profession: _professionCtrl.text.trim().isNotEmpty ? _professionCtrl.text.trim() : null,
          employmentStatus: _employment.isNotEmpty ? _employment : null,
          annualIncome: _income.isNotEmpty ? _income : null,
        );
        break;
      case 5:
        result = await ProfileService.saveStep5(
          dietaryPreference: _dietary.isNotEmpty ? _dietary : null,
          exerciseHabits: _exercise.isNotEmpty ? _exercise : null,
          smoking: _smoking.isNotEmpty ? _smoking : null,
          livingStyle: _livingStyle.isNotEmpty ? _livingStyle : null,
        );
        if (result['success'] && _profilePhoto != null) {
          final photoResult = await ProfileService.uploadPhoto(_profilePhoto!);
          if (!photoResult['success'] && mounted) {
            showAppSnackBar(context, 'Photo upload failed. You can upload later from profile.', isError: true);
          }
        }
        break;
      case 6:
        result = await ProfileService.saveStep6(
          prefAgeMin: _prefAgeMin,
          prefAgeMax: _prefAgeMax,
          prefCaste: _prefCaste.isNotEmpty ? _prefCaste : [],
          prefEducation: _prefEducation.isNotEmpty ? _prefEducation : null,
          prefCity: _prefCity.isNotEmpty ? _prefCity : null,
          prefMaritalStatus: _prefMarital.isNotEmpty ? _prefMarital : null,
          prefFamilyStatus: _prefFamily.isNotEmpty ? _prefFamily : null,
        );
        break;
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!mounted) return;
    if (result['success']) {
      if (_step < _totalSteps) {
        setState(() => _step++);
      } else {
        await context.read<AuthProvider>().checkLoginStatus();
        if (!mounted) return;
        if (widget.isEditMode) {
          showAppSnackBar(context, 'Profile updated successfully!');
          Navigator.of(context).pop(true);
        } else {
          showAppSnackBar(context, 'Profile setup complete!');
          Navigator.of(context).pushReplacementNamed(AppRoutes.home);
        }
      }
    } else {
      showAppSnackBar(context, result['message'] ?? 'Failed to save. Try again.', isError: true);
    }
  }

  void _skip() {
    if (_step < _totalSteps) {
      setState(() => _step++);
    } else {
      if (widget.isEditMode) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacementNamed(AppRoutes.home);
      }
    }
  }

  void _back() {
    if (_step > 1) {
      setState(() => _step--);
    } else {
      Navigator.of(context).pop();
    }
  }

  String _stepTitle(int step) {
    const titles = ['', 'Personal Information', 'Residence Information', 'Religion & Family', 'Education & Career', 'Lifestyle', 'Partner Preferences'];
    return titles[step];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white, size: 20),
          onPressed: _isLoading ? null : _back,
        ),
        title: Text(
          widget.isEditMode ? 'Edit — ${_stepTitle(_step)}' : _stepTitle(_step),
          style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.white),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: StepProgress(current: _step, total: _totalSteps),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _buildStep(),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.of(context).padding.bottom + 14),
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(top: BorderSide(color: AppColors.grey100)),
        ),
        child: Row(
          children: [
            if (widget.isEditMode) ...[
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _skip,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primary, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Skip', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 46,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _next,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.7),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                      : Text(
                    _step == _totalSteps
                        ? (widget.isEditMode ? 'Save Changes' : 'Complete Profile')
                        : 'Continue',
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 1: return _buildStep1();
      case 2: return _buildStep2();
      case 3: return _buildStep3();
      case 4: return _buildStep4();
      case 5: return _buildStep5();
      case 6: return _buildStep6();
      default: return const SizedBox();
    }
  }

  Widget _buildStep1() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _FieldLabel(label: 'Date of Birth'),
      const SizedBox(height: 6),
      GestureDetector(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: _dob ?? DateTime(1995),
            firstDate: DateTime(1950),
            lastDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
            builder: (ctx, child) => Theme(data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(primary: AppColors.primary)), child: child!),
          );
          if (picked != null) setState(() => _dob = picked);
        },
        child: _PickerBox(
          value: _dob == null ? null : '${_dob!.day.toString().padLeft(2, '0')}/${_dob!.month.toString().padLeft(2, '0')}/${_dob!.year}',
          hint: 'dd / mm / yyyy',
        ),
      ),
      const SizedBox(height: 14),
      _PickerField(label: 'Height (cm)', hint: 'Select Height', value: _height, options: AppConstants.heights, onSelected: (v) => setState(() => _height = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Weight (kg)', hint: 'Select Weight', value: _weight, options: AppConstants.weights, onSelected: (v) => setState(() => _weight = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Marital Status', hint: 'Select Status', value: _maritalStatus, options: AppConstants.maritalStatuses, onSelected: (v) => setState(() => _maritalStatus = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Muslim Caste', hint: 'Select Caste', value: _caste, options: AppConstants.muslimCastes, onSelected: (v) => setState(() => _caste = v), searchable: true),
      const SizedBox(height: 14),
      _PickerField(label: 'Mother Tongue', hint: 'Select Language', value: _motherTongue, options: AppConstants.motherTongues, onSelected: (v) => setState(() => _motherTongue = v)),
    ]);
  }

  Widget _buildStep2() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _PickerField(label: 'House Ownership', hint: 'Select Ownership', value: _houseOwnership, options: AppConstants.houseOwnership, onSelected: (v) => setState(() => _houseOwnership = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'House Size', hint: 'Select Size', value: _houseSize, options: AppConstants.houseSizes, onSelected: (v) => setState(() => _houseSize = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Country of Residence', hint: 'Select Country', value: _country, options: AppConstants.countries, onSelected: (v) => setState(() => _country = v), searchable: true),
      const SizedBox(height: 14),
      _PickerField(label: 'Residence City', hint: 'Select City', value: _city, options: AppConstants.pakistaniCities, onSelected: (v) => setState(() => _city = v), searchable: true),
    ]);
  }

  Widget _buildStep3() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Religion & Family', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary)),
      const SizedBox(height: 16),
      _FieldLabel(label: 'Religion'),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        decoration: BoxDecoration(color: AppColors.grey100, border: Border.all(color: AppColors.primary, width: 1.5), borderRadius: BorderRadius.circular(10)),
        child: const Row(children: [
          Text('Islam', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black)),
          Spacer(),
          Icon(Icons.lock_outline_rounded, color: AppColors.grey400, size: 16),
        ]),
      ),
      const SizedBox(height: 14),
      _PickerField(label: 'Sect (Optional)', hint: 'Select Sect', value: _sect, options: AppConstants.islamicSects, onSelected: (v) => setState(() => _sect = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Family Status', hint: 'Select Status', value: _familyStatus, options: AppConstants.familyStatuses, onSelected: (v) => setState(() => _familyStatus = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Family Values (Optional)', hint: 'Select Values', value: _familyValues, options: AppConstants.familyValues, onSelected: (v) => setState(() => _familyValues = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Number of Siblings (Optional)', hint: 'Select Number', value: _siblings, options: AppConstants.siblingsCount, onSelected: (v) => setState(() => _siblings = v)),
    ]);
  }

  Widget _buildStep4() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Education & Career', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary)),
      const SizedBox(height: 16),
      _PickerField(label: 'Highest Education', hint: 'Select Education', value: _education, options: AppConstants.educationLevels, onSelected: (v) => setState(() => _education = v)),
      const SizedBox(height: 14),
      CustomTextField(label: 'Institution Name (Optional)', hint: 'e.g. University of Karachi', controller: _institutionCtrl),
      const SizedBox(height: 14),
      CustomTextField(label: 'Profession / Occupation', hint: 'e.g. Software Engineer', controller: _professionCtrl),
      const SizedBox(height: 14),
      _PickerField(label: 'Employment Status', hint: 'Select Status', value: _employment, options: AppConstants.employmentStatuses, onSelected: (v) => setState(() => _employment = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Annual Income (Optional)', hint: 'Select Income', value: _income, options: AppConstants.annualIncomes, onSelected: (v) => setState(() => _income = v)),
    ]);
  }

  Widget _buildStep5() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Lifestyle Preferences', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary)),
      const SizedBox(height: 16),
      _PickerField(label: 'Dietary Preference', hint: 'Select Preference', value: _dietary, options: AppConstants.dietaryPreferences, onSelected: (v) => setState(() => _dietary = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Exercise Habits', hint: 'Select Habit', value: _exercise, options: AppConstants.exerciseHabits, onSelected: (v) => setState(() => _exercise = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Smoking', hint: 'Select Option', value: _smoking, options: AppConstants.smokingOptions, onSelected: (v) => setState(() => _smoking = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Living Style', hint: 'Select Style', value: _livingStyle, options: AppConstants.livingStyles, onSelected: (v) => setState(() => _livingStyle = v)),
      const SizedBox(height: 20),
      const Divider(color: AppColors.grey200),
      const SizedBox(height: 14),
      const Text('Profile Photo', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary)),
      const SizedBox(height: 14),
      Center(child: Column(children: [
        GestureDetector(
          onTap: _showPhotoOptions,
          child: Container(
            width: 96, height: 96,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.primary, width: 2)),
            child: _profilePhoto != null
                ? ClipOval(child: Image.file(_profilePhoto!, fit: BoxFit.cover))
                : const Icon(Icons.camera_alt_outlined, color: AppColors.primary, size: 30),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 42,
          child: OutlinedButton.icon(
            onPressed: () => _pickImage(ImageSource.gallery),
            icon: const Icon(Icons.upload_outlined, size: 15, color: AppColors.primary),
            label: const Text('Choose from Gallery', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary)),
            style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.primary, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, height: 42,
          child: ElevatedButton.icon(
            onPressed: () => _pickImage(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_rounded, size: 15, color: AppColors.white),
            label: const Text('Take Photo', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.white)),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _skip,
          child: const Text('Skip for Now', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.primary, decoration: TextDecoration.underline)),
        ),
      ])),
    ]);
  }

  Widget _buildStep6() {
    final dropDec = InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Partner Preferences', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary)),
      const SizedBox(height: 16),
      _FieldLabel(label: 'Preferred Age Range'),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(child: DropdownButtonFormField<int>(
          value: _prefAgeMin, decoration: dropDec,
          style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
          items: List.generate(63, (i) => i + 18).map((a) => DropdownMenuItem(value: a, child: Text('$a'))).toList(),
          onChanged: (v) => setState(() => _prefAgeMin = v!),
        )),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('to', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey600))),
        Expanded(child: DropdownButtonFormField<int>(
          value: _prefAgeMax, decoration: dropDec,
          style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
          items: List.generate(63, (i) => i + 18).map((a) => DropdownMenuItem(value: a, child: Text('$a'))).toList(),
          onChanged: (v) => setState(() => _prefAgeMax = v!),
        )),
      ]),
      const SizedBox(height: 14),
      _MultiPickerField(label: 'Preferred Caste', hint: 'Any', selected: _prefCaste, options: AppConstants.muslimCastes, onSelected: (v) => setState(() => _prefCaste = v), searchable: true),
      const SizedBox(height: 14),
      _PickerField(label: 'Preferred Education', hint: 'Any', value: _prefEducation, options: ['Any', ...AppConstants.educationLevels], onSelected: (v) => setState(() => _prefEducation = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Preferred City', hint: 'Any', value: _prefCity, options: ['Any', ...AppConstants.pakistaniCities], onSelected: (v) => setState(() => _prefCity = v), searchable: true),
      const SizedBox(height: 14),
      _PickerField(label: 'Preferred Marital Status', hint: 'Any', value: _prefMarital, options: ['Any', ...AppConstants.maritalStatuses], onSelected: (v) => setState(() => _prefMarital = v)),
      const SizedBox(height: 14),
      _PickerField(label: 'Preferred Family Status', hint: 'Any', value: _prefFamily, options: ['Any', ...AppConstants.familyStatuses], onSelected: (v) => setState(() => _prefFamily = v)),
    ]);
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) {
        final bottom = MediaQuery.of(context).viewInsets.bottom;
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
              ListTile(contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary, size: 20),
                  title: const Text('Choose from Gallery', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500)),
                  onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); }),
              ListTile(contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary, size: 20),
                  title: const Text('Take Photo', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500)),
                  onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); }),
            ]),
          ),
        );
      },
    );
  }

  void _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 80);
      if (picked != null) setState(() => _profilePhoto = File(picked.path));
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Failed to pick image', isError: true);
    }
  }
}

// ── HELPER WIDGETS ────────────────────────────────────────────
class _FieldLabel extends StatelessWidget {
  final String label;
  const _FieldLabel({required this.label});
  @override
  Widget build(BuildContext context) => Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.grey700));
}

class _PickerBox extends StatelessWidget {
  final String? value;
  final String hint;
  const _PickerBox({this.value, required this.hint});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(border: Border.all(color: AppColors.primary, width: 1.5), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Text(value ?? hint, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: value == null ? AppColors.grey400 : AppColors.black)),
        const Spacer(),
        const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.grey500, size: 18),
      ]),
    );
  }
}

class _PickerField extends StatelessWidget {
  final String label, hint, value;
  final List<String> options;
  final ValueChanged<String> onSelected;
  final bool searchable;
  const _PickerField({required this.label, required this.hint, required this.value, required this.options, required this.onSelected, this.searchable = false});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _FieldLabel(label: label),
      const SizedBox(height: 6),
      GestureDetector(
        onTap: () async {
          final result = await BottomSheetPicker.show(context, title: label, options: options, selectedValue: value.isEmpty ? null : value, searchable: searchable);
          if (result != null) onSelected(result);
        },
        child: _PickerBox(value: value.isEmpty ? null : value, hint: hint),
      ),
    ]);
  }
}

class _MultiPickerField extends StatelessWidget {
  final String label, hint;
  final List<String> selected, options;
  final ValueChanged<List<String>> onSelected;
  final bool searchable;
  const _MultiPickerField({required this.label, required this.hint, required this.selected, required this.options, required this.onSelected, this.searchable = false});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _FieldLabel(label: label),
      const SizedBox(height: 6),
      GestureDetector(
        onTap: () async {
          final result = await BottomSheetPicker.show(context, title: label, options: options, multiSelect: true, selectedValues: selected, searchable: searchable);
          if (result != null) onSelected(result as List<String>);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(border: Border.all(color: AppColors.primary, width: 1.5), borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Expanded(child: selected.isEmpty
                ? Text(hint, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400))
                : Wrap(spacing: 6, runSpacing: 4, children: selected.map((s) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
                child: Text(s, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w500)))).toList())),
            const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.grey500, size: 18),
          ]),
        ),
      ),
    ]);
  }
}