# সার্ভার ইন্টারনেটে তোলা: Render + Neon (বাংলা গাইড)

এখন পর্যন্ত সার্ভার চলত তোমার PC-তে। PC বন্ধ থাকলে বা বাসার Wi-Fi-র বাইরে গেলে অ্যাপ কাজ করত না।
এই গাইডে সার্ভারটা ইন্টারনেটে তুলবো, দুটো ফ্রি সার্ভিস দিয়ে:

| সার্ভিস | কী রাখে | তুলনা |
| --- | --- | --- |
| **Neon** (neon.com) | ডাটাবেস (PostgreSQL) | তোমার PC-র PostgreSQL-এর বদলে |
| **Render** (render.com) | আমাদের FastAPI সার্ভার | তোমার PC-তে `uvicorn` চালানোর বদলে |

এরপর অ্যাপ কথা বলবে `https://...onrender.com` ঠিকানায়, যেটা এনক্রিপ্টেড (https) আর সব জায়গা থেকে কাজ করে।

> ⚠️ **ফ্রি প্ল্যানের একটা সীমাবদ্ধতা:** Render-এর ফ্রি সার্ভার ১৫ মিনিট কেউ ব্যবহার না করলে ঘুমিয়ে পড়ে। পরের বার অ্যাপ খুললে জেগে উঠতে প্রায় **এক মিনিট** লাগে। তাই প্রথমবার "সার্ভারে সংযোগ হচ্ছে…" একটু বেশিক্ষণ দেখাবে। এটা স্বাভাবিক, অ্যাপ ততক্ষণ অপেক্ষা করে।
> Neon-এর ফ্রি ডাটাবেসও অলস থাকলে ঘুমায়, কিন্তু সেটা জাগে কয়েক সেকেন্ডে।

কোডের দিকের সব প্রস্তুতি আমি করে রেখেছি (`render.yaml` ফাইল)। তোমাকে শুধু অ্যাকাউন্ট খুলে কয়েকটা বোতাম চাপতে হবে।

---

## ধাপ ১: Neon-এ ডাটাবেস বানাও

1. https://neon.com খোলো → **Sign up**। সবচেয়ে সহজ: **Continue with GitHub** (তোমার GitHub অ্যাকাউন্ট দিয়ে)।
2. নতুন প্রজেক্ট বানাতে বলবে:
   - **Project name:** `nbot-ai`
   - **Postgres version:** যেটা দেওয়া আছে সেটাই রাখো
   - **Region:** **AWS Asia Pacific (Singapore)** বেছে নাও (বাংলাদেশের সবচেয়ে কাছে, আর Render-ও Singapore-এ থাকবে)
   - **Create project** চাপো।
3. প্রজেক্ট খুললে উপরে **Connect** বোতাম চাপো। একটা বাক্স আসবে।
4. বাক্সে **Connection pooling** সুইচটা **বন্ধ (off)** করো। (আমাদের সার্ভার নিজেই কানেকশন সামলায়, আর ডাটাবেস টেবিল বানানোর টুল alembic সরাসরি কানেকশনে ভালো চলে।)
5. নিচে একটা লম্বা লেখা দেখাবে, দেখতে এমন:
   ```
   postgresql://neondb_owner:xxxxxxxx@ep-something-123456.ap-southeast-1.aws.neon.tech/neondb?sslmode=require&channel_binding=require
   ```
   এটাকে বলে **connection string**। এর ভেতরে ডাটাবেসের পাসওয়ার্ড আছে, তাই এটা **গোপন**। **Copy** চাপো, আর আপাতত Notepad-এ রেখে দাও (কোথাও শেয়ার করবে না, GitHub-এ রাখবে না)।

> `sslmode=require` মানে ডাটাবেসের সাথে কথা এনক্রিপ্টেড হবে। আমাদের সার্ভার এই লেখাটা যেমন আছে তেমনই বুঝে নেয়, কিছু বদলাতে হবে না।

---

## ধাপ ২: Render-এ সার্ভার চালু করো

1. https://render.com খোলো → **Get Started** → **GitHub** দিয়ে সাইন আপ করো।
2. Render তোমার GitHub রিপো দেখার অনুমতি চাইবে। **Only select repositories** বেছে **majednaeem/nbot-ai** দাও → **Install / Authorize**।
3. Render ড্যাশবোর্ডে উপরে **New +** → **Blueprint** চাপো।
4. রিপোর তালিকা থেকে **nbot-ai** বেছে **Connect** চাপো।
5. Render রিপোর `render.yaml` ফাইল পড়ে দেখাবে সে একটা সার্ভিস বানাবে: **nbot-ai-api** (Free, Singapore)।
   - **Blueprint Name:** `nbot-ai` লেখো।
6. দুটো ঘর ভরতে বলবে:
   - **DATABASE_URL:** ধাপ ১-এ কপি করা Neon-এর connection string পেস্ট করো।
   - **GEMINI_API_KEY:** ফ্রি Gemini key (`AIza...`)। কীভাবে পাবে: [ফ্রিতে AI গাইড](free-ai-gemini-bn.md)। এখনো না থাকলে **খালি রাখো**: AI বাদে বাকি সব চলবে, পরে যোগ করা যাবে (নিচে ধাপ ৫)।
   - `JWT_SECRET` Render নিজেই একটা লম্বা গোপন লেখা বানিয়ে দেবে, তোমার কিছু করতে হবে না।
7. **Apply** (বা **Deploy Blueprint**) চাপো।

এখন Render:
- তোমার কোড নামাবে, `pip install` চালাবে (৩–৫ মিনিট),
- `alembic upgrade head` চালিয়ে Neon-এ সব টেবিল আর ১৫টা ক্যাটাগরি বানাবে,
- তারপর সার্ভার চালু করবে।

**nbot-ai-api** সার্ভিসে ঢুকে **Logs** ট্যাবে সব দেখতে পাবে। শেষে সবুজ **Live** লেখা এলে কাজ শেষ।

---

## ধাপ ৩: সার্ভার ঠিক চলছে কিনা দেখো

সার্ভিসের পেজে উপরে বাম দিকে তোমার সার্ভারের ঠিকানা আছে, এমন:
```
https://nbot-ai-api.onrender.com
```
(নামটা আগে কেউ নিয়ে থাকলে শেষে কিছু অক্ষর যোগ হতে পারে, যেমন `nbot-ai-api-x1y2.onrender.com`।)

ব্রাউজারে খোলো: `https://তোমার-ঠিকানা.onrender.com/api/v1/health`
দেখা উচিত:
```json
{"status":"ok","database":"ok","version":"1.0.0","env":"production"}
```
`"database":"ok"` মানে Render আর Neon একে অপরের সাথে কথা বলছে। 🎉

**ঠিকানাটা আমাকে পাঠাও।** আমি সেটাকে অ্যাপের ডিফল্ট সার্ভার বানিয়ে নতুন APK তৈরি করে দেবো, তখন আর কাউকে IP লিখতে হবে না।

---

## ধাপ ৪: Chrome-এ টেস্ট (APK ইনস্টলের আগে)

PC-তে, `mobile` ফোল্ডারে:
```powershell
flutter run -d chrome --dart-define=API_BASE_URL=https://তোমার-ঠিকানা.onrender.com
```
Chrome খুললে **F12** চাপো → উপরে ফোন আকৃতির আইকন (**Toggle device toolbar**, বা Ctrl+Shift+M) → উপরে একটা ফোন বেছে নাও (যেমন Pixel 7)। এখন অ্যাপটা ফোনের মাপে দেখাবে।

(`render.yaml`-এ `CORS_ORIGIN_REGEX_EXTRA` রাখা আছে, যাতে তোমার PC-র Chrome থেকে অনলাইন সার্ভারে কথা বলা যায়।)

---

## ধাপ ৫: পরে কিছু বদলাতে চাইলে

- **API key যোগ/বদল:** Render → nbot-ai-api → **Environment** → `GEMINI_API_KEY`-এর পাশে Edit → নতুন key → **Save Changes**। Render নিজেই সার্ভার রিস্টার্ট করবে।
- **কোড বদলালে:** `main`-এ push করলেই Render নিজে নতুন সংস্করণ চালু করে (auto-deploy)। নতুন ডাটাবেস টেবিল থাকলে সেটাও নিজে বানায় (start command-এ `alembic upgrade head` আছে)।
- **সমস্যা হলে:** প্রথমে Render-এর **Logs** দেখো। লাল লেখায় সাধারণত কারণ লেখা থাকে। কপি করে আমাকে পাঠাও। (পাঠানোর আগে দেখে নিও লগে কোনো পাসওয়ার্ড বা key নেই।)

### সাধারণ সমস্যা

| কী দেখছো | মানে / কী করবে |
| --- | --- |
| health-এ `"database":"unreachable"` | DATABASE_URL ভুল। Neon থেকে আবার কপি করে Render → Environment-এ বসাও। |
| Logs-এ `password authentication failed` | connection string-এর পাসওয়ার্ড অংশ কাটা পড়েছে। পুরোটা আবার কপি করো। |
| প্রথমবার খুলতে ১ মিনিট লাগে | ফ্রি সার্ভার ঘুম থেকে জাগছে। স্বাভাবিক। |
| Logs-এ `Set JWT_SECRET...` | `JWT_SECRET` নেই। Environment-এ যোগ করো (যেকোনো লম্বা এলোমেলো লেখা)। |

---

## নিরাপত্তা মনে রাখো

- Neon-এর connection string, `JWT_SECRET`, আর `GEMINI_API_KEY` **শুধু Render-এর Environment-এ** থাকবে। কোডে, GitHub-এ, চ্যাটে কোথাও না।
- রিপো public হলেও সমস্যা নেই, কারণ কোডে কোনো গোপন জিনিস নেই; সব আছে Render-এর ভেতরে।
