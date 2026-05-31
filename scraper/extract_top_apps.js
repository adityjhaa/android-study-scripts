/*
Purpose:
  Extract top free games from Google Play for selected countries.

Output:
  One JSON file per country.
*/

import gplay from 'google-play-scraper';
import fs from 'fs';
import path from 'path';

const OUTPUT_DIR = 'Path to the output directory';
const NUM_APPS = 100;

const COUNTRIES = [
  { code: 'ca', country: 'canada' },
  { code: 'de', country: 'germany' },
  { code: 'us', country: 'usa' },
  { code: 'uk', country: 'uk' },
  { code: 'au', country: 'australia' },
  { code: 'jp', country: 'japan' },
  { code: 'hu', country: 'hungary' },
  { code: 'ke', country: 'kenya' },
  { code: 'co', country: 'colombia' },
  { code: 'kr', country: 'south_korea' },
  { code: 'tn', country: 'tunisia' },
  { code: 'mx', country: 'mexico' },
  { code: 'sg', country: 'singapore' },
  { code: 'ua', country: 'ukraine' },
  { code: 'in', country: 'india' },
  { code: 'zw', country: 'zimbabwe' },
  { code: 'tr', country: 'turkey' },
  { code: 'ru', country: 'russia' },
  { code: 've', country: 'venezuela' },
  { code: 'bh', country: 'bahrain' },
  { code: 'ae', country: 'uae' },
  { code: 'eg', country: 'egypt' },
  { code: 'ir', country: 'iran' },
  { code: 'hk', country: 'hong_kong' },
  { code: 'ie', country: 'ireland' },
  { code: 'il', country: 'israel' }
];

fs.mkdirSync(OUTPUT_DIR, { recursive: true });

for (const { code, country } of COUNTRIES) {
  try {
    console.log(`Fetching Top Free apps for ${country.toUpperCase()} (${code})`);

    // This is for Games category only
    // Update list according to the category
    const apps = await gplay.list({
      category: gplay.category.GAME,
      collection: gplay.collection.TOP_FREE,
      country: code.toLowerCase(),
      num: NUM_APPS
    });

    const cleaned = apps.map(app => ({
      appId: app.appId,
      title: app.title,
      score: app.scoreText,
      developer: app.developer,
      country: code
    }));

    const filename = `${code}.json`;
    const filepath = path.join(OUTPUT_DIR, filename);

    fs.writeFileSync(filepath, JSON.stringify(cleaned, null, 2));

    console.log(`  → Saved ${cleaned.length} apps to ${filepath}`);
  } catch (err) {
    console.error(`  ✗ Failed for ${country} (${code}):`, err.message);
  }
}

