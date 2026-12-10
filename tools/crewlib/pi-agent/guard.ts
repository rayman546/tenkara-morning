// Crew guard extension: blocks destructive, networked, git-history and out-of-worktree tool calls.
// The decision logic lives in guard_core.mjs (tested by tools/crewlib/tests/test_guard_rules.py).
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { appendFileSync } from "node:fs";
import { check } from "./guard_core.mjs";

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event, ctx) => {
    const cwd = ctx?.cwd ?? process.cwd();
    const verdict = check(event.toolName, event.input, cwd);
    if (verdict) {
      const log = process.env.CREW_GUARD_LOG;
      if (log) {
        try {
          appendFileSync(log, JSON.stringify({ t: Date.now(), tool: event.toolName, input: event.input, reason: verdict.reason }) + "\n");
        } catch {}
      }
      return { block: true, reason: verdict.reason };
    }
  });
}
