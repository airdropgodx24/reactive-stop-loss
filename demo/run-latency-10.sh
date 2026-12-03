#!/usr/bin/env bash
# 10-run latency measurement on the mock-oracle path (testnet only).
# Each run: reset() on Lasna -> setPrice($85) on Base Sepolia -> wait for
# execution -> record lastLatency(). All hashes saved to demo/latency-runs.csv.
set -u
cd ~/workspace/reactive-omni
set -a; . ./.env; set +a
CAST=~/.foundry/bin/cast
ORACLE=0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf
REACTIVE=0x57F4Caf39edb5238806B0dA35eD798c953F83Bcf
EXECUTOR=0xe152003D081E41382C89b72a0a84457891b8E554
BS=https://sepolia.base.org
LAS=https://lasna-rpc.rnk.dev/
D=demo
mkdir -p $D/latency
CSV=$D/latency-runs.csv
echo "run,reset_tx,origin_tx,origin_block,latency_s,executed_price,execution_count" > $CSV

txof() { grep -E '^transactionHash' "$1" | awk '{print $2}'; }
numof() { grep -oE '^[0-9]+' "$1" | head -1; }

BASE_COUNT=$(timeout 60 $CAST call $EXECUTOR 'executionCount()(uint256)' --rpc-url $BS | grep -oE '^[0-9]+' | head -1)
echo "starting executionCount: $BASE_COUNT" | tee $D/latency/run-log.txt

for i in $(seq 1 10); do
  echo "=== run $i/10 $(date -u '+%H:%M:%S UTC') ===" | tee -a $D/latency/run-log.txt
  timeout 120 $CAST send $REACTIVE 'reset()' --rpc-url $LAS --private-key $PRIVATE_KEY > $D/latency/run$i-reset.txt 2>&1
  RESET_TX=$(txof $D/latency/run$i-reset.txt)
  timeout 120 $CAST send $ORACLE 'setPrice(uint256)' 8500000000 --rpc-url $BS --private-key $PRIVATE_KEY > $D/latency/run$i-origin.txt 2>&1
  ORIGIN_TX=$(txof $D/latency/run$i-origin.txt)
  ORIGIN_BLOCK=$(grep -E '^blockNumber' $D/latency/run$i-origin.txt | awk '{print $2}')
  WANT=$((BASE_COUNT + i))
  GOT=""
  for p in $(seq 1 18); do
    GOT=$(timeout 60 $CAST call $EXECUTOR 'executionCount()(uint256)' --rpc-url $BS 2>/dev/null | grep -oE '^[0-9]+' | head -1)
    [ "$GOT" = "$WANT" ] && break
    sleep 5
  done
  timeout 60 $CAST call $EXECUTOR 'lastLatency()(uint256)' --rpc-url $BS > $D/latency/run$i-latency.txt 2>&1
  timeout 60 $CAST call $EXECUTOR 'executedPrice()(uint256)' --rpc-url $BS > $D/latency/run$i-price.txt 2>&1
  LAT=$(numof $D/latency/run$i-latency.txt)
  PRICE=$(numof $D/latency/run$i-price.txt)
  echo "$i,$RESET_TX,$ORIGIN_TX,$ORIGIN_BLOCK,$LAT,$PRICE,$GOT" >> $CSV
  echo "run $i: origin=$ORIGIN_TX block=$ORIGIN_BLOCK latency=${LAT}s count=$GOT" | tee -a $D/latency/run-log.txt
done

echo "=== collecting loop logs ===" | tee -a $D/latency/run-log.txt
FIRST_BLOCK=$(sed -n 2p $CSV | cut -d, -f4)
timeout 120 $CAST logs --rpc-url $BS --from-block $FIRST_BLOCK --to-block latest --address $EXECUTOR 'StopLossExecuted(address,uint256,uint256,uint256)' > $D/latency/executor-logs.txt 2>&1 || true
HEAD=$(timeout 60 $CAST block-number --rpc-url $LAS)
timeout 120 $CAST logs --rpc-url $LAS --from-block $((HEAD-6000)) --to-block latest --address $REACTIVE 'StopLossTriggered(uint256,uint256,uint256,uint256)' > $D/latency/reactive-logs.txt 2>&1 || true
echo "done" | tee -a $D/latency/run-log.txt
cat $CSV
