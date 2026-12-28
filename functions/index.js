const { onRequest } = require("firebase-functions/v2/https");
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getDatabase } = require("firebase-admin/database");

const databaseURL = "https://ai-chatbot-ask-ai-bot-default-rtdb.firebaseio.com";
initializeApp({ databaseURL });

const coinPrompt = `You identify coins from photographs and verify their details using web search.
First inspect the coin itself in the supplied image(s), ignoring app chrome, labels, hands, and background. Read all visible text, numerals, dates, symbols, portraits, and mint marks. Recognize scripts and date systems where possible; do not assume a country from one clue alone.
Then search for the likely coin using its visible inscription, denomination, design, and date. Compare the search result images/descriptions and prefer official mint or central-bank references; established numismatic catalogs can supplement them. Do not treat a loosely similar coin as a match.
Return every field in the required JSON schema. Put Unknown in fields that cannot be confidently identified or verified; do not make up weights, diameters, metal, issue dates, circulation status, mint marks, or collector prices. The value field means the coin's face value and currency only, never a market valuation. For obverse and reverse, describe only features visible in the supplied sides. Keep about concise and factual. Set confidence from 0 to 1 based on how clearly the coin is visible and how well the identity is corroborated. Include only source URLs actually consulted during the search.`;

const coinSchema = {
  type: "object",
  additionalProperties: false,
  required: ["country", "denomination", "year", "issued", "inCirculation", "metal", "composition", "weight", "diameter", "shape", "edge", "value", "mint", "obverse", "reverse", "about", "confidence", "sources"],
  properties: {
    country: { type: "string" }, denomination: { type: "string" }, year: { type: "string" },
    issued: { type: "string" }, inCirculation: { type: "string" }, metal: { type: "string" },
    composition: { type: "string" }, weight: { type: "string" }, diameter: { type: "string" },
    shape: { type: "string" }, edge: { type: "string" }, value: { type: "string" },
    mint: { type: "string" }, obverse: { type: "string" }, reverse: { type: "string" },
    about: { type: "string" }, confidence: { type: "number", minimum: 0, maximum: 1 },
    sources: { type: "array", items: { type: "string" } }
  }
};

const chatModels = {
  "gpt-6-luna": { maxTokens: 800 },
  "gpt-6.1-terra": { maxTokens: 1200 },
  "gpt-6.1-sol": { maxTokens: 1200 },
  "gpt-6.2-sol": { maxTokens: 1200 },
  "gpt-6-astra": { maxTokens: 1200 },
  "gpt-6.2-astra": { maxTokens: 1200 },
  "gpt-6.3-astra": { maxTokens: 1200 }
};
const maxChatRequestsPerUserPerDay = 25;
const maxChatRequestsPerUserPerHour = 8;
const maxChatRequestsPerProjectPerDay = 100;

function karachiDayKey(date) {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Karachi", year: "numeric", month: "2-digit", day: "2-digit"
  }).format(date);
}

function karachiHourKey(date) {
  return new Intl.DateTimeFormat("en-GB", {
    timeZone: "Asia/Karachi", hour: "2-digit", hourCycle: "h23"
  }).format(date);
}

function validImage(value) {
  return typeof value === "string" && value.length > 0 && value.length <= 2_800_000 &&
    /^[A-Za-z0-9+/]+={0,2}$/.test(value);
}

function chatMessages(body) {
  const messages = body.messages;
  if (!Array.isArray(messages) || messages.length < 1 || messages.length > 41) return null;
  if (!messages.every((item) => item && ["system", "user", "assistant"].includes(item.role) &&
      typeof item.content === "string" && item.content.length <= 12_000)) return null;
  if (!messages.some((item) => item.role === "user")) return null;
  if (messages.reduce((sum, item) => sum + item.content.length, 0) > 24_000) return null;
  return messages.map(({ role, content }) => ({ role, content }));
}

function coinMessages(body) {
  if (!validImage(body.front) || (body.back !== undefined && !validImage(body.back))) return null;
  const content = [
    { type: "text", text: coinPrompt },
    { type: "image_url", image_url: { url: `data:image/jpeg;base64,${body.front}`, detail: "high" } }
  ];
  if (body.back) {
    content.push({ type: "image_url", image_url: { url: `data:image/jpeg;base64,${body.back}`, detail: "high" } });
  }
  return [
    { role: "system", content: "You are a world coin expert. Answer only with JSON." },
    { role: "user", content }
  ];
}

async function checkHourlyLimit(uid, operation) {
  const limits = { coin: 30, imageGenerate: 3, imageEdit: 3, transcribe: 10, speech: 10 };
  const limit = limits[operation];
  if (!limit) return { allowed: true };

  const now = Date.now();
  const ref = getDatabase().ref(`aiProxyLimits/${uid}/${operation}`);
  const transaction = await ref.transaction((current) => {
    if (!current || typeof current.resetAt !== "number" || current.resetAt <= now) {
      return { count: 1, resetAt: now + 60 * 60 * 1000 };
    }
    if (current.count >= limit) return;
    return { count: current.count + 1, resetAt: current.resetAt };
  });
  if (transaction.committed) return { allowed: true };
  const resetAt = transaction.snapshot.val()?.resetAt || now + 60_000;
  return { allowed: false, retryAfter: Math.max(1, Math.ceil((resetAt - now) / 1000)) };
}

async function reserveChatLimits(uid) {
  const now = new Date();
  const dayKey = karachiDayKey(now);
  const hourKey = `${dayKey}-${karachiHourKey(now)}`;
  const userRef = getDatabase().ref(`aiProxyLimits/${uid}/chat`);
  const userTransaction = await userRef.transaction((current) => {
    const dayCount = current?.dayKey === dayKey ? current.dayCount || 0 : 0;
    const hourCount = current?.hourKey === hourKey ? current.hourCount || 0 : 0;
    if (dayCount >= maxChatRequestsPerUserPerDay || hourCount >= maxChatRequestsPerUserPerHour) return;
    return { dayKey, dayCount: dayCount + 1, hourKey, hourCount: hourCount + 1 };
  });
  if (!userTransaction.committed) {
    const current = userTransaction.snapshot.val() || {};
    const dailyLimit = current.dayKey === dayKey && current.dayCount >= maxChatRequestsPerUserPerDay;
    return {
      allowed: false,
      message: dailyLimit
        ? "You've reached the maximum of 25 AI requests for today. Your limit resets at midnight Pakistan time."
        : "You've reached the hourly AI request limit. Please wait and try again."
    };
  }

  const projectRef = getDatabase().ref("aiProxyLimits/_project/chat");
  const projectTransaction = await projectRef.transaction((current) => {
    const count = current?.dayKey === dayKey ? current.dayCount || 0 : 0;
    if (count >= maxChatRequestsPerProjectPerDay) return;
    return { dayKey, dayCount: count + 1 };
  });
  return projectTransaction.committed
    ? { allowed: true, dailyUsed: userTransaction.snapshot.val().dayCount, dailyLimit: maxChatRequestsPerUserPerDay }
    : { allowed: false, message: "The app's daily AI capacity has been reached. Please try again tomorrow." };
}

exports.aiProxy = onRequest({ region: "us-central1", maxInstances: 3, timeoutSeconds: 180 }, async (req, res) => {
  if (req.method !== "POST") return res.status(405).json({ error: "POST required." });

  const match = /^Bearer (.+)$/.exec(req.get("authorization") || "");
  if (!match) return res.status(401).json({ error: "Sign in to Firebase before using AI tools." });
  let user;
  try {
    user = await getAuth().verifyIdToken(match[1]);
  } catch {
    return res.status(401).json({ error: "Firebase session expired. Please try again." });
  }

  const body = req.body;
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return res.status(400).json({ error: "Invalid request." });
  }
  if (!["status", "models", "chat", "coin", "imageGenerate", "imageEdit", "transcribe", "speech"].includes(body.operation)) {
    return res.status(400).json({ error: "Unknown AI operation." });
  }

  let messages;
  let maxTokens;
  let model;
  let chatUsage;
  if (body.operation === "chat") {
    messages = chatMessages(body);
    model = typeof body.model === "string" ? body.model : "gpt-6-luna";
    if (!messages) return res.status(400).json({ error: "Chat request is too large or invalid. Keep the conversation under 24,000 characters." });
    if (!Object.hasOwn(chatModels, model)) return res.status(400).json({ error: "Choose one of the available chat models." });
    maxTokens = Number.isInteger(body.maxTokens)
      ? Math.min(chatModels[model].maxTokens, Math.max(1, body.maxTokens))
      : chatModels[model].maxTokens;
  } else if (body.operation === "coin") {
    messages = coinMessages(body);
    maxTokens = 1000;
    if (!messages) return res.status(400).json({ error: "Coin photo is missing or too large." });
  }

  if (body.operation === "chat") {
    try {
      chatUsage = await reserveChatLimits(user.uid);
      if (!chatUsage.allowed) return res.status(429).json({ error: chatUsage.message });
    } catch {
      return res.status(503).json({ error: "Could not validate the chat usage limit. Please try again." });
    }
  } else if (body.operation !== "status") {
    try {
      const limit = await checkHourlyLimit(user.uid, body.operation);
      if (!limit.allowed) {
        res.set("Retry-After", String(limit.retryAfter));
        return res.status(429).json({ error: "Hourly AI request limit reached. Please try again later." });
      }
    } catch {
      return res.status(503).json({ error: "Could not validate the AI request limit. Please try again." });
    }
  }

  try {
    // Admin SDK reads the existing key even while client reads remain denied by database rules.
    const stored = (await getDatabase().ref("AIChat bot").get()).val();
    const key = typeof stored === "string" ? stored :
      stored && typeof stored === "object" ? Object.values(stored).find(
        (value) => typeof value === "string" && value.startsWith("sk-")
      ) : undefined;
    if (typeof key !== "string" || !key.startsWith("sk-")) {
      return res.status(503).json({ error: "The OpenAI key is missing from Firebase AIChat bot." });
    }
    if (body.operation === "status") {
      for (const modelID of ["gpt-6-luna", "gpt-6.1-terra"]) {
        const upstream = await fetch(`https://api.openai.com/v1/models/${modelID}`, {
          headers: { "Authorization": `Bearer ${key}` },
          signal: AbortSignal.timeout(15_000)
        });
        if (!upstream.ok) {
          const result = await upstream.json().catch(() => ({}));
          return res.status(503).json({ error: result.error?.message || `OpenAI account cannot access ${modelID}.` });
        }
      }
      return res.json({ ready: true });
    }
    if (body.operation === "models") {
      const upstream = await fetch("https://api.openai.com/v1/models", {
        headers: { "Authorization": `Bearer ${key}` },
        signal: AbortSignal.timeout(15_000)
      });
      const result = await upstream.json().catch(() => ({}));
      if (!upstream.ok) {
        return res.status(503).json({ error: result.error?.message || "Could not load available chat models." });
      }
      const ownedIDs = new Set((result.data || []).map((item) => item.id));
      return res.json({ models: Object.keys(chatModels).filter((id) => ownedIDs.has(id)) });
    }

    if (["imageGenerate", "imageEdit", "transcribe", "speech"].includes(body.operation)) {
      let upstream;
      if (body.operation === "imageGenerate") {
        if (typeof body.prompt !== "string" || !body.prompt.trim() || body.prompt.length > 1000)
          return res.status(400).json({ error: "Enter a description under 1,000 characters." });
        upstream = await fetch("https://api.openai.com/v1/images/generations", {
          method: "POST", headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
          body: JSON.stringify({ model: "gpt-image-2", prompt: body.prompt, size: "1024x1024", quality: "low", n: 1 }),
          signal: AbortSignal.timeout(150_000)
        });
      } else if (body.operation === "imageEdit") {
        if (!validImage(body.image) || typeof body.prompt !== "string" || !body.prompt.trim() || body.prompt.length > 1000)
          return res.status(400).json({ error: "Choose a small photo and enter editing instructions." });
        const form = new FormData();
        form.append("model", "gpt-image-2");
        form.append("prompt", body.prompt);
        form.append("size", "1024x1024");
        form.append("quality", "low");
        form.append("image", new Blob([Buffer.from(body.image, "base64")], { type: "image/png" }), "photo.png");
        upstream = await fetch("https://api.openai.com/v1/images/edits", {
          method: "POST", headers: { Authorization: `Bearer ${key}` }, body: form,
          signal: AbortSignal.timeout(150_000)
        });
      } else if (body.operation === "transcribe") {
        if (!validImage(body.audio) || typeof body.filename !== "string" || !/\.(m4a|mp3|wav|mp4)$/i.test(body.filename))
          return res.status(400).json({ error: "Choose a supported recording under 2 MB." });
        const form = new FormData();
        form.append("model", "gpt-transcribe");
        form.append("file", new Blob([Buffer.from(body.audio, "base64")], { type: "application/octet-stream" }), body.filename);
        upstream = await fetch("https://api.openai.com/v1/audio/transcriptions", {
          method: "POST", headers: { Authorization: `Bearer ${key}` }, body: form,
          signal: AbortSignal.timeout(150_000)
        });
      } else {
        if (typeof body.text !== "string" || !body.text.trim() || body.text.length > 3000)
          return res.status(400).json({ error: "Enter up to 3,000 characters." });
        upstream = await fetch("https://api.openai.com/v1/audio/speech", {
          method: "POST", headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
          body: JSON.stringify({ model: "gpt-4o-mini-tts", voice: "alloy", input: body.text, response_format: "mp3" }),
          signal: AbortSignal.timeout(150_000)
        });
      }
      if (!upstream.ok) {
        const failure = await upstream.json().catch(() => ({}));
        return res.status(upstream.status === 429 ? 429 : 502).json({ error: failure.error?.message || "OpenAI could not finish this tool request." });
      }
      if (body.operation === "speech") {
        const bytes = Buffer.from(await upstream.arrayBuffer());
        if (bytes.length > 8_000_000) return res.status(502).json({ error: "Generated audio is too large." });
        return res.json({ content: bytes.toString("base64") });
      }
      const result = await upstream.json().catch(() => ({}));
      const content = body.operation === "transcribe" ? result.text : result.data?.[0]?.b64_json;
      if (typeof content !== "string" || !content) return res.status(502).json({ error: "OpenAI returned an empty result." });
      return res.json({ content });
    }

    const isCoin = body.operation === "coin";
    const endpoint = isCoin ? "https://api.openai.com/v1/responses" : "https://api.openai.com/v1/chat/completions";
    const payload = isCoin ? {
      model: "gpt-6.1-terra",
      reasoning: { effort: "medium" },
      input: [
        { role: "system", content: [{ type: "input_text", text: coinPrompt }] },
        { role: "user", content: messages[1].content.map((part) => part.type === "text"
          ? { type: "input_text", text: part.text }
          : { type: "input_image", image_url: part.image_url.url, detail: part.image_url.detail }) }
      ],
      tools: [{ type: "web_search", search_context_size: "high" }],
      tool_choice: "required",
      max_tool_calls: 3,
      max_output_tokens: 1800,
      text: { format: { type: "json_schema", name: "coin_identification", strict: true, schema: coinSchema } }
    } : {
      model,
      messages,
      max_completion_tokens: maxTokens,
      reasoning_effort: "none"
    };

    const upstream = await fetch(endpoint, {
      method: "POST",
      headers: { "Authorization": `Bearer ${key}`, "Content-Type": "application/json" },
      body: JSON.stringify(payload),
      signal: AbortSignal.timeout(150_000)
    });
    const result = await upstream.json().catch(() => ({}));
    if (!upstream.ok) {
      const status = upstream.status === 429 ? 429 : (upstream.status >= 500 ? 503 : 502);
      return res.status(status).json({ error: result.error?.message || "OpenAI request failed. Please try again." });
    }

    if (isCoin) {
      if (result.status === "incomplete") {
        return res.status(502).json({ error: "The coin analysis was incomplete. Try a sharper photo, preferably with both sides." });
      }
      const content = (result.output || []).flatMap((item) => item.type === "message" ? item.content || [] : [])
        .filter((item) => item.type === "output_text")
        .map((item) => item.text || "").join("");
      if (!content) return res.status(502).json({ error: "OpenAI returned an unreadable coin result." });
      const citations = (result.output || []).flatMap((item) => item.type === "message" ? item.content || [] : [])
        .flatMap((item) => item.annotations || [])
        .filter((item) => item.type === "url_citation" && typeof item.url === "string" && item.url.startsWith("https://"))
        .map((item) => item.url);
      let normalized;
      try { normalized = JSON.parse(content); } catch {
        return res.status(502).json({ error: "OpenAI returned an invalid structured coin result." });
      }
      normalized.sources = [...new Set(citations)].slice(0, 5);
      return res.json({ content: JSON.stringify(normalized), tokens: result.usage?.total_tokens || 0 });
    }

    const content = result.choices?.[0]?.message?.content;
    if (typeof content !== "string" || !content.trim()) return res.status(502).json({ error: "OpenAI returned an empty response." });
    return res.json({
      content,
      tokens: result.usage?.total_tokens || 0,
      ...(body.operation === "chat"
        ? { dailyUsed: chatUsage.dailyUsed, dailyLimit: chatUsage.dailyLimit, model }
        : {})
    });
  } catch {
    return res.status(503).json({ error: "AI service is temporarily unavailable. Please try again." });
  }
});
