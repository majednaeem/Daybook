import 'api_client.dart';
import 'formatting.dart';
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

  String get appName => 'DayBook';
  String get home => _t('Home', 'হোম');
  String get tasks => _t('Tasks', 'কাজ');
  String get finance => _t('Money', 'টাকা');
  String get ai => _t('AI', 'AI');
  String get addNew => _t('Add new', 'নতুন যোগ করুন');
  String get savedOk => _t('Saved ✓', 'সেভ হয়েছে ✓');
  String get settings => _t('Settings', 'সেটিংস');
  String get yourName => _t('Your name', 'আপনার নাম');
  String get nameRequired => _t('Write your name', 'আপনার নাম লিখুন');
  String get insights => _t('Insights', 'বিশ্লেষণ');
  String get assistant => _t('AI Assistant', 'এআই সহকারী');
  String get switchLanguage => _t('বাংলা', 'English');

  // Server status
  String get serverChecking => _t('Connecting to server… (can take up to a minute)',
      'সার্ভারে সংযোগ হচ্ছে… (এক মিনিট পর্যন্ত লাগতে পারে)');
  String get serverOnline => _t('Server connected', 'সার্ভার সংযুক্ত');
  String get serverOffline =>
      _t('Server not reachable', 'সার্ভারে সংযোগ করা যাচ্ছে না');
  String get retry => _t('Retry', 'আবার চেষ্টা করুন');

  // First-time setup (single-owner mode: no sign-up, no password)
  String get tagline => _t('Your personal life and finance assistant',
      'আপনার ব্যক্তিগত জীবন ও অর্থ সহকারী');
  String get setupIntro => _t(
      'This app is just for you. Enter your access key once and the app will remember it.',
      'এই অ্যাপটা শুধু আপনার। একবার অ্যাক্সেস কী দিন, অ্যাপ সেটা মনে রাখবে।');
  String get accessKey => _t('Access key', 'অ্যাক্সেস কী');
  String get accessKeyHelp => _t('The OWNER_KEY you set on Render (Environment)',
      'Render-এর Environment-এ যে OWNER_KEY দিয়েছেন');
  String get accessKeyRequired => _t('Enter the access key', 'অ্যাক্সেস কী লিখুন');
  String get yourNameOptional => _t('Your name (optional)', 'আপনার নাম (ঐচ্ছিক)');
  String get start => _t('Start', 'শুরু করুন');
  String get showKey => _t('Show key', 'কী দেখান');
  String hello(String name) => _t('Hello, $name', 'হ্যালো, $name');

  // Errors from the server
  String apiError(ApiException e) => switch (e.kind) {
        ApiErrorKind.network => _t("Can't reach the server. Check your connection.",
            'সার্ভারে সংযোগ করা যাচ্ছে না। ইন্টারনেট সংযোগ দেখুন।'),
        ApiErrorKind.timeout => _t('The server took too long to answer. Please try again.',
            'সার্ভার উত্তর দিতে অনেক সময় নিচ্ছে। একটু পরে আবার চেষ্টা করুন।'),
        ApiErrorKind.unauthorized => _t('Wrong access key', 'অ্যাক্সেস কী ভুল'),
        ApiErrorKind.notFound => _t('This item no longer exists', 'এটি আর নেই'),
        ApiErrorKind.conflict => _t('This already exists', 'এটি আগে থেকেই আছে'),
        ApiErrorKind.validation =>
          _t('Please check the details you entered', 'আপনার দেওয়া তথ্য আবার দেখুন'),
        ApiErrorKind.unavailable => e.detail ??
            _t('This feature is not set up on the server yet.', 'সার্ভারে এই সুবিধাটি এখনো চালু করা হয়নি।'),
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

  String weekday(int day) => (isBengali
          ? const ['সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার', 'শুক্রবার', 'শনিবার', 'রবিবার']
          : const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'])
      .elementAt(day - 1);
  String get thisWeek => _t('This week', 'এই সপ্তাহে');
  String get later => _t('Later', 'পরে');

  // Tasks
  String get task => _t('Task', 'কাজ');
  String get myTasks => _t('My tasks', 'আমার কাজ');
  String tasksLeft(int n) => _t('$n left', '${toBengaliDigits('$n')}টা বাকি');
  String get mostUrgent => _t('Most urgent', 'সবচেয়ে জরুরি');
  String get markDone => _t('Mark done', 'শেষ হয়েছে');
  String get aiTip => _t('Tip: you can also tell the AI, "remind me to pay rent on the 1st".',
      'টিপস: AI-কেও বলতে পারেন, "১ তারিখে বাসা ভাড়া দেওয়ার কথা মনে করিয়ে দিও"।');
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
  String get remindAt => _t('Remind me at', 'কখন মনে করাবো');
  String get noReminder => _t('No reminder', 'রিমাইন্ডার নেই');
  String get reminderTitle => _t('DayBook reminder', 'DayBook রিমাইন্ডার');
  String get reminderHint => _t('Your phone will remind you at this time, even if the app is closed.',
      'অ্যাপ বন্ধ থাকলেও এই সময়ে ফোন আপনাকে মনে করিয়ে দেবে।');
  String get save => _t('Save', 'সেভ করুন');
  String get cancel => _t('Cancel', 'বাতিল');
  String get delete => _t('Delete', 'মুছুন');
  String get deleteTaskQuestion => _t('Delete this task?', 'কাজটি মুছে ফেলবেন?');
  String get overdue => _t('Overdue', 'সময় পেরিয়েছে');
  String get noOpenTasks =>
      _t('Nothing to do. Tap + to add a task.', 'কোনো কাজ বাকি নেই। + চেপে কাজ যোগ করুন।');
  String get noDoneTasks => _t('No finished tasks yet.', 'এখনো কোনো কাজ শেষ হয়নি।');

  String monthLong(int month) => (isBengali
          ? const ['জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর']
          : const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'])
      .elementAt(month - 1);

  // Finance
  String get moneyTitle => _t('Money', 'টাকার হিসাব');
  String get searchMoney => _t('Search notes or categories', 'নোট বা ক্যাটাগরি খুঁজুন');
  String get all => _t('All', 'সব');
  String get nothingFound => _t('Nothing found', 'কিছু পাওয়া যায়নি');
  String get otherCategories => _t('Other', 'অন্যান্য');
  String get note => _t('Note', 'নোট');
  String get addANote => _t('Add a note', 'নোট লিখুন');
  String get typeAmountHint => _t('Tap the keys to enter the amount', 'বোতাম চেপে টাকার পরিমাণ লিখুন');
  String get income => _t('Income', 'আয়');
  String get expense => _t('Expense', 'খরচ');
  String get balance => _t('Balance', 'অবশিষ্ট');
  String get records => _t('Transactions', 'লেনদেন');
  String get budgets => _t('Budgets', 'বাজেট');
  String get previousMonth => _t('Previous month', 'আগের মাস');
  String get nextMonth => _t('Next month', 'পরের মাস');
  String get addRecord => _t('Add transaction', 'লেনদেন যোগ করুন');
  String get editRecord => _t('Edit transaction', 'লেনদেন এডিট করুন');
  String get amount => _t('Amount (৳)', 'পরিমাণ (৳)');
  String get amountInvalid =>
      _t('Enter an amount above 0, like 450 or 99.50', '০-এর বেশি পরিমাণ লিখুন, যেমন ৪৫০ বা ৯৯.৫০');
  String get category => _t('Category', 'ক্যাটাগরি');
  String get categoryRequired => _t('Choose a category', 'একটি ক্যাটাগরি বাছুন');
  String get date => _t('Date', 'তারিখ');
  String get noteOptional => _t('Note (optional)', 'নোট (ঐচ্ছিক)');
  String get deleteRecordQuestion => _t('Delete this transaction?', 'লেনদেনটি মুছে ফেলবেন?');
  String get noRecords => _t('No transactions this month. Tap + to add one.',
      'এই মাসে কোনো লেনদেন নেই। + চেপে যোগ করুন।');
  String get noBudgets => _t('No budgets this month. Set a spending limit for a category.',
      'এই মাসে কোনো বাজেট নেই। কোনো ক্যাটাগরির খরচের সীমা ঠিক করুন।');
  String get setBudget => _t('Set budget', 'বাজেট ঠিক করুন');
  String get monthlyLimit => _t('Monthly limit (৳)', 'মাসিক সীমা (৳)');
  String spentOf(String spent, String limit) => _t('$spent of $limit', '$limit-এর মধ্যে $spent');
  String left(String amount) => _t('$amount left', '$amount বাকি');
  String over(String amount) => _t('$amount over', '$amount বেশি');
  String get deleteBudgetQuestion => _t('Delete this budget?', 'বাজেটটি মুছে ফেলবেন?');

  // Home
  String leftThisMonth(String month) => _t('Left in $month', '$month-এ হাতে আছে');
  String spendingVsLastMonth(int percent) {
    final p = isBengali ? toBengaliDigits('${percent.abs()}') : '${percent.abs()}';
    return percent <= 0
        ? _t('▼ $p% less spent than last month', '▼ গত মাসের চেয়ে $p% কম খরচ')
        : _t('▲ $p% more spent than last month', '▲ গত মাসের চেয়ে $p% বেশি খরচ');
  }
  String get spent => _t('spent', 'খরচ');
  String get seeAll => _t('See all', 'সব দেখুন');
  String get askExample => _t('Ask DayBook AI: "How much did I spend on food this month?"',
      'DayBook AI-কে জিজ্ঞেস করুন: "এই মাসে খাবারে কত খরচ হলো?"');
  String get thisMonth => _t('This month', 'এই মাস');
  String get todayTasks => _t("Today's tasks", 'আজকের কাজ');
  String get nothingDueToday =>
      _t('Nothing due today.', 'আজ কোনো কাজের শেষ তারিখ নেই।');
  String moreTasks(int n) => _t('+$n more', '+আরও ${toBengaliDigits('$n')}টি');

  // Insights
  String get spendingByCategory => _t('Spending by category', 'ক্যাটাগরি অনুযায়ী খরচ');
  String get lastSixMonths => _t('Last 6 months', 'গত ৬ মাস');
  String get noSpendingYet =>
      _t('No expenses this month yet.', 'এই মাসে এখনো কোনো খরচ নেই।');
  String percentOfSpending(String p) =>
      _t('$p% of spending', 'খরচের ${toBengaliDigits(p)}%');
  String get tapAMonth => _t('Tap a month to see its numbers.', 'সংখ্যা দেখতে কোনো মাসে চাপুন।');

  // AI assistant
  String get assistantTagline => _t('Your money and tasks helper', 'আপনার টাকা আর কাজের সহকারী');
  List<String> get chatSuggestions => isBengali
      ? const ['এই মাসে কত খরচ হলো?', 'এই সপ্তাহে কোন কাজ বাকি?', 'আজ রিকশায় ৫০ টাকা খরচ']
      : const ['How much did I spend this month?', 'What tasks are due this week?', 'Add 50 taka rickshaw today'];
  String get askAi => _t('Ask DayBook AI…', 'DayBook AI-কে জিজ্ঞেস করুন…');
  String get send => _t('Send', 'পাঠান');
  String get thinking => _t('DayBook AI is thinking…', 'DayBook AI ভাবছে…');
  String get chatWelcome => _t(
      'Hi! Ask me about your money or tasks. For example:\n"How much did I spend on food this month?"\n"Add 120 taka for rickshaw today"\n"What tasks are due this week?"',
      'হ্যালো! আপনার টাকা বা কাজ নিয়ে জিজ্ঞেস করুন। যেমন:\n"এই মাসে খাবারে কত খরচ হলো?"\n"আজ রিকশায় ১২০ টাকা খরচ যোগ করো"\n"এই সপ্তাহে কোন কাজগুলো বাকি?"');
  String get clearChat => _t('Clear chat', 'চ্যাট মুছুন');
  String get clearChatQuestion => _t('Delete the whole chat?', 'পুরো চ্যাট মুছে ফেলবেন?');
  String get suggestion => _t('Suggestion: not saved yet', 'প্রস্তাব: এখনো সেভ হয়নি');
  String get saved => _t('Saved', 'সেভ হয়েছে');
  String get dismissed => _t('Not saved', 'সেভ করা হয়নি');
  String get dismiss => _t('No', 'না');
  String get newTask => _t('New task', 'নতুন কাজ');
  String get addExpense => _t('Add expense', 'খরচ যোগ');

  // Server address
  String get serverAddress => _t('Server address', 'সার্ভারের ঠিকানা');
  String get serverAddressHelp => _t(
      'The address of the computer running the DayBook server, like http://192.168.0.105:8000',
      'যে কম্পিউটারে DayBook সার্ভার চলছে তার ঠিকানা, যেমন http://192.168.0.105:8000');
  String get serverAddressInvalid =>
      _t('Start with http:// or https://', 'http:// বা https:// দিয়ে শুরু করুন');
  String get changeServer => _t('Change server address', 'সার্ভারের ঠিকানা বদলান');
}
