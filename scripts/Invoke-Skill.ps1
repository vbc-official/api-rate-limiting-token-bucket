<#
.SYNOPSIS
PowerShell runner for standalone skill repository api-rate-limiting-token-bucket.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/api-rate-limiting-token-bucket'
)

$ErrorActionPreference = 'Stop'
$SkillId = '030'
$SkillSlug = 'api-rate-limiting-token-bucket'
$RepoUrl = 'https://github.com/vbc-official/api-rate-limiting-token-bucket.git'

$RequiredInputs = @(
    @{ Field = 'Limit Tiers'; Detail = 'Requests per second/minute/hour and burst capacity per plan or route sensitivity.' },
    @{ Field = 'Identity Extractors'; Detail = 'How callers are identified (API key, JWT sub/tenant_id, or trusted X-Forwarded-For IP).' },
    @{ Field = 'Redis Topology'; Detail = 'Single Redis, Sentinel, or Cluster setup and acceptable network latency budget (< 2ms).' },
    @{ Field = 'Failure Mode'; Detail = 'Fail-open (allow with alert) or fail-closed (503) policy when Redis is unreachable.' }
)
$Checklist = @(
    'Atomic Redis Lua script for token bucket / sliding window rate limiting.',
    'Middleware extracting verified caller identity and injecting RateLimit-* and Retry-After headers.',
    'Configurable fail-open/fail-closed circuit breaker for Redis outages.',
    'Load test verifying distributed accuracy and 429 response format.'
)

$WorkflowSteps = @(
    @{ Step = 'Select Algorithm per Route Class'; Actions = @('Use Token Bucket (refill rate + burst capacity) for general APIs that allow short legitimate traffic bursts.', 'Use Sliding Window Log or Sliding Window Counter for strict auth, OTP, and billing endpoints where boundary bursts are unacceptable.') },
    @{ Step = 'Write Atomic Redis Lua Script'; Actions = @('Implement the token-bucket or sliding-window calculation in a single Lua script using Redis TIME or server-passed monotonic timestamps.', 'Return [allowed (0/1), remaining_tokens, reset_after_seconds, retry_after_seconds] in one round trip.') },
    @{ Step = 'Emit Standard RateLimit Headers'; Actions = @('Attach IETF-aligned headers (RateLimit-Limit, RateLimit-Remaining, RateLimit-Reset) on all responses.', 'Return HTTP 429 Too Many Requests with Retry-After header and an RFC 9457 error body when exhausted.') },
    @{ Step = 'Harden IP Extraction and Key Partitioning'; Actions = @('Configure trusted proxy hops so X-Forwarded-For cannot be spoofed by attackers sending fake headers.', 'Hash or namespace keys cleanly (rl:{route}:{tier}:{identity}) and set key TTL equal to full refill window so idle keys expire.') },
    @{ Step = 'Test Concurrency and Redis Degradation'; Actions = @('Run parallel load tests against multiple API replicas to verify exact enforcement without over-admission.', 'Simulate Redis timeout/disconnect and verify configured fail-open/fail-closed behavior and circuit-breaker fallback.') }
)
$Rules = @(
    'Token Bucket refill: tokens = min(capacity, prev_tokens + (now - last_ts) * refill_rate); allow if tokens >= cost.',
    'Sliding Window approximation: weighted_count = prev_window_count * (1 - elapsed_ratio) + curr_window_count.',
    'Always set PEXPIRE on rate-limit keys to prevent unbounded Redis memory growth.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Distributed Rate Limiting with Token Bucket and Sliding Windows'
            Category = 'Backend & API Architecture'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
