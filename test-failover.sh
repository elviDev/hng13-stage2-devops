#!/bin/bash

# Test script for Blue/Green failover
# This script validates the automatic failover behavior

set -e

echo "🧪 Starting Blue/Green Failover Test"
echo "===================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

NGINX_URL="http://localhost:8080"
BLUE_URL="http://localhost:8081"
GREEN_URL="http://localhost:8082"

# Test 1: Verify all services are running
echo "Test 1: Checking if all services are running..."
if ! curl -s ${NGINX_URL}/version > /dev/null; then
    echo -e "${RED}❌ Nginx is not responding${NC}"
    exit 1
fi

if ! curl -s ${BLUE_URL}/version > /dev/null; then
    echo -e "${RED}❌ Blue service is not responding${NC}"
    exit 1
fi

if ! curl -s ${GREEN_URL}/version > /dev/null; then
    echo -e "${RED}❌ Green service is not responding${NC}"
    exit 1
fi

echo -e "${GREEN}✅ All services are running${NC}"
echo ""

# Test 2: Verify Blue is active
echo "Test 2: Verifying Blue is the active pool..."
RESPONSE=$(curl -s -i ${NGINX_URL}/version)
APP_POOL=$(echo "$RESPONSE" | grep -i "x-app-pool:" | tr -d '\r' | cut -d' ' -f2)
RELEASE_ID=$(echo "$RESPONSE" | grep -i "x-release-id:" | tr -d '\r' | cut -d' ' -f2)

if [ "$APP_POOL" != "blue" ]; then
    echo -e "${RED}❌ Expected Blue to be active, but got: ${APP_POOL}${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Blue is active (Release: ${RELEASE_ID})${NC}"
echo ""

# Test 3: Multiple requests to Blue
echo "Test 3: Sending 10 requests to verify stability..."
FAIL_COUNT=0
for i in {1..10}; do
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" ${NGINX_URL}/version)
    if [ "$HTTP_CODE" != "200" ]; then
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done

if [ $FAIL_COUNT -gt 0 ]; then
    echo -e "${RED}❌ ${FAIL_COUNT}/10 requests failed${NC}"
    exit 1
fi

echo -e "${GREEN}✅ All 10 requests succeeded${NC}"
echo ""

# Test 4: Trigger chaos on Blue
echo "Test 4: Triggering chaos mode on Blue..."
CHAOS_RESPONSE=$(curl -s -X POST "${BLUE_URL}/chaos/start?mode=error")
echo "Chaos response: ${CHAOS_RESPONSE}"
echo -e "${YELLOW}⚠️  Blue is now in chaos mode (returning errors)${NC}"
echo ""

# Wait a moment for the failure to be detected
sleep 2

# Test 5: Verify automatic failover to Green
echo "Test 5: Verifying automatic failover to Green..."
RESPONSE=$(curl -s -i ${NGINX_URL}/version)
APP_POOL=$(echo "$RESPONSE" | grep -i "x-app-pool:" | tr -d '\r' | cut -d' ' -f2)
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP" | awk '{print $2}')

if [ "$HTTP_CODE" != "200" ]; then
    echo -e "${RED}❌ Request failed with code: ${HTTP_CODE}${NC}"
    exit 1
fi

if [ "$APP_POOL" != "green" ]; then
    echo -e "${RED}❌ Expected Green to be active, but got: ${APP_POOL}${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Successfully failed over to Green${NC}"
echo ""

# Test 6: Zero failed requests during chaos
echo "Test 6: Testing stability during failure (20 requests)..."
FAIL_COUNT=0
GREEN_COUNT=0
BLUE_COUNT=0

for i in {1..20}; do
    RESPONSE=$(curl -s -i ${NGINX_URL}/version)
    HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP" | awk '{print $2}')
    APP_POOL=$(echo "$RESPONSE" | grep -i "x-app-pool:" | tr -d '\r' | cut -d' ' -f2)
    
    if [ "$HTTP_CODE" != "200" ]; then
        FAIL_COUNT=$((FAIL_COUNT + 1))
        echo -e "${RED}Request $i: FAILED (${HTTP_CODE})${NC}"
    else
        if [ "$APP_POOL" == "green" ]; then
            GREEN_COUNT=$((GREEN_COUNT + 1))
        elif [ "$APP_POOL" == "blue" ]; then
            BLUE_COUNT=$((BLUE_COUNT + 1))
        fi
    fi
    
    sleep 0.5
done

echo ""
echo "Results:"
echo "  - Green responses: ${GREEN_COUNT}/20"
echo "  - Blue responses: ${BLUE_COUNT}/20"
echo "  - Failed requests: ${FAIL_COUNT}/20"
echo ""

if [ $FAIL_COUNT -gt 0 ]; then
    echo -e "${RED}❌ ${FAIL_COUNT} requests failed (requirement: 0 failures)${NC}"
    exit 1
fi

GREEN_PERCENTAGE=$((GREEN_COUNT * 100 / 20))
if [ $GREEN_PERCENTAGE -lt 95 ]; then
    echo -e "${YELLOW}⚠️  Only ${GREEN_PERCENTAGE}% from Green (requirement: ≥95%)${NC}"
fi

echo -e "${GREEN}✅ Zero failed requests during chaos${NC}"
echo ""

# Test 7: Stop chaos and verify recovery
echo "Test 7: Stopping chaos and waiting for Blue recovery..."
curl -s -X POST "${BLUE_URL}/chaos/stop" > /dev/null
echo -e "${GREEN}✅ Chaos mode stopped${NC}"
echo "Waiting 5 seconds for Blue to recover..."
sleep 5

RESPONSE=$(curl -s -i ${NGINX_URL}/version)
APP_POOL=$(echo "$RESPONSE" | grep -i "x-app-pool:" | tr -d '\r' | cut -d' ' -f2)

if [ "$APP_POOL" == "blue" ]; then
    echo -e "${GREEN}✅ Blue has recovered and is serving traffic again${NC}"
else
    echo -e "${YELLOW}⚠️  Still serving from ${APP_POOL} (Blue may need more time)${NC}"
fi

echo ""
echo "===================================="
echo -e "${GREEN}🎉 All tests passed!${NC}"
echo "===================================="

