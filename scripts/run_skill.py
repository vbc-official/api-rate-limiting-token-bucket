#!/usr/bin/env python3
"""Python runner and input validator for api-rate-limiting-token-bucket."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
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
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
