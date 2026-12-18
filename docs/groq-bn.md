# Groq: দ্রুত আর ফ্রি AI

Groq একটা কোম্পানি, যারা খুব দ্রুত AI চালায়। সাধারণত ১-২ সেকেন্ডে উত্তর আসে। ফ্রি ব্যবহার করা যায়, কোনো card লাগে না।

## কীভাবে কাজ করে

- `AI_PROVIDER=auto` থাকলে server আগে **Groq** ব্যবহার করে।
- Groq ব্যস্ত থাকলে বা ফ্রি limit শেষ হলে server নিজে থেকেই **Gemini**-কে জিজ্ঞেস করে (backup)। এর জন্য `GEMINI_API_KEY` থাকতে হবে।
- "add 50 taka cng"-এর মতো সহজ খরচ কোনো AI ছাড়াই server নিজে বোঝে।
- AI কিছুই নিজে সেভ করে না। আপনি **সেভ** চাপলে তবেই সেভ হয়।

## ধাপ ১: ফ্রি key নেওয়া

1. https://console.groq.com এ যান, Google account দিয়ে Sign in করুন।
2. বাম পাশে **API Keys** → **Create API Key**।
3. নাম দিন (যেমন `nbot`), তারপর **Submit**।
4. যে key দেখাবে (শুরুতে `gsk_`), সেটা **Copy** করুন। এটা একবারই দেখায়।

⚠️ Key কাউকে দেবেন না, chat-এ বা GitHub-এ লিখবেন না। শুধু Render-এ বসাবেন।

## ধাপ ২: Render-এ বসানো

1. https://dashboard.render.com → `nbot-ai-api` → **Environment**।
2. **Add Environment Variable**: Key `GROQ_API_KEY`, Value = copy করা key।
3. `AI_PROVIDER` আগে থেকে থাকলে তার Value বদলে `auto` করুন (না থাকলে নতুন যোগ করুন)।
4. **Save Changes**। Render নিজে আবার deploy করবে, **Live** হওয়া পর্যন্ত অপেক্ষা করুন।

## সমস্যা হলে

| App-এ লেখা | মানে |
|---|---|
| `The GROQ_API_KEY is not valid.` | Key ভুল বা মুছে ফেলা হয়েছে। নতুন key বানিয়ে বসান। |
| `Free AI limit reached` | Groq আর Gemini দুটোরই limit শেষ। একটু পরে চেষ্টা করুন। |
| `The AI model ... was not found. Check GROQ_MODEL.` | `GROQ_MODEL`-এর নাম ভুল। `openai/gpt-oss-120b` দিন। |

Render-এর **Logs**-এ প্রতিটা উত্তরে কত সময় লেগেছে লেখা থাকে, যেমন `Groq answered in 0.9s`।

Free plan-এ Groq আপনার লেখা নিয়ে কী করে, সেটা তাদের নিয়ম অনুযায়ী: https://groq.com/privacy-policy
