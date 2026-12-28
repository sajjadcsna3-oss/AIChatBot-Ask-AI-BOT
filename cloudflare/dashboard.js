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

export { coinPrompt, coinSchema };



const project = 'ai-chatbot-ask-ai-bot';
const models = {
  'gpt-6-luna': 800, 'gpt-6.1-terra': 1200, 'gpt-6.1-sol': 1200,
  'gpt-6.2-sol': 1200, 'gpt-6-astra': 1200, 'gpt-6.2-astra': 1200,
  'gpt-6.3-astra': 1200
};
const allowed = new Set(['status', 'models', 'chat', 'coin', 'imageGenerate', 'imageEdit', 'transcribe', 'speech']);
const perHour = { chat: 8, coin: 30, imageGenerate: 3, imageEdit: 3, transcribe: 10, speech: 10 };
const perDay = { chat: 25, coin: 40, imageGenerate: 6, imageEdit: 6, transcribe: 20, speech: 20 };
const projectDay = { chat: 100, coin: 120, imageGenerate: 30, imageEdit: 30, transcribe: 80, speech: 80 };
const json = (body, status = 200) => Response.json(body, { status, headers: { 'Cache-Control': 'no-store' } });
const error = (message, status = 400) => json({ error: message }, status);
const utf8 = new TextEncoder();

function decodePart(part) {
  const base64 = part.replace(/-/g, '+').replace(/_/g, '/');
  const bytes = atob(base64.padEnd(Math.ceil(base64.length / 4) * 4, '='));
  return Uint8Array.from(bytes, char => char.charCodeAt(0));
}
function decodeJSON(part) { return JSON.parse(new TextDecoder().decode(decodePart(part))); }
async function verifyFirebaseToken(token) {
  const parts = token.split('.');
  if (parts.length !== 3) throw new Error('Invalid token');
  const header = decodeJSON(parts[0]);
  const payload = decodeJSON(parts[1]);
  const now = Math.floor(Date.now() / 1000);
  if (header.alg !== 'RS256' || !header.kid || payload.aud !== project ||
      payload.iss !== `https://securetoken.google.com/${project}` ||
      typeof payload.sub !== 'string' || !payload.sub || payload.sub.length > 128 ||
      !Number.isFinite(payload.exp) || payload.exp <= now ||
      !Number.isFinite(payload.iat) || payload.iat > now ||
      !Number.isFinite(payload.auth_time) || payload.auth_time > now) throw new Error('Invalid token claims');
  const keysResponse = await fetch('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com');
  if (!keysResponse.ok) throw new Error('Could not verify sign-in');
  const jwk = (await keysResponse.json()).keys.find(key => key.kid === header.kid && key.kty === 'RSA');
  if (!jwk) throw new Error('Unknown signing key');
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  const valid = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, decodePart(parts[2]), utf8.encode(`${parts[0]}.${parts[1]}`));
  if (!valid) throw new Error('Invalid token signature');
  return payload.sub;
}
function validBase64(value, max = 2_800_000) {
  return typeof value === 'string' && value.length > 0 && value.length <= max && /^[A-Za-z0-9+/]+={0,2}$/.test(value);
}
function bufferFromBase64(value) { return decodePart(value.replace(/\+/g, '-').replace(/\//g, '_')).buffer; }
function validMessages(messages) {
  return Array.isArray(messages) && messages.length > 0 && messages.length <= 41 &&
    messages.some(item => item.role === 'user') &&
    messages.every(item => item && ['system', 'user', 'assistant'].includes(item.role) &&
      typeof item.content === 'string' && item.content.length <= 12000) &&
    messages.reduce((total, item) => total + item.content.length, 0) <= 24000;
}
async function openai(url, key, payload, multipart = false) {
  const response = await fetch(url, {
    method: 'POST', headers: multipart ? { Authorization: `Bearer ${key}` } :
      { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
    body: multipart ? payload : JSON.stringify(payload), signal: AbortSignal.timeout(150000)
  });
  if (!response.ok) {
    const result = await response.json().catch(() => ({}));
    return { error: result.error?.message || 'OpenAI request failed.', status: response.status === 429 ? 429 : 502 };
  }
  return { response };
}

async function reserveQuota(database, uid, operation) {
  const now = new Date().toISOString();
  const keys = [
    [`user:${uid}:${operation}:day:${now.slice(0, 10)}`, perDay[operation]],
    [`user:${uid}:${operation}:hour:${now.slice(0, 13)}`, perHour[operation]],
    [`project:${operation}:day:${now.slice(0, 10)}`, projectDay[operation]]
  ];
  let dailyUsed;
  for (const [key, limit] of keys) {
    const row = await database.prepare(
      'INSERT INTO usage (key, count) VALUES (?, 1) ON CONFLICT(key) DO UPDATE SET count = count + 1 WHERE count < ? RETURNING count'
    ).bind(key, limit).first();
    if (!row) return null;
    if (dailyUsed === undefined) dailyUsed = row.count;
  }
  return { dailyUsed, dailyLimit: perDay[operation] };
}

export default {
  async fetch(request, env) {
    if (request.method !== 'POST') return error('POST required.', 405);
    const key = env.MyOPenAiAPi;
    if (!key) return error('OpenAI secret is not configured on this Worker.', 503);
    const bearer = /^Bearer (.+)$/.exec(request.headers.get('Authorization') || '');
    if (!bearer) return error('Sign in before using AI tools.', 401);
    let uid;
    try { uid = await verifyFirebaseToken(bearer[1]); }
    catch { return error('Sign-in session could not be verified. Please retry.', 401); }
    let body;
    try { body = await request.json(); } catch { return error('Invalid JSON.'); }
    if (!body || typeof body !== 'object' || Array.isArray(body) || !allowed.has(body.operation)) return error('Unknown AI operation.');
    if (body.operation === 'chat' && (!validMessages(body.messages) || !Object.hasOwn(models, body.model || 'gpt-6-luna')))
      return error('Invalid chat request or model.');
    if (body.operation === 'coin' && (!validBase64(body.front) || (body.back && !validBase64(body.back))))
      return error('Coin photo is missing or too large.');
    if (body.operation === 'imageGenerate' && (typeof body.prompt !== 'string' || !body.prompt.trim() || body.prompt.length > 1000))
      return error('Enter a description under 1,000 characters.');
    if (body.operation === 'imageEdit' && (!validBase64(body.image) || typeof body.prompt !== 'string' || !body.prompt.trim() || body.prompt.length > 1000))
      return error('Choose a small photo and enter editing instructions.');
    if (body.operation === 'transcribe' && (!validBase64(body.audio) || typeof body.filename !== 'string' || !/\.(m4a|mp3|wav|mp4)$/i.test(body.filename)))
      return error('Choose a supported recording under 2 MB.');
    if (body.operation === 'speech' && (typeof body.text !== 'string' || !body.text.trim() || body.text.length > 3000))
      return error('Enter up to 3,000 characters.');
    if (!['status', 'models'].includes(body.operation)) {
      try { body.usage = await reserveQuota(env.QUOTAS, uid, body.operation); }
      catch { return error('AI usage service is temporarily unavailable. Please retry.', 503); }
      if (!body.usage) return error('AI usage limit reached. Please try again later.', 429);
    }
    try {
      if (body.operation === 'status') {
        const response = await fetch('https://api.openai.com/v1/models', { headers: { Authorization: `Bearer ${key}` } });
        if (!response.ok) return error('Could not check OpenAI model access.', 503);
        const owned = new Set((await response.json()).data.map(item => item.id));
        let quota = false;
        try {
          quota = !!(env.QUOTAS && await env.QUOTAS.prepare('SELECT 1 AS ok').first());
        } catch { /* Report an unavailable quota database without hiding model results. */ }
        const checks = {
          chat: owned.has('gpt-6-luna'),
          coin: owned.has('gpt-6.1-terra'),
          images: owned.has('gpt-image-2'),
          transcription: owned.has('gpt-transcribe'),
          speech: owned.has('gpt-4o-mini-tts'),
          quota
        };
        return json({ ready: Object.values(checks).every(Boolean), checks, operations: [...allowed] });
      }
      if (body.operation === 'models') {
        const response = await fetch('https://api.openai.com/v1/models', { headers: { Authorization: `Bearer ${key}` } });
        if (!response.ok) return error('Could not load models.', 503);
        const owned = new Set((await response.json()).data.map(item => item.id));
        return json({ models: Object.keys(models).filter(id => owned.has(id)) });
      }
      if (body.operation === 'imageGenerate' || body.operation === 'imageEdit') {
        let requestResult;
        if (body.operation === 'imageGenerate') {
          requestResult = await openai('https://api.openai.com/v1/images/generations', key,
            { model: 'gpt-image-2', prompt: body.prompt, size: '1024x1024', quality: 'low', n: 1 });
        } else {
          const form = new FormData();
          form.append('model', 'gpt-image-2'); form.append('prompt', body.prompt);
          form.append('size', '1024x1024'); form.append('quality', 'low');
          form.append('image', new Blob([bufferFromBase64(body.image)], { type: 'image/png' }), 'photo.png');
          requestResult = await openai('https://api.openai.com/v1/images/edits', key, form, true);
        }
        if (requestResult.error) return error(requestResult.error, requestResult.status);
        const content = (await requestResult.response.json()).data?.[0]?.b64_json;
        return content ? json({ content }) : error('OpenAI returned an empty image.', 502);
      }
      if (body.operation === 'transcribe') {
        const form = new FormData();
        form.append('model', 'gpt-transcribe');
        form.append('file', new Blob([bufferFromBase64(body.audio)]), body.filename);
        const result = await openai('https://api.openai.com/v1/audio/transcriptions', key, form, true);
        if (result.error) return error(result.error, result.status);
        const content = (await result.response.json()).text;
        return content ? json({ content }) : error('OpenAI returned no transcript.', 502);
      }
      if (body.operation === 'speech') {
        const result = await openai('https://api.openai.com/v1/audio/speech', key,
          { model: 'gpt-4o-mini-tts', voice: 'alloy', input: body.text, response_format: 'mp3' });
        if (result.error) return error(result.error, result.status);
        const bytes = new Uint8Array(await result.response.arrayBuffer());
        if (bytes.length > 8_000_000) return error('Generated audio is too large.', 502);
        let encoded = ''; for (let i = 0; i < bytes.length; i += 8192) encoded += String.fromCharCode(...bytes.slice(i, i + 8192));
        return json({ content: btoa(encoded) });
      }
      if (body.operation === 'coin') {
        const photo = data => ({ type: 'input_image', image_url: `data:image/jpeg;base64,${data}`, detail: 'high' });
        const input = [
          { role: 'system', content: [{ type: 'input_text', text: coinPrompt }] },
          { role: 'user', content: [photo(body.front), ...(body.back ? [photo(body.back)] : [])] }
        ];
        const result = await openai('https://api.openai.com/v1/responses', key, {
          model: 'gpt-6.1-terra', reasoning: { effort: 'medium' }, input,
          tools: [{ type: 'web_search', search_context_size: 'high' }], tool_choice: 'required', max_tool_calls: 3,
          max_output_tokens: 1800,
          text: { format: { type: 'json_schema', name: 'coin_identification', strict: true, schema: coinSchema } }
        });
        if (result.error) return error(result.error, result.status);
        const reply = await result.response.json();
        const content = (reply.output || []).flatMap(item => item.type === 'message' ? item.content || [] : [])
          .filter(item => item.type === 'output_text').map(item => item.text || '').join('');
        if (!content) return error('Coin result was empty.', 502);
        let parsed; try { parsed = JSON.parse(content); } catch { return error('Coin result could not be read.', 502); }
        const citations = (reply.output || []).flatMap(item => item.type === 'message' ? item.content || [] : [])
          .flatMap(item => item.annotations || []).filter(item => item.type === 'url_citation').map(item => item.url);
        parsed.sources = [...new Set(citations)].slice(0, 5);
        return json({ content: JSON.stringify(parsed), tokens: reply.usage?.total_tokens || 0 });
      }
      const model = body.model || 'gpt-6-luna';
      const result = await openai('https://api.openai.com/v1/chat/completions', key, {
        model, messages: body.messages,
        max_completion_tokens: Number.isInteger(body.maxTokens) ? Math.max(1, Math.min(body.maxTokens, models[model])) : models[model],
        reasoning_effort: model === 'gpt-6-luna' ? 'none' : 'low'
      });
      if (result.error) return error(result.error, result.status);
      const reply = await result.response.json();
      const content = reply.choices?.[0]?.message?.content;
      if (!content) return error('OpenAI returned an empty response.', 502);
      return json({ content, tokens: reply.usage?.total_tokens || 0, dailyUsed: body.usage.dailyUsed, dailyLimit: body.usage.dailyLimit, model });
    } catch { return error('AI service is temporarily unavailable. Please retry.', 503); }
  }
};
