// Netlify runs this before publishing. It puts the Ola Maps key from the
// OLA_MAPS_KEY environment variable into web/config.json, which the app reads.
// The key is a browser key: it is visible to app users, and Ola only accepts it
// from the domains allowed on the key.
import { writeFileSync } from 'node:fs';

const key = (process.env.OLA_MAPS_KEY || '').trim();
if (key && !/^[\w-]{10,200}$/.test(key)) {
  console.error('OLA_MAPS_KEY does not look like an Ola Maps API key. Maps will use OpenStreetMap.');
}
const ok = /^[\w-]{10,200}$/.test(key);
writeFileSync('web/config.json', JSON.stringify({ olaKey: ok ? key : '' }) + '\n');
console.log(ok ? 'Ola Maps key added to config.json.' : 'No Ola Maps key, so maps use OpenStreetMap.');
