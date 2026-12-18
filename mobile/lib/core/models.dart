/// The signed-in user, as returned by the backend.
class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.language,
  });

  final String id;
  final String name;
  final String email;
  final String language; // 'en' or 'bn'

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        language: json['language'] as String,
      );
}

/// How important a task is.
enum Priority { low, medium, high }

/// One item on the to-do list.
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.priority,
    required this.dueDate,
    required this.isDone,
    this.dueTime,
  });

  final String id;
  final String title;
  final Priority priority;
  final DateTime? dueDate; // date only, no time
  final String? dueTime; // "12:20", the reminder time (only with a due date)
  final bool isDone;

  /// When the phone should remind you: due date + time, or null.
  DateTime? get remindAt {
    if (dueDate == null || dueTime == null) return null;
    final parts = dueTime!.split(':');
    return DateTime(dueDate!.year, dueDate!.month, dueDate!.day, int.parse(parts[0]), int.parse(parts[1]));
  }

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'] as String,
        title: json['title'] as String,
        priority: Priority.values.byName(json['priority'] as String),
        dueDate: json['due_date'] == null ? null : DateTime.parse(json['due_date'] as String),
        dueTime: (json['due_time'] as String?)?.substring(0, 5),
        isDone: json['is_done'] as bool,
      );

  /// Due before today and not finished yet.
  bool isOverdue(DateTime today) =>
      !isDone && dueDate != null && dueDate!.isBefore(DateTime(today.year, today.month, today.day));
}

/// expense or income
enum MoneyType { expense, income }

/// A spending or income category, such as Food / খাবার.
class Category {
  const Category({required this.id, required this.nameEn, required this.nameBn, required this.type});

  final String id;
  final String nameEn;
  final String nameBn;
  final MoneyType type;

  String name(bool bengali) => bengali ? nameBn : nameEn;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        nameEn: json['name_en'] as String,
        nameBn: json['name_bn'] as String,
        type: MoneyType.values.byName(json['type'] as String),
      );
}

/// One expense or income record.
/// Amounts come from the server as exact strings like "450.00"; we keep that string
/// and only turn it into a number for drawing (never for adding up money).
class MoneyRecord {
  const MoneyRecord({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    required this.note,
    required this.categoryId,
    required this.categoryEn,
    required this.categoryBn,
  });

  final String id;
  final MoneyType type;
  final String amount;
  final DateTime date;
  final String? note;
  final String categoryId;
  final String categoryEn;
  final String categoryBn;

  String categoryName(bool bengali) => bengali ? categoryBn : categoryEn;

  factory MoneyRecord.fromJson(Map<String, dynamic> json) => MoneyRecord(
        id: json['id'] as String,
        type: MoneyType.values.byName(json['type'] as String),
        amount: json['amount'] as String,
        date: DateTime.parse(json['date'] as String),
        note: json['note'] as String?,
        categoryId: json['category_id'] as String,
        categoryEn: json['category_en'] as String,
        categoryBn: json['category_bn'] as String,
      );
}

/// Totals for one month, calculated by the server.
class MonthSummary {
  const MonthSummary({
    required this.income,
    required this.expense,
    required this.balance,
    required this.byCategory,
  });

  final String income;
  final String expense;
  final String balance;
  final List<({String nameEn, String nameBn, String total})> byCategory;

  factory MonthSummary.fromJson(Map<String, dynamic> json) => MonthSummary(
        income: json['income'] as String,
        expense: json['expense'] as String,
        balance: json['balance'] as String,
        byCategory: [
          for (final c in json['expense_by_category'] as List)
            (
              nameEn: c['category_en'] as String,
              nameBn: c['category_bn'] as String,
              total: c['total'] as String,
            ),
        ],
      );
}

/// A monthly spending limit for one category, with how much is already spent.
class Budget {
  const Budget({
    required this.id,
    required this.categoryId,
    required this.categoryEn,
    required this.categoryBn,
    required this.amount,
    required this.spent,
    required this.remaining,
  });

  final String id;
  final String categoryId;
  final String categoryEn;
  final String categoryBn;
  final String amount;
  final String spent;
  final String remaining;

  String categoryName(bool bengali) => bengali ? categoryBn : categoryEn;

  /// 0.0 = nothing spent, 1.0 = limit reached, above 1.0 = over budget.
  double get usedRatio {
    final limit = double.parse(amount);
    return limit <= 0 ? 0 : double.parse(spent) / limit;
  }

  bool get isOver => remaining.startsWith('-');

  factory Budget.fromJson(Map<String, dynamic> json) => Budget(
        id: json['id'] as String,
        categoryId: json['category_id'] as String,
        categoryEn: json['category_en'] as String,
        categoryBn: json['category_bn'] as String,
        amount: json['amount'] as String,
        spent: json['spent'] as String,
        remaining: json['remaining'] as String,
      );
}

/// Income and expense for one month (for the 6-month chart).
class MonthTotals {
  const MonthTotals({required this.month, required this.income, required this.expense});

  /// First day of the month.
  final DateTime month;
  final String income;
  final String expense;

  factory MonthTotals.fromJson(Map<String, dynamic> json) {
    final parts = (json['month'] as String).split('-');
    return MonthTotals(
      month: DateTime(int.parse(parts[0]), int.parse(parts[1])),
      income: json['income'] as String,
      expense: json['expense'] as String,
    );
  }
}

/// One message in the AI chat.
class ChatItem {
  const ChatItem({required this.fromUser, required this.text, this.proposals = const []});

  final bool fromUser;
  final String text;

  /// Things the assistant suggests saving. Nothing is saved until the user taps Save.
  final List<Proposal> proposals;
}

enum ProposalState { waiting, saving, saved, dismissed }

/// A suggested transaction or task from the assistant.
class Proposal {
  Proposal(this.data);

  /// Exactly what the server sent: kind = "transaction" or "task", plus its fields.
  final Map<String, dynamic> data;
  ProposalState state = ProposalState.waiting;

  bool get isTransaction => data['kind'] == 'transaction';
}

/// The assistant's answer.
class ChatReply {
  const ChatReply(this.text, this.proposals);
  final String text;
  final List<Proposal> proposals;
}
