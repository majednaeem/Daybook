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
  });

  final String id;
  final String title;
  final Priority priority;
  final DateTime? dueDate; // date only, no time
  final bool isDone;

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'] as String,
        title: json['title'] as String,
        priority: Priority.values.byName(json['priority'] as String),
        dueDate: json['due_date'] == null ? null : DateTime.parse(json['due_date'] as String),
        isDone: json['is_done'] as bool,
      );

  /// Due before today and not finished yet.
  bool isOverdue(DateTime today) =>
      !isDone && dueDate != null && dueDate!.isBefore(DateTime(today.year, today.month, today.day));
}
