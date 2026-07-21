// PermissionRequest hook: approves requests only for the session and turn armed by YOLOMRE.
import { emitHookOutput, isElevationActive, readHookInput } from './elevate-state.mjs';

const input = await readHookInput();

if (isElevationActive(input)) {
  emitHookOutput({
    hookSpecificOutput: {
      hookEventName: 'PermissionRequest',
      decision: {
        behavior: 'allow',
      },
    },
  });
} else {
  emitHookOutput({});
}
