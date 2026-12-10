// Crew guard: decides whether a crew agent's tool call may run.
// Returns null (allow) or {block: true, reason}. Plain JS so tests run it through node.
import path from "node:path";

const BANNED = new Set([
  "rm", "rmdir", "unlink", "shred", "sudo", "doas", "su", "ssh", "scp", "sftp", "rsync",
  "systemctl", "pacman", "yay", "paru", "npm", "npx", "pnpm", "yarn", "curl", "wget",
  "pkexec", "reboot", "shutdown", "kill", "pkill", "killall",
]);
const GIT_BANNED = new Set([
  "push", "reset", "checkout", "switch", "rebase", "commit", "rm", "clean", "stash",
  "merge", "tag", "restore", "worktree", "remote", "config", "am", "cherry-pick", "revert", "pull", "fetch",
]);

function outside(p, cwd) {
  if (!p) return false;
  p = p.replace(/^["']|["']$/g, "");
  if (p.startsWith("~") || p.startsWith("$HOME")) return true;
  if (/[$`]/.test(p)) return true; // built from a variable: cannot be checked, so it counts as outside
  if (p === "/dev/null" || p === "/dev/stderr" || p === "/dev/stdout") return false;
  const abs = path.resolve(cwd, p);
  return !(abs === cwd || abs.startsWith(cwd + path.sep));
}

function words(segment) {
  return segment.trim().split(/\s+/).filter(Boolean).map((w) => w.replace(/^["']|["']$/g, ""));
}

function checkSegment(seg, cwd) {
  let w = words(seg);
  const KEYWORDS = new Set(["do", "then", "else", "elif", "if", "while", "until", "!", "{", "}", "time", "exec", "command", "builtin", "nohup", "env"]);
  // FOO=bar cmd, and shell keywords/wrappers in front of the real command (for ...; do rm x; done)
  while (w.length && (/^[A-Za-z_][A-Za-z0-9_]*=/.test(w[0]) || KEYWORDS.has(w[0]))) w = w.slice(1);
  if (!w.length) return null;
  const cmd = path.basename(w[0]);
  if (BANNED.has(cmd)) return `'${cmd}' is not allowed for crew agents`;
  if (/^pip[0-9.]*$/.test(cmd) && w.includes("install")) return "installing packages is not allowed";
  if (/^python[0-9.]*$/.test(cmd) && w.includes("pip") && w.includes("install")) return "installing packages is not allowed";
  if (cmd === "find" && w.includes("-delete")) return "find -delete is not allowed";
  if (cmd === "git") {
    const sub = w.slice(1).find((x) => !x.startsWith("-"));
    if (GIT_BANNED.has(sub)) return `'git ${sub}' is not allowed: the dispatcher handles git`;
    if (sub === "branch" && w.some((x) => /^-[dDmM]$|^--delete$|^--move$/.test(x))) return "deleting or moving branches is not allowed";
  }
  if (cmd === "mktemp") return "put scratch files in .crew-scratch/ inside your worktree, not mktemp";
  if (cmd === "cd" && w[1] && outside(w[1], cwd)) return "stay inside your worktree (no cd outside it)";
  if (["mv", "cp", "ln", "install", "tee", "touch", "mkdir", "truncate"].includes(cmd)) {
    const bad = w.slice(1).find((a) => !a.startsWith("-") && outside(a, cwd));
    if (bad && /[$`]/.test(bad)) return `'${cmd}' with a path built from a variable (${bad}) cannot be checked: write the path out in full, inside your worktree`;
    if (bad) return `'${cmd}' may not touch ${bad}: stay inside your worktree (scratch files go in .crew-scratch/)`;
  }
  return null;
}

export function check(toolName, input, cwd) {
  cwd = path.resolve(cwd);
  if (toolName === "bash") {
    const command = String(input?.command ?? "");
    for (const m of command.matchAll(/\d?>>?\s*([^\s;&|<>()]+)/g)) {
      if (!m[1].startsWith("&") && outside(m[1], cwd)) return { block: true, reason: `writing to ${m[1]} is outside your worktree (scratch files go in .crew-scratch/)` };
    }
    for (const seg of command.split(/&&|\|\||[;|\n()`]|\$\(/)) {
      const reason = checkSegment(seg, cwd);
      if (reason) return { block: true, reason: `${reason}. If you need it, write NEEDS: <what> and stop.` };
    }
    return null;
  }
  if (toolName === "write" || toolName === "edit") {
    const p = input?.path ?? input?.file_path;
    if (outside(String(p ?? ""), cwd)) return { block: true, reason: `${p} is outside your worktree; only change files inside it` };
  }
  return null;
}
