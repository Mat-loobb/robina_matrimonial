class AppConstants {
  static const String appName = 'Robina Matrimonial';
  static const String appTagline = 'Find Your Perfect Match';
  static const String appVersion = 'v1.0.0';
  static const int freeMessageLimit = 5;

  // ✅ Live Render URL
  static const String baseUrl = 'https://robina-fastapi.onrender.com';
  // ✅ Agora Config
  static const String agoraAppId = '8733b70ed503472b96a6ae8107007523';

  static const List<String> muslimCastes = [
    'Syed', 'Awan', 'Jat', 'Rajput', 'Pathan', 'Arain', 'Gujjar',
    'Sheikh', 'Memon', 'Ansari', 'Baloch', 'Sindhi', 'Butt', 'Chaudhry',
    'Malik', 'Khan', 'Qureshi', 'Hashmi', 'Abbasi', 'Mughal', 'Niazi',
    'Yousafzai', 'Afridi', 'Marwat', 'Wazir', 'Mehsud', 'Bangash',
    'Khattak', 'Tanoli', 'Swati', 'Turk', 'Kashmiri', 'Hazara',
    'Makrani', 'Rind', 'Bugti', 'Mengal', 'Marri', 'Brahui',
    'Khosa', 'Jamali', 'Talpur', 'Bhutto', 'Soomro',
    'Lohana', 'Other'
  ];

  static const List<String> motherTongues = [
    'Urdu', 'Punjabi', 'Sindhi', 'Pashto', 'Balochi',
    'Saraiki', 'Kashmiri', 'Hindko', 'Brahui', 'Shina',
    'Balti', 'Wakhi', 'Khowar', 'Other'
  ];

  static const List<String> pakistaniCities = [
    'Karachi', 'Lahore', 'Islamabad', 'Rawalpindi', 'Faisalabad',
    'Multan', 'Peshawar', 'Quetta', 'Sialkot', 'Gujranwala',
    'Hyderabad', 'Sukkur', 'Larkana', 'Nawabshah', 'Mirpurkhas',
    'Rahim Yar Khan', 'Bahawalpur', 'Sargodha', 'Gujrat', 'Jhang',
    'Sheikhupura', 'Dera Ghazi Khan', 'Mardan', 'Mingora', 'Abbottabad',
    'Mansehra', 'Kohat', 'Dera Ismail Khan', 'Bannu', 'Charsadda',
    'Nowshera', 'Attock', 'Chakwal', 'Jhelum', 'Mandi Bahauddin',
    'Hafizabad', 'Narowal', 'Kasur', 'Okara', 'Sahiwal',
    'Pakpattan', 'Khanewal', 'Lodhran', 'Vehari', 'Muzaffargarh',
    'Layyah', 'Bhakkar', 'Mianwali', 'Chiniot', 'Toba Tek Singh',
    'Nankana Sahib', 'Wazirabad', 'Daska', 'Gwadar', 'Turbat', 'Other'
  ];

  static const List<String> countries = [
    'Pakistan', 'United Kingdom', 'United States', 'Canada', 'Australia',
    'UAE', 'Saudi Arabia', 'Qatar', 'Kuwait', 'Bahrain', 'Oman',
    'Germany', 'France', 'Italy', 'Spain', 'Netherlands', 'Belgium',
    'Sweden', 'Norway', 'Denmark', 'Switzerland', 'Austria',
    'Malaysia', 'Singapore', 'Turkey', 'Other'
  ];

  static const List<String> islamicSects = [
    'Sunni', 'Shia', 'Deobandi', 'Barelvi', 'Ahle Hadith',
    'Ismaili', 'Other', 'Prefer not to say'
  ];

  static const List<String> educationLevels = [
    'Below Matric', 'Matric (SSC)', 'Intermediate (FSC/FA)',
    'Bachelor\'s Degree', 'Master\'s Degree', 'MS/MPhil',
    'PhD', 'MBBS / MD', 'LLB / LLM', 'Engineering (BE/BSc)',
    'BBA / MBA', 'CA / ACCA', 'Diploma', 'Hafiz-e-Quran', 'Other'
  ];

  static const List<String> maritalStatuses = [
    'Never Married', 'Divorced', 'Widowed', 'Separated'
  ];

  static const List<String> employmentStatuses = [
    'Employed', 'Self-Employed', 'Business / Entrepreneur',
    'Student', 'Unemployed', 'Retired'
  ];

  static const List<String> annualIncomes = [
    'Below 30,000 PKR', '30,000 – 60,000 PKR',
    '60,000 – 100,000 PKR', '100,000 – 200,000 PKR',
    '200,000 – 500,000 PKR', 'Above 500,000 PKR', 'Prefer not to say'
  ];

  static const List<String> familyStatuses = [
    'Upper Class', 'Upper Middle Class', 'Middle Class',
    'Lower Middle Class', 'Working Class'
  ];

  static const List<String> familyValues = [
    'Very Religious', 'Religious', 'Moderate', 'Liberal'
  ];

  static const List<String> dietaryPreferences = [
    'Halal Only', 'Vegetarian', 'No Preference'
  ];

  static const List<String> exerciseHabits = [
    'Daily', 'Weekly', 'Occasionally', 'Rarely', 'Never'
  ];

  static const List<String> smokingOptions = [
    'Never', 'Occasionally', 'Regularly'
  ];

  static const List<String> livingStyles = [
    'Joint Family', 'Nuclear Family', 'Flexible'
  ];

  static const List<String> houseOwnership = [
    'Owned', 'Rented', 'Family-Owned', 'Company Provided'
  ];

  static const List<String> houseSizes = [
    'Apartment', 'House', 'Bungalow', 'Villa', 'Flat'
  ];

  static const List<String> siblingsCount = [
    'None', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10+'
  ];

  static List<String> get heights {
    List<String> list = [];
    for (int i = 140; i <= 220; i++) { list.add('$i cm'); }
    return list;
  }

  static List<String> get weights {
    List<String> list = [];
    for (int i = 40; i <= 150; i++) { list.add('$i kg'); }
    return list;
  }
}

class AppRoutes {
  static const String splash = '/splash';
  static const String logo = '/logo';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String forgotPassword = '/forgot-password';
  static const String verifyOtp = '/verify-otp';
  static const String resetPassword = '/reset-password';
  static const String resetSuccess = '/reset-success';
  static const String signUp = '/sign-up';
  static const String signUpVerifyOtp = '/sign-up-verify-otp';
  static const String profileSetup = '/profile-setup';
  static const String home = '/home';
  static const String notifications = '/notifications';
  static const String profileViews = '/profile-views';
  static const String userDetail = '/user-detail';
  static const String interestRequests = '/interest-requests';
  static const String inbox = '/inbox';
  static const String chat = '/chat';
  static const String audioCall = '/audio-call';
  static const String videoCall = '/video-call';
  static const String matches = '/matches';
  static const String filter = '/filter';
  static const String myProfile = '/my-profile';
  static const String editProfile = '/edit-profile';
  static const String premium = '/premium';
  static const String settings = '/settings';
  static const String blockedUsers = '/blocked-users';
  static const String changePassword = '/change-password';
  static const String privacyPolicy = '/privacy-policy';
  static const String helpSupport = '/help-support';
  static const String socialProfile = '/social-profile';
  static const String followers = '/followers';
}