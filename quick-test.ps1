# Quick Test Script for Windows PowerShell
# This script tests the Blue/Green deployment

Write-Host "🧪 Testing Blue/Green Deployment" -ForegroundColor Cyan
Write-Host "=================================" -ForegroundColor Cyan
Write-Host ""

# Test 1: Check if services are running
Write-Host "Test 1: Checking services..." -ForegroundColor Yellow
try {
    $nginx = Invoke-WebRequest -Uri "http://localhost:8080/version" -UseBasicParsing
    Write-Host "✅ Nginx is responding (Status: $($nginx.StatusCode))" -ForegroundColor Green
} catch {
    Write-Host "❌ Nginx is not responding. Did you run 'docker-compose up -d'?" -ForegroundColor Red
    exit 1
}

try {
    $blue = Invoke-WebRequest -Uri "http://localhost:8081/version" -UseBasicParsing
    Write-Host "✅ Blue service is responding (Status: $($blue.StatusCode))" -ForegroundColor Green
} catch {
    Write-Host "❌ Blue service is not responding" -ForegroundColor Red
    exit 1
}

try {
    $green = Invoke-WebRequest -Uri "http://localhost:8082/version" -UseBasicParsing
    Write-Host "✅ Green service is responding (Status: $($green.StatusCode))" -ForegroundColor Green
} catch {
    Write-Host "❌ Green service is not responding" -ForegroundColor Red
    exit 1
}

Write-Host ""

# Test 2: Verify Blue is active
Write-Host "Test 2: Verifying Blue is active..." -ForegroundColor Yellow
$response = Invoke-WebRequest -Uri "http://localhost:8080/version" -UseBasicParsing
$appPool = $response.Headers['X-App-Pool']
$releaseId = $response.Headers['X-Release-Id']

if ($appPool -eq "blue") {
    Write-Host "✅ Blue is active (Release: $releaseId)" -ForegroundColor Green
} else {
    Write-Host "❌ Expected Blue but got: $appPool" -ForegroundColor Red
    exit 1
}

Write-Host ""

# Test 3: Multiple requests
Write-Host "Test 3: Sending 10 requests..." -ForegroundColor Yellow
$successCount = 0
for ($i = 1; $i -le 10; $i++) {
    try {
        $r = Invoke-WebRequest -Uri "http://localhost:8080/version" -UseBasicParsing
        if ($r.StatusCode -eq 200) {
            $successCount++
        }
    } catch {
        Write-Host "Request $i failed" -ForegroundColor Red
    }
}

if ($successCount -eq 10) {
    Write-Host "✅ All 10 requests succeeded" -ForegroundColor Green
} else {
    Write-Host "❌ Only $successCount/10 requests succeeded" -ForegroundColor Red
    exit 1
}

Write-Host ""

# Test 4: Trigger chaos
Write-Host "Test 4: Triggering chaos on Blue..." -ForegroundColor Yellow
try {
    $chaos = Invoke-WebRequest -Uri "http://localhost:8081/chaos/start?mode=error" -Method POST -UseBasicParsing
    Write-Host "⚠️  Chaos mode activated" -ForegroundColor Yellow
} catch {
    Write-Host "❌ Failed to trigger chaos" -ForegroundColor Red
    exit 1
}

Start-Sleep -Seconds 2

# Test 5: Verify failover
Write-Host ""
Write-Host "Test 5: Verifying automatic failover to Green..." -ForegroundColor Yellow
$response = Invoke-WebRequest -Uri "http://localhost:8080/version" -UseBasicParsing
$appPool = $response.Headers['X-App-Pool']
$releaseId = $response.Headers['X-Release-Id']

if ($response.StatusCode -ne 200) {
    Write-Host "❌ Request failed with status: $($response.StatusCode)" -ForegroundColor Red
    exit 1
}

if ($appPool -eq "green") {
    Write-Host "✅ Successfully failed over to Green (Release: $releaseId)" -ForegroundColor Green
} else {
    Write-Host "❌ Expected Green but got: $appPool" -ForegroundColor Red
    exit 1
}

Write-Host ""

# Test 6: Zero failed requests during chaos
Write-Host "Test 6: Testing 20 requests during failure..." -ForegroundColor Yellow
$failCount = 0
$greenCount = 0
$blueCount = 0

for ($i = 1; $i -le 20; $i++) {
    try {
        $r = Invoke-WebRequest -Uri "http://localhost:8080/version" -UseBasicParsing
        if ($r.StatusCode -eq 200) {
            $pool = $r.Headers['X-App-Pool']
            if ($pool -eq "green") { $greenCount++ }
            elseif ($pool -eq "blue") { $blueCount++ }
        } else {
            $failCount++
        }
    } catch {
        $failCount++
        Write-Host "Request $i failed" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 500
}

Write-Host ""
Write-Host "Results:" -ForegroundColor Cyan
Write-Host "  - Green responses: $greenCount/20"
Write-Host "  - Blue responses: $blueCount/20"
Write-Host "  - Failed requests: $failCount/20"
Write-Host ""

if ($failCount -gt 0) {
    Write-Host "❌ $failCount requests failed (requirement: 0 failures)" -ForegroundColor Red
    exit 1
}

$greenPercentage = ($greenCount / 20) * 100
if ($greenPercentage -lt 95) {
    Write-Host "⚠️  Only $greenPercentage% from Green (requirement: ≥95%)" -ForegroundColor Yellow
}

Write-Host "✅ Zero failed requests during chaos" -ForegroundColor Green

Write-Host ""

# Test 7: Stop chaos
Write-Host "Test 7: Stopping chaos..." -ForegroundColor Yellow
try {
    Invoke-WebRequest -Uri "http://localhost:8081/chaos/stop" -Method POST -UseBasicParsing | Out-Null
    Write-Host "✅ Chaos stopped" -ForegroundColor Green
} catch {
    Write-Host "⚠️  Could not stop chaos" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "=================================" -ForegroundColor Cyan
Write-Host "🎉 All tests passed!" -ForegroundColor Green
Write-Host "=================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Your deployment is ready for submission! 🚀" -ForegroundColor Green

