// Stop hook: clears the current session's turn-scoped approval state.
import { clearElevation, emitHookOutput, readHookInput } from './elevate-state.mjs';

const input = await readHookInput();
clearElevation(input);
emitHookOutput({});
