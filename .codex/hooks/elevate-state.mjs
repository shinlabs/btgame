import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'fs';
import { fileURLToPath } from 'url';
import { join } from 'path';

const STATE_DIR = fileURLToPath(new URL('../.hook-state/', import.meta.url));
const MAX_STATE_AGE_MS = 24 * 60 * 60 * 1000;

export async function readHookInput() {
  let data = '';
  for await (const chunk of process.stdin) {
    data += chunk;
  }

  try {
    const parsed = JSON.parse(data || '{}');
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

export function armElevation(input) {
  const path = statePath(input);
  if (!path || typeof input.turn_id !== 'string' || input.turn_id.length === 0) {
    return false;
  }

  try {
    mkdirSync(STATE_DIR, { recursive: true });
    writeFileSync(path, JSON.stringify({
      sessionId: input.session_id,
      turnId: input.turn_id,
      createdAt: Date.now(),
    }));
    return true;
  } catch {
    return false;
  }
}

export function isElevationActive(input) {
  const path = statePath(input);
  if (!path || typeof input.turn_id !== 'string') {
    return false;
  }

  try {
    const state = JSON.parse(readFileSync(path, 'utf8'));
    const isValid = state.sessionId === input.session_id
      && Number.isFinite(state.createdAt)
      && Date.now() - state.createdAt <= MAX_STATE_AGE_MS;

    if (!isValid) {
      rmSync(path, { force: true });
    }
    return isValid && state.turnId === input.turn_id;
  } catch {
    return false;
  }
}

export function clearElevation(input, { anyTurn = false } = {}) {
  const path = statePath(input);
  if (!path) {
    return;
  }

  try {
    if (anyTurn) {
      rmSync(path, { force: true });
      return;
    }

    const state = JSON.parse(readFileSync(path, 'utf8'));
    if (state.sessionId === input.session_id && state.turnId === input.turn_id) {
      rmSync(path, { force: true });
    }
  } catch {
    // Cleanup is best-effort; session/turn matching still prevents state reuse.
  }
}

export function emitHookOutput(output) {
  process.stdout.write(`${JSON.stringify(output)}\n`);
}

function statePath(input) {
  if (!input || typeof input.session_id !== 'string' || input.session_id.length === 0) {
    return null;
  }

  const safeSessionId = input.session_id.replace(/[^A-Za-z0-9._-]/g, '_');
  return safeSessionId.length > 0 ? join(STATE_DIR, `${safeSessionId}.json`) : null;
}
