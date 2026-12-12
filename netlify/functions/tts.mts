const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Accept",
};

function cleanText(raw: string): string {
  return raw
    .replace(/\[\d+\]/g, "")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, 650);
}

function splitChunks(text: string, maxLen = 165): string[] {
  if (text.length <= maxLen) return [text];

  const sentences = text
    .split(/(?<=[.!?;:,\n])\s+/)
    .map((s) => s.trim())
    .filter(Boolean);

  const chunks: string[] = [];
  let current = "";

  const pushLong = (segment: string) => {
    const words = segment.split(/\s+/);
    let line = "";
    for (const w of words) {
      if (!w) continue;
      if ((line + " " + w).trim().length <= maxLen) {
        line = (line + " " + w).trim();
      } else {
        if (line) chunks.push(line);
        line = w.length > maxLen ? w.slice(0, maxLen) : w;
      }
    }
    if (line) chunks.push(line);
  };

  for (const s of sentences) {
    if (s.length > maxLen) {
      if (current) {
        chunks.push(current);
        current = "";
      }
      pushLong(s);
      continue;
    }
    const candidate = current ? `${current} ${s}` : s;
    if (candidate.length <= maxLen) {
      current = candidate;
    } else {
      if (current) chunks.push(current);
      current = s;
    }
  }
  if (current) chunks.push(current);
  return chunks.length > 0 ? chunks : [text.slice(0, maxLen)];
}

async function fetchChunkMp3(chunk: string, lang: "vi" | "en"): Promise<Uint8Array> {
  const q = encodeURIComponent(chunk);
  const endpoints = [
    `https://translate.googleapis.com/translate_tts?client=gtx&ie=UTF-8&tl=${lang}&q=${q}`,
    `https://translate.google.com/translate_tts?ie=UTF-8&client=tw-ob&tl=${lang}&q=${q}`,
  ];

  for (const url of endpoints) {
    try {
      const res = await fetch(url, {
        headers: {
          "User-Agent":
            "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1",
          Accept: "audio/mpeg, audio/*;q=0.9, */*;q=0.5",
        },
      });
      if (!res.ok) continue;
      const arr = new Uint8Array(await res.arrayBuffer());
      if (arr.byteLength >= 100) return arr;
    } catch {
      // Try next fallback endpoint
    }
  }
  throw new Error("Upstream TTS unavailable");
}

function concatUint8(parts: Uint8Array[]): Uint8Array {
  let total = 0;
  for (const p of parts) total += p.byteLength;
  const out = new Uint8Array(total);
  let offset = 0;
  for (const p of parts) {
    out.set(p, offset);
    offset += p.byteLength;
  }
  return out;
}

export default async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }

  let rawText = "";
  let rawLang = "vi";

  if (req.method === "GET") {
    const url = new URL(req.url);
    rawText = url.searchParams.get("text") ?? "";
    rawLang = url.searchParams.get("lang") ?? "vi";
  } else if (req.method === "POST") {
    try {
      const body = (await req.json()) as { text?: unknown; lang?: unknown };
      rawText = typeof body.text === "string" ? body.text : "";
      rawLang = typeof body.lang === "string" ? body.lang : "vi";
    } catch {
      return Response.json(
        { error: "Invalid JSON body" },
        { status: 400, headers: CORS_HEADERS }
      );
    }
  } else {
    return Response.json(
      { error: "Method not allowed" },
      { status: 405, headers: CORS_HEADERS }
    );
  }

  const text = cleanText(rawText);
  if (!text) {
    return Response.json(
      { error: "Missing text" },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  const strictLang: "vi" | "en" =
    rawLang.trim().toLowerCase().startsWith("en") ? "en" : "vi";

  try {
    const chunks = splitChunks(text, 165);
    const audioParts: Uint8Array[] = [];
    for (const chunk of chunks) {
      audioParts.push(await fetchChunkMp3(chunk, strictLang));
    }
    const merged = concatUint8(audioParts);
    return new Response(merged, {
      status: 200,
      headers: {
        ...CORS_HEADERS,
        "Content-Type": "audio/mpeg",
        "Cache-Control": "public, max-age=86400",
        "X-TTS-Lang": strictLang,
      },
    });
  } catch (err) {
    return Response.json(
      { error: err instanceof Error ? err.message : "TTS failed" },
      { status: 502, headers: CORS_HEADERS }
    );
  }
};
