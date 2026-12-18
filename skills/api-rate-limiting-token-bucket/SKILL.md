---
name: api-rate-limiting-token-bucket
description: >-
  Use when: Protecting public APIs, login/OTP endpoints, and expensive compute routes from abuse, scraping, and noisy-neighbor exhaustion. Builds distributed, low-latency API rate limiters using atomic Redis Lua scripts, token bucket or sliding-window algorithms, and standard RateLimit response headers. Produces: Atomic Redis Lua script for token bucket / sliding window rate limiting. | Kích hoạt khi cần: Giới hạn Lưu lượng Phân tán với Token Bucket và Sliding Windows - Xây dựng bộ giới hạn lưu lượng API phân tán độ trễ thấp bằng Redis Lua scripts nguyên tử, thuật toán token bucket hoặc sliding-window và header phản hồi RateLimit chuẩn..
---

# Distributed Rate Limiting with Token Bucket and Sliding Windows (Giới hạn Lưu lượng Phân tán với Token Bucket và Sliding Windows)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Backend & API Architecture | **Repository:** `vbc-official/api-rate-limiting-token-bucket`
> **VI Summary:** Xây dựng bộ giới hạn lưu lượng API phân tán độ trễ thấp bằng Redis Lua scripts nguyên tử, thuật toán token bucket hoặc sliding-window và header phản hồi RateLimit chuẩn.

## 1. When to Use / Khi nào kích hoạt
- Protecting public APIs, login/OTP endpoints, and expensive compute routes from abuse, scraping, and noisy-neighbor exhaustion.
- Enforcing tiered subscription quotas (Free, Pro, Enterprise) across multiple stateless API instances.
- Implementing graceful backpressure with machine-readable retry headers.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Atomic check-and-decrement: execute rate-limit state updates in a single Redis Lua script to eliminate race conditions across instances.
- Multi-dimensional keys: rate limit by the right identity (authenticated tenant/user ID, API key, IP + route) rather than IP alone.
- Fail-open vs fail-closed by sensitivity: fail-open on Redis outage for general read APIs, fail-closed for high-risk endpoints like OTP/password reset.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Limit Tiers** | Requests per second/minute/hour and burst capacity per plan or route sensitivity. |
| **Identity Extractors** | How callers are identified (API key, JWT sub/tenant_id, or trusted X-Forwarded-For IP). |
| **Redis Topology** | Single Redis, Sentinel, or Cluster setup and acceptable network latency budget (< 2ms). |
| **Failure Mode** | Fail-open (allow with alert) or fail-closed (503) policy when Redis is unreachable. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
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

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- Token Bucket refill: tokens = min(capacity, prev_tokens + (now - last_ts) * refill_rate); allow if tokens >= cost.
- Sliding Window approximation: weighted_count = prev_window_count * (1 - elapsed_ratio) + curr_window_count.
- Always set PEXPIRE on rate-limit keys to prevent unbounded Redis memory growth.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Using Fixed Window counters alone, allowing 2x traffic spikes right across minute boundaries (for example, 100 reqs at 12:00:59 and 100 at 12:01:00).
- [!] Trusting raw X-Forwarded-For headers from untrusted internet clients, allowing trivial IP spoofing to bypass limits.
- [!] Performing GET then INCR in separate Redis calls, causing race conditions under high concurrency.

### Verification Checklist
- [ ] Atomic Redis Lua script for token bucket / sliding window rate limiting.
- [ ] Middleware extracting verified caller identity and injecting RateLimit-* and Retry-After headers.
- [ ] Configurable fail-open/fail-closed circuit breaker for Redis outages.
- [ ] Load test verifying distributed accuracy and 429 response format.
