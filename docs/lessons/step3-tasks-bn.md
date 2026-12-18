# লেসন ৩: Tasks (কাজের তালিকা)

এই ধাপে অ্যাপের **Tasks** ট্যাব কাজ করা শুরু করলো: কাজ যোগ করা, দেখা, এডিট করা, শেষ হলে টিক দেওয়া, আর মুছে ফেলা। লেসনের শেষে **তোমার নিজের কাজ** আছে: Home-এ "আজকের কাজ" কার্ডটা তুমি নিজে বানাবে।

লেসনটা এই ক্রমে পড়ো:

1. CRUD কী (অংশ ১)
2. নতুন কোড চালিয়ে দেখো (অংশ ২)
3. সার্ভারের কোড বোঝো (অংশ ৩)
4. অ্যাপের কোড বোঝো (অংশ ৪)
5. নিজে বানাও (অংশ ৫)

---

## ১. CRUD: প্রায় সব অ্যাপের মূল কাজ

প্রায় সব অ্যাপ (ফেসবুক, নোট অ্যাপ, ব্যাংকের অ্যাপ) আসলে চারটা কাজই বারবার করে। এর নাম **CRUD**:

| অক্ষর | মানে | Tasks-এ উদাহরণ | HTTP | সার্ভারের ঠিকানা |
| --- | --- | --- | --- | --- |
| **C**reate | নতুন বানানো | + চেপে কাজ যোগ | `POST` | `/api/v1/tasks` |
| **R**ead | পড়া/দেখা | তালিকা দেখানো | `GET` | `/api/v1/tasks?done=false` |
| **U**pdate | বদলানো | টিক দেওয়া, নাম বদলানো | `PATCH` | `/api/v1/tasks/{id}` |
| **D**elete | মোছা | কাজ মুছে ফেলা | `DELETE` | `/api/v1/tasks/{id}` |

`{id}` মানে প্রতিটা কাজের নিজস্ব পরিচয় নম্বর (UUID), যেমন `5d105784-b8fd-...`। কোন কাজটা বদলাতে বা মুছতে চাও, সার্ভার এটা দিয়েই বোঝে।

পরের ধাপে খরচ-আয় (Finance) বানাবো, সেটাও এই একই CRUD নকশায়। তাই এই লেসনটা ভালো করে বুঝলে পরেরটা অনেক সহজ হবে।

---

## ২. নতুন কোড চালিয়ে দেখো

1. VS Code-এর টার্মিনালে প্রজেক্ট ফোল্ডারে (`C:\dev\nbot-ai` বা যেখানে রেখেছো) চালাও:

   ```powershell
   git pull
   ```

   এটা GitHub থেকে নতুন কোড নামায়।

2. সার্ভার চালু থাকলে নিজে থেকেই নতুন কোড নিয়ে আবার চালু হবে (`--reload`-এর কারণে)। চালু না থাকলে:

   ```powershell
   cd backend
   .venv\Scripts\activate
   uvicorn app.main:app --reload
   ```

   **এবার `alembic upgrade head` লাগবে না। কেন?** কারণ `tasks` টেবিলটা ধাপ ২-এই বানানো হয়ে গেছে। এই ধাপে শুধু সেই টেবিল ব্যবহার করার কোড লিখেছি, টেবিলের গঠন বদলাইনি। Migration লাগে শুধু যখন টেবিল বা কলাম বদলায়।

3. আরেকটা টার্মিনালে:

   ```powershell
   cd mobile
   flutter run -d chrome
   ```

4. **Tasks** ট্যাবে যাও আর এগুলো করে দেখো:
   - **+** চেপে একটা কাজ যোগ করো। শিরোনাম খালি রেখে Save চাপলে কী হয়?
   - গুরুত্ব (কম/মাঝারি/বেশি) আর তারিখ দিয়ে কয়েকটা কাজ বানাও। একটার তারিখ গতকাল দাও। কী দেখায়?
   - একটা কাজে টিক দাও। সেটা কোথায় গেল? উপরের **শেষ** বোতামে চাপো।
   - একটা কাজে চাপ দিয়ে নাম বদলাও, তারপর আরেকটা মুছে ফেলো।
   - উপরে **বাংলা** চাপো। তারিখ আর লেখা বাংলায় দেখাচ্ছে কিনা দেখো।

5. **সার্ভারের টার্মিনালে চোখ রাখো।** প্রতিটা কাজের সাথে একটা লাইন আসবে, যেমন:

   ```
   "POST /api/v1/tasks HTTP/1.1" 201
   "PATCH /api/v1/tasks/5d10...  HTTP/1.1" 200
   "DELETE /api/v1/tasks/5d10... HTTP/1.1" 204
   ```

   অংশ ১-এর টেবিলের সাথে মিলিয়ে দেখো। `204` মানে "কাজ হয়েছে, ফেরত দেওয়ার কিছু নেই", কারণ মুছে ফেলার পর দেখানোর কিছু থাকে না।

6. **ব্রাউজারে API নিজে চালাও:** http://localhost:8000/docs খোলো। এবার `/api/v1/tasks` দেখতে পাবে। কিন্তু এগুলোর জন্য সাইন ইন লাগে। পাতার উপরে ডানে **Authorize** বোতাম আছে। কীভাবে টোকেন পাবে?
   - `POST /api/v1/auth/login` → Try it out → তোমার ইমেইল-পাসওয়ার্ড দিয়ে Execute।
   - উত্তর থেকে `access_token`-এর লম্বা লেখাটা (উদ্ধৃতিচিহ্ন বাদে) কপি করো।
   - **Authorize** চেপে পেস্ট করো।
   - এখন `GET /api/v1/tasks` চালাও। অ্যাপে যে কাজগুলো বানিয়েছো, সেগুলোই JSON আকারে দেখাবে।

---

## ৩. সার্ভারের কোড (backend)

এই ধাপে সার্ভারে তিনটা জিনিস যোগ হয়েছে:

| ফাইল | কী আছে |
| --- | --- |
| `backend/app/schemas.py` (নিচের অংশ) | `TaskCreate`, `TaskUpdate`, `TaskOut`: কী আসবে আর কী যাবে তার নিয়ম |
| `backend/app/routers/tasks.py` (নতুন) | ৪টা ঠিকানা: তালিকা, তৈরি, বদলানো, মোছা |
| `backend/tests/test_tasks.py` (নতুন) | ৮টা টেস্ট |

আর `main.py`-তে একটা লাইন যোগ হয়েছে, `app.include_router(tasks.router, ...)`, যাতে সার্ভার নতুন ঠিকানাগুলো চেনে।

### ৩.১ `schemas.py`: তিন রকম নিয়ম কেন?

```python
class TaskCreate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    priority: Priority = "medium"
    due_date: date | None = None
```

- **নতুন কাজ বানাতে** `title` লাগবেই (১ থেকে ২০০ অক্ষর)। `priority` না দিলে ধরে নেওয়া হবে `"medium"`। `due_date` না দিলে `None`, মানে তারিখ নেই।
- `Priority = Literal["low", "medium", "high"]` মানে এই তিনটার বাইরে কিছু পাঠালে (যেমন `"urgent"`) সার্ভার নিজেই `422` ফেরত দেবে। তোমাকে আলাদা করে `if` লিখতে হবে না।
- `strip_title` নামের ফাংশনটা শিরোনামের আগে-পরের ফাঁকা জায়গা কেটে দেয়। শুধু স্পেস দিয়ে বানানো শিরোনাম (`"   "`) আটকায়।

```python
class TaskUpdate(BaseModel):
    title: str | None = Field(default=None, ...)
    priority: Priority | None = None
    due_date: date | None = None
    is_done: bool | None = None
```

- **বদলানোর সময়** সব ঘর ঐচ্ছিক। শুধু টিক দিলে অ্যাপ পাঠায় `{"is_done": true}`, নাম বা তারিখ পাঠায় না। এটাই **PATCH**-এর মানে: যা বদলেছে শুধু সেটুকু পাঠাও।

```python
class TaskOut(BaseModel):
    id: uuid.UUID
    title: str
    ...
```

- **ফেরত পাঠানোর সময়** কী কী যাবে। `user_id` এখানে নেই, কারণ অ্যাপের ওটা জানার দরকার নেই। যা দরকার নেই, তা বাইরে পাঠাবো না।

### ৩.২ `routers/tasks.py`: সবচেয়ে জরুরি লাইন

```python
def _get_own_task(task_id: uuid.UUID, user: User, db: Session) -> Task:
    task = db.scalar(select(Task).where(Task.id == task_id, Task.user_id == user.id))
    if task is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Task not found")
    return task
```

এই ফাংশনটা নিরাপত্তার জন্য সবচেয়ে গুরুত্বপূর্ণ। খেয়াল করো, খোঁজার সময় **দুটো** শর্ত আছে:

- `Task.id == task_id`: এই নম্বরের কাজ
- `Task.user_id == user.id`: **এবং** যেটা এই সাইন-ইন করা মানুষের

দ্বিতীয় শর্তটা না থাকলে কী হতো? কেউ যদি কোনোভাবে তোমার একটা কাজের id জেনে যেত, সে নিজের অ্যাকাউন্ট থেকে তোমার কাজ মুছে দিতে পারতো। এই ধরনের ভুল আসল অ্যাপেও হয়, আর এটা খুব বিপজ্জনক নিরাপত্তা-ত্রুটি।

**অন্যের কাজ চাইলে "403 অনুমতি নেই" না দিয়ে "404 পাওয়া যায়নি" কেন?** কারণ 403 দিলে বোঝা যেত "এই id-তে একটা কাজ আছে, শুধু তোমার না"। 404 দিলে কিছুই ফাঁস হয় না।

তালিকার কোডেও একই নিয়ম: `select(Task).where(Task.user_id == user.id)`। প্রতিটা প্রশ্নে "শুধু আমার জিনিস" শর্তটা থাকতেই হবে।

```python
changes = body.model_dump(exclude_unset=True)
for field, value in changes.items():
    setattr(task, field, value)
```

- `exclude_unset=True` মানে অ্যাপ যে ঘরগুলো সত্যিই পাঠিয়েছে শুধু সেগুলো নাও।
- তারপর লুপ চালিয়ে প্রতিটা ঘর কাজের মধ্যে বসিয়ে দাও (`setattr(task, "is_done", True)` মানে `task.is_done = True`)।
- `db.commit()` মানে ডাটাবেসে স্থায়ীভাবে সেভ করো।

**সাজানোর নিয়ম** (`order_by`): তালিকায় আগে বাকি কাজ, তারপর যেগুলোর তারিখ আছে (আগের তারিখ আগে), তারপর গুরুত্ব (বেশি আগে), শেষে নতুনগুলো আগে। এই সাজানো সার্ভারেই হয়, তাই অ্যাপকে নিজে সাজাতে হয় না।

### ৩.৩ টেস্ট

`backend/tests/test_tasks.py` খুলে দেখো। প্রতিটা `def test_...` একটা ছোট গল্প:

- `test_users_cannot_see_or_change_each_others_tasks`: দুজন ইউজার বানায়। প্রথমজন একটা কাজ বানায়। দ্বিতীয়জন সেটা দেখতে, বদলাতে বা মুছতে পারে কিনা পরীক্ষা করে। এই টেস্ট থাকায় ভবিষ্যতে কেউ ভুল করে `user_id`-এর শর্ত মুছে দিলে টেস্ট সাথে সাথে লাল হয়ে যাবে।

চালাও (backend ফোল্ডারে, `.venv` চালু করে):

```powershell
pytest -q
```

`19 passed` দেখার কথা।

---

## ৪. অ্যাপের কোড (mobile)

নতুন আর বদলানো ফাইল:

| ফাইল | কী আছে |
| --- | --- |
| `lib/core/models.dart` | `Task` ক্লাস আর `Priority` (low/medium/high) |
| `lib/core/api_client.dart` | `listTasks`, `createTask`, `updateTask`, `deleteTask` |
| `lib/core/formatting.dart` (নতুন) | তারিখ সুন্দর করে লেখা ("আজ", "আগামীকাল", "৫ জানু"), বাংলা সংখ্যা |
| `lib/core/strings.dart` | Tasks-এর সব লেখা, দুই ভাষায় |
| `lib/screens/tasks/tasks_screen.dart` (নতুন) | Tasks ট্যাবের পুরো স্ক্রিন |
| `lib/screens/tasks/task_tile.dart` (নতুন) | একটা কাজের কার্ড |
| `lib/screens/tasks/task_form_sheet.dart` (নতুন) | নিচ থেকে ওঠা যোগ/এডিট ফর্ম |
| `test/tasks_test.dart`, `test/formatting_test.dart` (নতুন) | অ্যাপের টেস্ট |

### ৪.১ `Task.fromJson`: JSON থেকে Dart অবজেক্ট

সার্ভার পাঠায় JSON লেখা:

```json
{ "id": "5d10...", "title": "Buy rice", "priority": "high", "due_date": "2026-12-20", "is_done": false }
```

Dart-এ এটাকে একটা `Task` অবজেক্টে বদলাই, যাতে কোডে `task.title`, `task.isDone` লিখে সহজে ব্যবহার করা যায়:

```dart
factory Task.fromJson(Map<String, dynamic> json) => Task(
      id: json['id'] as String,
      title: json['title'] as String,
      priority: Priority.values.byName(json['priority'] as String),  // "high" → Priority.high
      dueDate: json['due_date'] == null ? null : DateTime.parse(json['due_date'] as String),
      isDone: json['is_done'] as bool,
    );
```

### ৪.২ `async` আর `await`: অপেক্ষা করা

সার্ভারে প্রশ্ন পাঠালে উত্তর আসতে কিছুটা সময় লাগে। সেই সময় অ্যাপ জমে থাকবে না, এটা নিশ্চিত করে `async`/`await`:

```dart
Future<void> _load() async {
  setState(() { _loading = true; _error = null; });
  try {
    final tasks = await widget.api.listTasks(done: _showDone);
    if (mounted) setState(() => _tasks = tasks);
  } on ApiException catch (e) {
    if (mounted) setState(() => _error = widget.strings.apiError(e));
  } finally {
    if (mounted) setState(() => _loading = false);
  }
}
```

লাইন ধরে ধরে:

1. `_loading = true` করে স্ক্রিনে ঘুরন্ত চিহ্ন দেখাও।
2. `await widget.api.listTasks(...)`: সার্ভারে প্রশ্ন পাঠাও আর উত্তরের **অপেক্ষা** করো। অপেক্ষার সময় অ্যাপের বাকি অংশ ঠিকঠাক চলে।
3. উত্তর এলে `_tasks`-এ রাখো। `setState` ডাকলে Flutter স্ক্রিনটা নতুন করে আঁকে।
4. ইন্টারনেট বা সার্ভারের সমস্যা হলে `catch` অংশ চলে আর এরর দেখায়।
5. `finally` যা-ই হোক শেষে চলে: ঘুরন্ত চিহ্ন বন্ধ করো।
6. `if (mounted)` মানে "স্ক্রিনটা এখনো আছে তো?" উত্তর আসার আগেই ইউজার অন্য জায়গায় চলে গেলে বন্ধ হয়ে যাওয়া স্ক্রিনে `setState` ডাকলে এরর হতো।

একটা স্ক্রিনের সাধারণত এই তিন অবস্থা থাকে, আর `_body()` ফাংশন সেই অনুযায়ী আলাদা জিনিস দেখায়:

| অবস্থা | কী দেখায় |
| --- | --- |
| লোড হচ্ছে | ঘুরন্ত চিহ্ন |
| এরর | এরর লেখা আর "আবার চেষ্টা করুন" বোতাম |
| খালি তালিকা | "কোনো কাজ বাকি নেই। + চেপে কাজ যোগ করুন।" |
| তালিকা আছে | কাজের কার্ডগুলো |

### ৪.৩ ফর্ম থেকে উত্তর ফেরত পাওয়া

```dart
final result = await showTaskForm(context, strings: widget.strings);
if (result == null) return; // closed without saving
```

`showModalBottomSheet` নিচ থেকে একটা শিট খোলে আর সেটা বন্ধ হওয়া পর্যন্ত **অপেক্ষা** করে। ফর্মে Save চাপলে `Navigator.of(context).pop(TaskFormResult(...))` দিয়ে তথ্যটা ফেরত পাঠায়। বাইরে চাপ দিয়ে বন্ধ করলে ফেরত আসে `null`। তাই `null` হলে কিছু করি না।

### ৪.৪ টিক দিলে তাৎক্ষণিক সাড়া

```dart
Future<void> _toggleDone(Task task) async {
  setState(() => _tasks = _tasks.where((t) => t.id != task.id).toList());
  await _change(() => widget.api.updateTask(task.id, isDone: !task.isDone));
}
```

সার্ভারের উত্তরের অপেক্ষা না করেই কাজটা তালিকা থেকে সরিয়ে দিই, যাতে ইউজারের মনে হয় সাথে সাথে হয়ে গেছে। তারপর সার্ভারকে জানাই আর তালিকা আবার লোড করি। সার্ভারে সমস্যা হলে আবার লোড করায় কাজটা ফেরত চলে আসে আর এরর দেখায়।

### ৪.৫ তারিখ বাংলায়

`formatting.dart`-এর `toBengaliDigits("18")` ফেরত দেয় `"১৮"`। আর `friendlyDate` আজ/আগামীকাল/গতকাল চেনে, বাকিগুলো দেখায় "১৮ ডিসে"-এর মতো। সার্ভারে পাঠানোর সময় সবসময় `2026-12-18` ফরম্যাট (`isoDate`), কারণ সার্ভার এটাই বোঝে। দেখানো আর পাঠানো আলাদা জিনিস।

---

## ৫. তোমার কাজ: Home-এ "আজকের কাজ" কার্ড

এবার তুমি নিজে কোড লিখবে। লক্ষ্য: Home ট্যাবে সার্ভার-স্ট্যাটাসের নিচে একটা কার্ড, যেখানে আজকের আর আগের যে কাজগুলো এখনো বাকি, সেগুলো (সর্বোচ্চ ৫টা) দেখাবে।

**নিয়ম:** কপি-পেস্ট না করে নিজে টাইপ করো। টাইপ করার সময়ই বেশি শেখা হয়। প্রতিটা ধাপের পর সেভ করো (`Ctrl + S`) আর টার্মিনালে `r` চেপে দেখো কোনো এরর আসছে কিনা।

### ধাপ ক: নতুন দুটো লেখা যোগ করো

`mobile/lib/core/strings.dart` খোলো। `// Placeholders for later steps` লেখা লাইনটা খুঁজে বের করো (`Ctrl + F`)। **তার ঠিক উপরে** এই দুই লাইন লেখো:

```dart
  String get todayTasks => _t("Today's tasks", 'আজকের কাজ');
  String get nothingToday => _t('Nothing due today', 'আজ কোনো কাজ নেই');
```

**কেন:** স্ক্রিনে সরাসরি লেখা না বসিয়ে সব লেখা এক জায়গায় রাখি, যাতে দুই ভাষাই ঠিক থাকে।

### ধাপ খ: Home-কে `Task` চেনাও

`mobile/lib/screens/home_screen.dart` খোলো। একদম উপরে `import` লাইনগুলোর মধ্যে, `import '../core/api_client.dart';`-এর নিচে লেখো:

```dart
import '../core/models.dart';
```

**কেন:** `Task` ক্লাসটা `models.dart`-এ আছে। import না করলে Dart এই ফাইলে `Task` চিনবে না।

### ধাপ গ: কাজের তালিকা রাখার জায়গা

একই ফাইলে `ServerStatus _status = ServerStatus.checking;` লাইনটা খুঁজে বের করো। তার নিচে লেখো:

```dart
  List<Task> _todayTasks = [];
```

**কেন:** এটা Home-এর **state**: এখানে আজকের কাজগুলো রাখা থাকবে। শুরুতে খালি তালিকা `[]`।

### ধাপ ঘ: সার্ভার থেকে কাজ আনার ফাংশন

`@override` আর `Widget build(` লেখা লাইন দুটো খুঁজে বের করো। **তাদের ঠিক উপরে** এই পুরো ফাংশনটা লেখো:

```dart
  Future<void> _loadTodayTasks() async {
    try {
      final openTasks = await widget.api.listTasks(done: false);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final dueNow = openTasks
          .where((task) => task.dueDate != null && !task.dueDate!.isAfter(today))
          .toList();
      if (mounted) setState(() => _todayTasks = dueNow);
    } on ApiException {
      // If this fails, Home still works; the Tasks tab shows the error.
    }
  }
```

লাইন ধরে মানে:

- `listTasks(done: false)`: সার্ভার থেকে সব **বাকি** কাজ আনো।
- `DateTime(now.year, now.month, now.day)`: আজকের তারিখ, সময় বাদ দিয়ে (রাত ১২টা)। কাজের তারিখেও সময় নেই, তাই দুটো মেলানো যায়।
- `.where(...)`: তালিকা ছেঁকে শুধু সেই কাজগুলো রাখো, যেগুলোর তারিখ আছে **এবং** তারিখটা আজকের পরে না (মানে আজ বা আগের)।
- `!` চিহ্ন দুই জায়গায় দুই মানে: `task.dueDate!` মানে "আমি জানি এটা null না" (আগের শর্তে দেখে নিয়েছি)। আর `!task.dueDate!.isAfter(today)`-এর শুরুর `!` মানে "না", অর্থাৎ "আজকের পরে না"।
- `setState`: পাওয়া তালিকা রাখো আর স্ক্রিন নতুন করে আঁকো।

### ধাপ ঙ: স্ক্রিন খোলার সময় ফাংশনটা ডাকো

`initState()` খুঁজে বের করো। ভেতরে `_check();` লাইনের নিচে লেখো:

```dart
    _loadTodayTasks();
```

**কেন:** `initState` চলে স্ক্রিন প্রথমবার তৈরি হওয়ার সময়, ঠিক একবার। শুরুতেই যা লোড করতে হবে, এখানে ডাকি।

### ধাপ চ: কার্ডটা আঁকো

`build` ফাংশনের ভেতরে `TextButton(onPressed: _check, child: Text(s.retry)),` লাইনটা খুঁজে বের করো। তার নিচে কয়েকটা বন্ধনী আছে:

```dart
              ],
            ),
          ),
        ),
```

এই শেষ `),`-এর পরে, আর `],`-এর আগে (যেটা `ListView`-এর `children` শেষ করে), নতুন কার্ডটা লেখো:

```dart
        const SizedBox(height: Gap.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.todayTasks, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: Gap.sm),
                if (_todayTasks.isEmpty)
                  Text(s.nothingToday)
                else
                  for (final task in _todayTasks.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                      child: Text('• ${task.title}'),
                    ),
              ],
            ),
          ),
        ),
```

- `SizedBox(height: Gap.md)`: উপরের কার্ড আর এই কার্ডের মাঝে ফাঁকা জায়গা।
- `Column`: ভেতরের জিনিসগুলো উপর থেকে নিচে সাজায়।
- `if ... else` আর `for` সরাসরি তালিকার ভেতরে: খালি হলে একটা লেখা, না হলে প্রতিটা কাজের জন্য একটা লাইন।
- `.take(5)`: সর্বোচ্চ ৫টা।
- `'• ${task.title}'`: `${...}` দিয়ে লেখার ভেতরে কোনো মান বসানো হয়।

**বন্ধনী নিয়ে সাবধান!** Flutter কোডে বন্ধনী `( )` আর `[ ]` অনেক। একটা কম-বেশি হলেই লাল দাগ আসবে। VS Code-এ একটা বন্ধনীর পাশে কার্সর রাখলে তার জোড়াটা হাইলাইট হয়। ফাইলের যেকোনো জায়গায় ডান-ক্লিক করে **Format Document** (`Shift + Alt + F`) চাপলে কোড সুন্দর করে সাজিয়ে দেয়, আর ভুল থাকলে বুঝতে সুবিধা হয়।

### ধাপ ছ: পরীক্ষা করো

1. টার্মিনালে `R` (বড় হাতের) চাপো। এটা পুরো অ্যাপ নতুন করে চালায়, কারণ `initState` বদলেছে, আর `r` (hot reload) এটা আবার চালায় না।
2. Home-এ "আজকের কাজ" কার্ড দেখা উচিত।
3. Tasks-এ গিয়ে আজকের তারিখ দিয়ে একটা কাজ বানাও। Home-এ ফিরে যাও। কাজটা কি দেখা যাচ্ছে?
   - **দেখা যাচ্ছে না, তাই না?** কারণ Home-এর `initState` শুধু অ্যাপ খোলার সময় একবার চলেছে। `R` চাপলে দেখা যাবে। এটা ঠিক করা তোমার বোনাস চ্যালেঞ্জ ১।
4. টেস্ট চালাও:

   ```powershell
   cd mobile
   flutter analyze
   flutter test
   ```

   সব পাস করা উচিত।

### ধাপ জ: নিজের কাজ GitHub-এ পাঠাও (প্রথম commit!)

প্রথমবার Git-কে তোমার নাম জানাতে হবে (একবারই):

```powershell
git config --global user.name "Naeem"
git config --global user.email "তোমার-github-ইমেইল"
```

তারপর প্রজেক্ট ফোল্ডারে:

```powershell
git status
git add mobile/lib
git commit -m "Show today's tasks on Home"
git push
```

- `git status`: কোন ফাইল বদলেছে দেখায় (লাল রঙে)।
- `git add`: কোন পরিবর্তনগুলো সেভ পয়েন্টে রাখবে তা বেছে নেওয়া।
- `git commit -m "..."`: সেভ পয়েন্ট বানানো। বার্তায় লিখবে কী করেছো।
- `git push`: GitHub-এ পাঠানো। তারপর GitHub-এ রিপোজিটরির **Actions** ট্যাবে দেখো, টেস্টগুলো সবুজ ✓ হলো কিনা।

push হয়ে গেলে আমাকে জানাও, আমি তোমার কোড দেখে মতামত দেবো।

---

## ৬. বোনাস চ্যালেঞ্জ (ইচ্ছা হলে)

1. **Home তাজা রাখো:** Home-এর `ListView`-কে `RefreshIndicator` দিয়ে মুড়ে দাও, যাতে নিচে টানলে (pull to refresh) `_loadTodayTasks` আবার চলে। সূত্র: `tasks_screen.dart`-এ এটা কীভাবে করা আছে দেখো।
2. **সংখ্যা দেখাও:** "আজকের কাজ" লেখার পাশে কয়টা কাজ আছে দেখাও, যেমন "আজকের কাজ (৩)"। বাংলায় সংখ্যা দেখাতে `toBengaliDigits` ব্যবহার করো (`formatting.dart`)।
3. **সার্ভারে একটা টেস্ট লেখো:** `backend/tests/test_tasks.py`-তে একটা নতুন টেস্ট লেখো যেটা পরীক্ষা করে: ঠিক ২০০ অক্ষরের শিরোনাম চলে (`201`), কিন্তু ২০১ অক্ষর চলে না (`422`)। সূত্র: `"x" * 200` লিখলে ২০০টা x হয়।

---

## ৭. নিজেকে যাচাই করো

উত্তরগুলো নিজের ভাষায় লিখে আমাকে পাঠাতে পারো। ভুল হলে সমস্যা নেই, ভুল থেকেই শেখা হয়।

1. কাজে টিক দিলে অ্যাপ সার্ভারে কোন HTTP পদ্ধতি আর কী JSON পাঠায়?
2. অন্য কারো কাজ মুছতে চাইলে সার্ভার কোন status code দেয়, আর কেন সেটাই?
3. এই ধাপে `alembic upgrade head` চালাতে হলো না কেন?
4. `await` না লিখলে `listTasks` থেকে কী পেতে?
5. `initState` আর `build`-এর পার্থক্য কী? কোনটা বেশি বার চলে?
