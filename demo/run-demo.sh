#!/usr/bin/env bash
# Reactive Stop-Loss — demo re-run (testnet only)
# reset() -> setPrice($100) -> setPrice($85) -> verify loop, capture everything.
set -u
cd ~/workspace/reactive-omni
set -a; . ./.env; set +a
CAST=~/.foundry/bin/cast
ORACLE=0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf
REACTIVE=0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf
EXECUTOR=0xe152003D081E41382C89b72a0a84457891b8E554
D=demo
mkdir -p $D
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S %Z')] $*" | tee -a $D/run-log.txt; }

: > $D/run-log.txt
log "=== Reactive Stop-Loss demo re-run ==="
log "Oracle (Base Sepolia):   $ORACLE"
log "Reactive (Lasna):        $REACTIVE"
log "Executor (Base Sepolia): $EXECUTOR"

log "--- state before ---"
$CAST call $ORACLE 'price()(uint256)' --rpc-url base_sepolia > $D/00-price-before.txt 2>&1
$CAST call $REACTIVE 'triggered()(bool)' --rpc-url lasna > $D/00-triggered-before.txt 2>&1
$CAST call $EXECUTOR 'executionCount()(uint256)' --rpc-url base_sepolia > $D/00-executioncount-before.txt 2>&1
log "price before: $(cat $D/00-price-before.txt)"
log "triggered before: $(cat $D/00-triggered-before.txt)"
log "executionCount before: $(cat $D/00-executioncount-before.txt)"

log "--- step 1: reset() on StopLossReactive (Lasna) ---"
$CAST send $REACTIVE 'reset()' --rpc-url lasna --private-key $PRIVATE_KEY > $D/01-reset-receipt.txt 2>&1
grep -E 'transactionHash|blockNumber|status' $D/01-reset-receipt.txt | tee -a $D/run-log.txt
RESET_TX=$(grep -oE '0x[0-9a-f]{64}' $D/01-reset-receipt.txt | head -1)
log "reset tx: $RESET_TX"
$CAST call $REACTIVE 'triggered()(bool)' --rpc-url lasna > $D/01-triggered-after-reset.txt 2>&1
log "triggered after reset: $(cat $D/01-triggered-after-reset.txt)"

log "--- step 2: setPrice(10000000000) = \$100.00, above the \$90 threshold (should NOT fire) ---"
$CAST send $ORACLE 'setPrice(uint256)' 10000000000 --rpc-url base_sepolia --private-key $PRIVATE_KEY > $D/02-setprice100-receipt.txt 2>&1
grep -E 'transactionHash|blockNumber|status' $D/02-setprice100-receipt.txt | tee -a $D/run-log.txt
SET100_TX=$(grep -oE '0x[0-9a-f]{64}' $D/02-setprice100-receipt.txt | head -1)
SET100_BLOCK=$($CAST receipt $SET100_TX --rpc-url base_sepolia 2>/dev/null | grep -E '^blockNumber' | awk '{print $2}')
log "setPrice(\$100) tx: $SET100_TX block: $SET100_BLOCK"
sleep 10
$CAST call $EXECUTOR 'executionCount()(uint256)' --rpc-url base_sepolia > $D/02-executioncount-after-100.txt 2>&1
log "executionCount after \$100 (expect unchanged): $(cat $D/02-executioncount-after-100.txt)"

log "--- step 3: setPrice(8500000000) = \$85.00, through the \$90 threshold (should FIRE) ---"
$CAST send $ORACLE 'setPrice(uint256)' 8500000000 --rpc-url base_sepolia --private-key $PRIVATE_KEY > $D/03-setprice85-receipt.txt 2>&1
grep -E 'transactionHash|blockNumber|status' $D/03-setprice85-receipt.txt | tee -a $D/run-log.txt
ORIGIN_TX=$(grep -oE '0x[0-9a-f]{64}' $D/03-setprice85-receipt.txt | head -1)
ORIGIN_BLOCK=$($CAST receipt $ORIGIN_TX --rpc-url base_sepolia 2>/dev/null | grep -E '^blockNumber' | awk '{print $2}')
log "origin tx: $ORIGIN_TX block: $ORIGIN_BLOCK"

log "--- step 4: poll executor until executionCount increments ---"
BEFORE=$(cat $D/00-executioncount-before.txt | grep -oE '^[0-9]+' | head -1)
for i in $(seq 1 30); do
  NOW=$($CAST call $EXECUTOR 'executionCount()(uint256)' --rpc-url base_sepolia 2>/dev/null | grep -oE '^[0-9]+' | head -1)
  log "poll $i: executionCount=$NOW (before=$BEFORE)"
  if [ "$NOW" -gt "$BEFORE" ]; then break; fi
  sleep 5
done
$CAST call $EXECUTOR 'executionCount()(uint256)' --rpc-url base_sepolia > $D/04-executioncount-after.txt 2>&1
$CAST call $EXECUTOR 'lastLatency()(uint256)' --rpc-url base_sepolia > $D/04-latency.txt 2>&1
$CAST call $EXECUTOR 'executedPrice()(uint256)' --rpc-url base_sepolia > $D/04-executedprice.txt 2>&1
$CAST call $REACTIVE 'triggerCount()(uint256)' --rpc-url lasna > $D/04-triggercount.txt 2>&1
log "executionCount after: $(cat $D/04-executioncount-after.txt)"
log "lastLatency: $(cat $D/04-latency.txt)"
log "executedPrice: $(cat $D/04-executedprice.txt)"
log "triggerCount: $(cat $D/04-triggercount.txt)"

log "--- step 5: locate the Lasna reactive tx and Base Sepolia callback tx ---"
# StopLossExecuted logs on Base Sepolia from origin block forward
$CAST logs --rpc-url base_sepolia --from-block $ORIGIN_BLOCK --to-block latest --address $EXECUTOR 'StopLossExecuted(address,uint256,uint256,uint256)' > $D/05-executor-logs.txt 2>&1 || true
# StopLossTriggered logs on Lasna: scan a wide recent window
LASNA_HEAD=$($CAST block-number --rpc-url lasna)
FROM=$((LASNA_HEAD - 3000))
$CAST logs --rpc-url lasna --from-block $FROM --to-block latest --address $REACTIVE 'StopLossTriggered(uint256,uint256,uint256,uint256)' > $D/05-reactive-logs.txt 2>&1 || true
log "executor logs saved ($(wc -l < $D/05-executor-logs.txt) lines), reactive logs saved ($(wc -l < $D/05-reactive-logs.txt) lines)"

log "=== done ==="
echo "ORIGIN_TX=$ORIGIN_TX"
echo "RESET_TX=$RESET_TX"
echo "SET100_TX=$SET100_TX"
