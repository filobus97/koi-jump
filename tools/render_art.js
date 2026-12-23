// Renders SVG art sources to PNG or WebP with a transparent background.
//
//   node tools/render_art.js tools/art/<area> assets/art/<area> [--webp] [--scale 1]
//
// Each <name>.svg becomes <name>.png (or .webp); the output size is the SVG's
// width and height times --scale. Chromium does the rendering, so SVG filters
// (feTurbulence, feDisplacementMap, blurs) work. Needs Node.js and Playwright.
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

async function main() {
  const args = process.argv.slice(2);
  const webp = args.includes('--webp');
  const scaleAt = args.indexOf('--scale');
  const scale = scaleAt >= 0 ? Number(args[scaleAt + 1]) : 1;
  const [source, target] = args;
  if (!source || !target || !(scale > 0)) {
    throw new Error('usage: render_art.js <svg dir or file> <output dir> [--webp] [--scale n]');
  }
  const files = fs.statSync(source).isDirectory()
    ? fs.readdirSync(source).filter((f) => f.endsWith('.svg')).sort().map((f) => path.join(source, f))
    : [source];
  fs.mkdirSync(target, { recursive: true });

  const browser = await chromium.launch();
  const page = await browser.newPage();
  for (const file of files) {
    const url = await page.evaluate(async ({ svg, scale, type }) => {
      const image = new Image();
      image.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
      await image.decode();
      const canvas = document.createElement('canvas');
      canvas.width = Math.round(image.naturalWidth * scale);
      canvas.height = Math.round(image.naturalHeight * scale);
      canvas.getContext('2d').drawImage(image, 0, 0, canvas.width, canvas.height);
      return canvas.toDataURL(type, 0.92);
    }, { svg: fs.readFileSync(file, 'utf8'), scale, type: webp ? 'image/webp' : 'image/png' });
    const out = path.join(target, path.basename(file, '.svg') + (webp ? '.webp' : '.png'));
    fs.writeFileSync(out, Buffer.from(url.split(',')[1], 'base64'));
    console.log(`${out} ${(fs.statSync(out).size / 1024).toFixed(0)} KB`);
  }
  await browser.close();
}

main().catch((error) => { console.error(error.message); process.exit(1); });
