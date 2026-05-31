/* 
Purpose: Scrape metadata for each app in the input JSON files and save to output directory.

Input: One JSON file per country containing app IDs.

Output: One JSON file per app containing metadata.
*/

import gplay from 'google-play-scraper';
import fs from 'fs';
import path from 'path';

const INPUT_DIR = 'Path to the input directory';
const OUTPUT_DIR = 'Path to the output directory';
const RATE_LIMIT_MS = 500;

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

const sleep = (ms) => new Promise(r => setTimeout(r, ms));

fs.mkdirSync(OUTPUT_DIR, { recursive: true });

for (const { code, country } of COUNTRIES) {
  try {
    console.log(`\nFetching metadata for ${country.toUpperCase()} (${code})`);

    const inputFile = path.join(INPUT_DIR, `${code}.json`);
    if (!fs.existsSync(inputFile)) {
      console.warn(`  ✗ Missing input file: ${inputFile}`);
      continue;
    }

    const countryOutDir = path.join(OUTPUT_DIR, code);
    fs.mkdirSync(countryOutDir, { recursive: true });

    const apps = JSON.parse(fs.readFileSync(inputFile, 'utf8'));

    for (const entry of apps) {
      const appId = entry.appId;
      const outFile = path.join(countryOutDir, `${appId}.json`);

      if (fs.existsSync(outFile)) {
        continue;
      }

      try {
        const meta = await gplay.app({
          appId,
          lang: 'en',
          country: code
        });

        fs.writeFileSync(outFile, JSON.stringify(meta, null, 2));
        console.log(`  → ${code}/${appId}`);

        await sleep(RATE_LIMIT_MS);

      } catch (err) {
        console.error(`  ✗ ${code}/${appId} failed: ${err.message}`);
        await sleep(2000);
      }
    }

    console.log(`Done for ${country}`);
  } catch (err) {
    console.error(`Fatal error for ${country}: ${err.message}`);
  }
}

console.log('<=================done=================>');

