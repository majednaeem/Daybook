/// The two languages the app supports.
enum AppLanguage { english, bengali }

/// All user-facing text in English and Bengali.
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isBengali => language == AppLanguage.bengali;
  String _t(String en, String bn) => isBengali ? bn : en;

  String get appName => 'Nbot AI';
  String get home => _t('Home', 'হোম');
  String get tasks => _t('Tasks', 'কাজ');
  String get finance => _t('Finance', 'অর্থ');
  String get insights => _t('Insights', 'বিশ্লেষণ');
  String get assistant => _t('AI Assistant', 'এআই সহকারী');
  String get switchLanguage => _t('বাংলা', 'English');

  String get serverChecking => _t('Checking server…', 'সার্ভার যাচাই হচ্ছে…');
  String get serverOnline => _t('Server connected', 'সার্ভার সংযুক্ত');
  String get serverOffline =>
      _t('Server not reachable', 'সার্ভারে সংযোগ করা যাচ্ছে না');
  String get retry => _t('Retry', 'আবার চেষ্টা করুন');

  String get comingSoon =>
      _t('This screen is built in a later step.', 'এই স্ক্রিনটি পরের ধাপে তৈরি হবে।');
  String get tasksSoon => _t('Add and track your tasks here (step 3).',
      'এখানে আপনার কাজ যোগ ও ট্র্যাক করবেন (ধাপ ৩)।');
  String get financeSoon => _t('Record expenses, income and budgets here (step 4).',
      'এখানে খরচ, আয় ও বাজেট লিখবেন (ধাপ ৪)।');
  String get insightsSoon => _t('Spending charts will appear here (step 5).',
      'খরচের চার্ট এখানে দেখা যাবে (ধাপ ৫)।');
  String get assistantSoon => _t('Chat with Nbot in English or Bengali (step 6).',
      'ইংরেজি বা বাংলায় Nbot-এর সাথে কথা বলুন (ধাপ ৬)।');
}
