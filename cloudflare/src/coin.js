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
