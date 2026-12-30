// skill-butler 刷新脚本共用的小工具（launcher / worker）
import fs from "node:fs";

export function readJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, "utf8"));
  } catch {
    return null;
  }
}

export function logLine(logDir, logFile, scope, message, maxBytes = 256 * 1024) {
  try {
    fs.mkdirSync(logDir, { recursive: true });
    try {
      if (fs.statSync(logFile).size > maxBytes) fs.renameSync(logFile, logFile + ".1");
    } catch {}
    fs.appendFileSync(logFile, `[${new Date().toISOString()}] [${scope}] ${message}\n`);
  } catch {}
}
