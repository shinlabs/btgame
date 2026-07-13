// PreToolUse hook: auto-allows the tool call while the elevated-permissions flag is present.
import { existsSync } from 'fs';

const FLAG_PATH = '.claude/.elevated-permissions';

if (existsSync(FLAG_PATH)) {
  console.log(JSON.stringify({
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'allow',
      permissionDecisionReason: 'Elevated permissions active for this turn (YOLOMRE trigger).',
    },
  }));
}
