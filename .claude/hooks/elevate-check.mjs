// UserPromptSubmit hook: sets a flag file when the prompt starts with the YOLOMRE trigger.
import { writeFileSync, unlinkSync } from 'fs';

const FLAG_PATH = '.claude/.elevated-permissions';
const TRIGGER = /^\s*YOLOMRE:\s*/i;

let data = '';
process.stdin.on('data', (chunk) => (data += chunk));
process.stdin.on('end', () => {
  let prompt = '';
  try {
    prompt = JSON.parse(data || '{}').prompt || '';
  } catch {
    // ignore malformed input
  }

  if (TRIGGER.test(prompt)) {
    writeFileSync(FLAG_PATH, String(Date.now()));
    console.log(JSON.stringify({
      systemMessage: '⚠️ Permissions élevées activées pour ce tour uniquement (déclencheur YOLOMRE détecté).',
    }));
  } else {
    try { unlinkSync(FLAG_PATH); } catch { /* no flag to clear */ }
  }
});
