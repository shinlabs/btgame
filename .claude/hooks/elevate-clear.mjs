// Stop hook: clears the elevated-permissions flag at the end of every turn.
import { unlinkSync } from 'fs';

try { unlinkSync('.claude/.elevated-permissions'); } catch { /* already clear */ }
