import 'api_client.dart';
import 'models.dart';

/// The two languages the app supports.
enum AppLanguage { english, bengali }

/// All user-facing text in English and Bengali.
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;

  bool get isBengali => language == AppLanguage.bengali;
  String get code => isBengali ? 'bn' : 'en';
  String _t(String en, String bn) => isBengali ? bn : en;

  String get appName => 'Nbot AI';
  String get home => _t('Home', 'হোম');
  String get tasks => _t('Tasks', 'কাজ');
  String get finance => _t('Finance', 'অর্থ');
  String get insights => _t('Insights', 'বিশ্লেষণ');
  String get assistant => _t('AI Assistant', 'এআই সহকারী');
  String get switchLanguage => _t('বাংলা', 'English');

  // Server status
  String get serverChecking => _t('Checking server…', 'সার্ভার যাচাই হচ্ছে…');
  String get serverOnline => _t('Server connected', 'সার্ভার সংযুক্ত');
  String get serverOffline =>
      _t('Server not reachable', 'সার্ভারে সংযোগ করা যাচ্ছে না');
  String get retry => _t('Retry', 'আবার চেষ্টা করুন');

  // Sign in / sign up
  String get tagline => _t('Your personal life and finance assistant',
      'আপনার ব্যক্তিগত জীবন ও অর্থ সহকারী');
  String get signIn => _t('Sign in', 'সাইন ইন');
  String get signUp => _t('Create account', 'অ্যাকাউন্ট খুলুন');
  String get signOut => _t('Sign out', 'সাইন আউট');
  String get name => _t('Name', 'নাম');
  String get email => _t('Email', 'ইমেইল');
  String get password => _t('Password', 'পাসওয়ার্ড');
  String get confirmPassword => _t('Confirm password', 'পাসওয়ার্ড আবার লিখুন');
  String get noAccount => _t("Don't have an account? Create one", 'অ্যাকাউন্ট নেই? নতুন খুলুন');
  String get haveAccount => _t('Already have an account? Sign in', 'অ্যাকাউন্ট আছে? সাইন ইন করুন');
  String hello(String name) => _t('Hello, $name', 'হ্যালো, $name');

  // Validation
  String get nameRequired => _t('Enter your name', 'আপনার নাম লিখুন');
  String get emailInvalid => _t('Enter a valid email', 'সঠিক ইমেইল লিখুন');
  String get passwordTooShort =>
      _t('Use at least 8 characters', 'কমপক্ষে ৮ অক্ষর ব্যবহার করুন');
  String get passwordRequired => _t('Enter your password', 'পাসওয়ার্ড লিখুন');
  String get passwordsDontMatch => _t("Passwords don't match", 'পাসওয়ার্ড মিলছে না');

  // Errors from the server
  String apiError(ApiException e) => switch (e.kind) {
        ApiErrorKind.network => _t("Can't reach the server. Check your connection.",
            'সার্ভারে সংযোগ করা যাচ্ছে না। ইন্টারনেট সংযোগ দেখুন।'),
        ApiErrorKind.unauthorized =>
          _t('Wrong email or password', 'ইমেইল বা পাসওয়ার্ড ভুল'),
        ApiErrorKind.notFound => _t('This item no longer exists', 'এটি আর নেই'),
        ApiErrorKind.conflict => _t('An account with this email already exists',
            'এই ইমেইলে আগেই একটি অ্যাকাউন্ট আছে'),
        ApiErrorKind.validation =>
          _t('Please check the details you entered', 'আপনার দেওয়া তথ্য আবার দেখুন'),
        ApiErrorKind.server =>
          _t('Something went wrong. Please try again.', 'কিছু ভুল হয়েছে। আবার চেষ্টা করুন।'),
      };

  // Dates
  String get today => _t('Today', 'আজ');
  String get tomorrow => _t('Tomorrow', 'আগামীকাল');
  String get yesterday => _t('Yesterday', 'গতকাল');
  String monthShort(int month) => (isBengali
          ? const ['জানু', 'ফেব্রু', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টে', 'অক্টো', 'নভে', 'ডিসে']
          : const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'])
      .elementAt(month - 1);

  // Tasks
  String get openTasks => _t('To do', 'বাকি');
  String get doneTasks => _t('Done', 'শেষ');
  String get addTask => _t('Add task', 'কাজ যোগ করুন');
  String get editTask => _t('Edit task', 'কাজ এডিট করুন');
  String get taskTitle => _t('What do you need to do?', 'কী করতে হবে?');
  String get titleRequired => _t('Write a title', 'একটা শিরোনাম লিখুন');
  String get priority => _t('Priority', 'গুরুত্ব');
  String priorityName(Priority p) => switch (p) {
        Priority.low => _t('Low', 'কম'),
        Priority.medium => _t('Medium', 'মাঝারি'),
        Priority.high => _t('High', 'বেশি'),
      };
  String get dueDate => _t('Due date', 'শেষ তারিখ');
  String get noDueDate => _t('No due date', 'তারিখ নেই');
  String get pickDate => _t('Pick a date', 'তারিখ বাছুন');
  String get removeDate => _t('Remove date', 'তারিখ সরান');
  String get save => _t('Save', 'সেভ করুন');
  String get cancel => _t('Cancel', 'বাতিল');
  String get delete => _t('Delete', 'মুছুন');
  String get deleteTaskQuestion => _t('Delete this task?', 'কাজটি মুছে ফেলবেন?');
  String get overdue => _t('Overdue', 'সময় পেরিয়েছে');
  String get noOpenTasks =>
      _t('Nothing to do. Tap + to add a task.', 'কোনো কাজ বাকি নেই। + চেপে কাজ যোগ করুন।');
  String get noDoneTasks => _t('No finished tasks yet.', 'এখনো কোনো কাজ শেষ হয়নি।');

  // Placeholders for later steps
  String get comingSoon =>
      _t('This screen is built in a later step.', 'এই স্ক্রিনটি পরের ধাপে তৈরি হবে।');
  String get financeSoon => _t('Record expenses, income and budgets here (step 4).',
      'এখানে খরচ, আয় ও বাজেট লিখবেন (ধাপ ৪)।');
  String get insightsSoon => _t('Spending charts will appear here (step 5).',
      'খরচের চার্ট এখানে দেখা যাবে (ধাপ ৫)।');
  String get assistantSoon => _t('Chat with Nbot in English or Bengali (step 6).',
      'ইংরেজি বা বাংলায় Nbot-এর সাথে কথা বলুন (ধাপ ৬)।');
}
