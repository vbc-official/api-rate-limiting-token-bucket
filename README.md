# Distributed Rate Limiting with Token Bucket and Sliding Windows (Giới hạn Lưu lượng Phân tán với Token Bucket và Sliding Windows)

> **Category / Danh mục:** Backend & API Architecture | **Repository:** `vbc-official/api-rate-limiting-token-bucket` | **License:** MIT

- **EN:** Builds distributed, low-latency API rate limiters using atomic Redis Lua scripts, token bucket or sliding-window algorithms, and standard RateLimit response headers.
- **VI:** **Giới hạn Lưu lượng Phân tán với Token Bucket và Sliding Windows** - Xây dựng bộ giới hạn lưu lượng API phân tán độ trễ thấp bằng Redis Lua scripts nguyên tử, thuật toán token bucket hoặc sliding-window và header phản hồi RateLimit chuẩn.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **Distributed Rate Limiting with Token Bucket and Sliding Windows** (**Giới hạn Lưu lượng Phân tán với Token Bucket và Sliding Windows**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Protecting public APIs, login/OTP endpoints, and expensive compute routes from abuse, scraping, and noisy-neighbor exhaustion.
- Enforcing tiered subscription quotas (Free, Pro, Enterprise) across multiple stateless API instances.
- Implementing graceful backpressure with machine-readable retry headers.

**Sample Prompts (EN / VI):**
- *"Use `api-rate-limiting-token-bucket` to execute Distributed Rate Limiting with Token Bucket and Sliding Windows for my current project."*
- *"Áp dụng skill `api-rate-limiting-token-bucket` (Giới hạn Lưu lượng Phân tán với Token Bucket và Sliding Windows) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for Distributed Rate Limiting with Token Bucket and Sliding Windows."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Atomic check-and-decrement: execute rate-limit state updates in a single Redis Lua script to eliminate race conditions across instances.
- Multi-dimensional keys: rate limit by the right identity (authenticated tenant/user ID, API key, IP + route) rather than IP alone.
- Fail-open vs fail-closed by sensitivity: fail-open on Redis outage for general read APIs, fail-closed for high-risk endpoints like OTP/password reset.

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Limit Tiers** | Requests per second/minute/hour and burst capacity per plan or route sensitivity. |
| **Identity Extractors** | How callers are identified (API key, JWT sub/tenant_id, or trusted X-Forwarded-For IP). |
| **Redis Topology** | Single Redis, Sentinel, or Cluster setup and acceptable network latency budget (< 2ms). |
| **Failure Mode** | Fail-open (allow with alert) or fail-closed (503) policy when Redis is unreachable. |

**Sample JSON Payload (`input.json`):**
```json
{
  "Limit Tiers": "<Requests per second/minute/hour and burst capaci>",
  "Identity Extractors": "<How callers are identified (API key, JWT sub/ten>",
  "Redis Topology": "<Single Redis, Sentinel, or Cluster setup and acc>",
  "Failure Mode": "<Fail-open (allow with alert) or fail-closed (503>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

### Step 1: Select Algorithm per Route Class
  - Use Token Bucket (refill rate + burst capacity) for general APIs that allow short legitimate traffic bursts.
  - Use Sliding Window Log or Sliding Window Counter for strict auth, OTP, and billing endpoints where boundary bursts are unacceptable.

### Step 2: Write Atomic Redis Lua Script
  - Implement the token-bucket or sliding-window calculation in a single Lua script using Redis TIME or server-passed monotonic timestamps.
  - Return [allowed (0/1), remaining_tokens, reset_after_seconds, retry_after_seconds] in one round trip.

### Step 3: Emit Standard RateLimit Headers
  - Attach IETF-aligned headers (RateLimit-Limit, RateLimit-Remaining, RateLimit-Reset) on all responses.
  - Return HTTP 429 Too Many Requests with Retry-After header and an RFC 9457 error body when exhausted.

### Step 4: Harden IP Extraction and Key Partitioning
  - Configure trusted proxy hops so X-Forwarded-For cannot be spoofed by attackers sending fake headers.
  - Hash or namespace keys cleanly (rl:{route}:{tier}:{identity}) and set key TTL equal to full refill window so idle keys expire.

### Step 5: Test Concurrency and Redis Degradation
  - Run parallel load tests against multiple API replicas to verify exact enforcement without over-admission.
  - Simulate Redis timeout/disconnect and verify configured fail-open/fail-closed behavior and circuit-breaker fallback.

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- Token Bucket refill: tokens = min(capacity, prev_tokens + (now - last_ts) * refill_rate); allow if tokens >= cost.
- Sliding Window approximation: weighted_count = prev_window_count * (1 - elapsed_ratio) + curr_window_count.
- Always set PEXPIRE on rate-limit keys to prevent unbounded Redis memory growth.

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Using Fixed Window counters alone, allowing 2x traffic spikes right across minute boundaries (for example, 100 reqs at 12:00:59 and 100 at 12:01:00).
- [!] Trusting raw X-Forwarded-For headers from untrusted internet clients, allowing trivial IP spoofing to bypass limits.
- [!] Performing GET then INCR in separate Redis calls, causing race conditions under high concurrency.

### Verification Checklist
- [ ] Atomic Redis Lua script for token bucket / sliding window rate limiting.
- [ ] Middleware extracting verified caller identity and injecting RateLimit-* and Retry-After headers.
- [ ] Configurable fail-open/fail-closed circuit breaker for Redis outages.
- [ ] Load test verifying distributed accuracy and 429 response format.

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/api-rate-limiting-token-bucket.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\api-rate-limiting-token-bucket` (Windows) or `~/.gemini/config/plugins/api-rate-limiting-token-bucket` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/api-rate-limiting-token-bucket/` into `.agents/skills/api-rate-limiting-token-bucket` or `.claude/skills/api-rate-limiting-token-bucket`.

### Repository Layout / Cấu trúc tệp
```text
api-rate-limiting-token-bucket/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/api-rate-limiting-token-bucket/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
