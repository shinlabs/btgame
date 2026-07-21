// UserPromptSubmit hook: arms turn-scoped approval when the prompt starts with YOLOMRE.
import { armElevation, clearElevation, emitHookOutput, readHookInput } from './elevate-state.mjs';

const TRIGGER = /^\s*YOLOMRE:\s*/i;
const input = await readHookInput();
const prompt = typeof input.prompt === 'string' ? input.prompt : '';

if (TRIGGER.test(prompt)) {
  if (armElevation(input)) {
    emitHookOutput({
      systemMessage: '⚠️ Approbation automatique des demandes de permission activée pour ce tour uniquement (YOLOMRE).',
    });
  } else {
    emitHookOutput({
      systemMessage: 'Impossible d’activer YOLOMRE : état de session/tour absent ou non inscriptible.',
    });
  }
} else {
  clearElevation(input, { anyTurn: true });
  emitHookOutput({});
}
