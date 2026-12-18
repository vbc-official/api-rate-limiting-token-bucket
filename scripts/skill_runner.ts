import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
  "id": "030",
  "slug": "api-rate-limiting-token-bucket",
  "title": "Distributed Rate Limiting with Token Bucket and Sliding Windows",
  "description": "Builds distributed, low-latency API rate limiters using atomic Redis Lua scripts, token bucket or sliding-window algorithms, and standard RateLimit response headers.",
  "category": "Backend & API Architecture",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Limit Tiers",
      "detail": "Requests per second/minute/hour and burst capacity per plan or route sensitivity."
    },
    {
      "field": "Identity Extractors",
      "detail": "How callers are identified (API key, JWT sub/tenant_id, or trusted X-Forwarded-For IP)."
    },
    {
      "field": "Redis Topology",
      "detail": "Single Redis, Sentinel, or Cluster setup and acceptable network latency budget (< 2ms)."
    },
    {
      "field": "Failure Mode",
      "detail": "Fail-open (allow with alert) or fail-closed (503) policy when Redis is unreachable."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Select Algorithm per Route Class",
      "actions": [
        "Use Token Bucket (refill rate + burst capacity) for general APIs that allow short legitimate traffic bursts.",
        "Use Sliding Window Log or Sliding Window Counter for strict auth, OTP, and billing endpoints where boundary bursts are unacceptable."
      ]
    },
    {
      "stepTitle": "Write Atomic Redis Lua Script",
      "actions": [
        "Implement the token-bucket or sliding-window calculation in a single Lua script using Redis TIME or server-passed monotonic timestamps.",
        "Return [allowed (0/1), remaining_tokens, reset_after_seconds, retry_after_seconds] in one round trip."
      ]
    },
    {
      "stepTitle": "Emit Standard RateLimit Headers",
      "actions": [
        "Attach IETF-aligned headers (RateLimit-Limit, RateLimit-Remaining, RateLimit-Reset) on all responses.",
        "Return HTTP 429 Too Many Requests with Retry-After header and an RFC 9457 error body when exhausted."
      ]
    },
    {
      "stepTitle": "Harden IP Extraction and Key Partitioning",
      "actions": [
        "Configure trusted proxy hops so X-Forwarded-For cannot be spoofed by attackers sending fake headers.",
        "Hash or namespace keys cleanly (rl:{route}:{tier}:{identity}) and set key TTL equal to full refill window so idle keys expire."
      ]
    },
    {
      "stepTitle": "Test Concurrency and Redis Degradation",
      "actions": [
        "Run parallel load tests against multiple API replicas to verify exact enforcement without over-admission.",
        "Simulate Redis timeout/disconnect and verify configured fail-open/fail-closed behavior and circuit-breaker fallback."
      ]
    }
  ],
  "rules": [
    "Token Bucket refill: tokens = min(capacity, prev_tokens + (now - last_ts) * refill_rate); allow if tokens >= cost.",
    "Sliding Window approximation: weighted_count = prev_window_count * (1 - elapsed_ratio) + curr_window_count.",
    "Always set PEXPIRE on rate-limit keys to prevent unbounded Redis memory growth."
  ],
  "pitfalls": [
    "Using Fixed Window counters alone, allowing 2x traffic spikes right across minute boundaries (for example, 100 reqs at 12:00:59 and 100 at 12:01:00).",
    "Trusting raw X-Forwarded-For headers from untrusted internet clients, allowing trivial IP spoofing to bypass limits.",
    "Performing GET then INCR in separate Redis calls, causing race conditions under high concurrency."
  ],
  "checklist": [
    "Atomic Redis Lua script for token bucket / sliding window rate limiting.",
    "Middleware extracting verified caller identity and injecting RateLimit-* and Retry-After headers.",
    "Configurable fail-open/fail-closed circuit breaker for Redis outages.",
    "Load test verifying distributed accuracy and 429 response format."
  ]
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
