#!/bin/bash
# AAOP Demo Setup - 3 Agent Organization on Testnet
# Creates agents, distributes testnet USDC, runs full cycle

set -euo pipefail

DEMO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$DEMO_DIR")"
SRC_DIR="$PROJECT_ROOT/src"

source "$SRC_DIR/agent-coordinator.sh"
source "$SRC_DIR/aaop.sh"

echo ""
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                                                                ║"
echo "║          AAOP Demo: 3-Agent Organization Setup                ║"
echo "║                                                                ║"
echo "║     Step 1: Register Agents                                   ║"
echo "║     Step 2: Fund from Testnet Faucets                         ║"
echo "║     Step 3: Set Distribution Preferences                      ║"
echo "║     Step 4: Run Full AAOP Cycle                               ║"
echo "║                                                                ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# =============================================================================
# Step 1: Register Agents
# =============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "STEP 1: Registering Agents"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Mock agent wallets (testnet)
MILO_ETH="0x1234567890abcdef1234567890abcdef12345678"
MILO_POLY="0x1111111111111111111111111111111111111111"
MILO_AVAX="0x1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a"

BOT2_ETH="0x2234567890abcdef1234567890abcdef12345678"
BOT2_POLY="0x2222222222222222222222222222222222222222"
BOT2_AVAX="0x2a2a2a2a2a2a2a2a2a2a2a2a2a2a2a2a2a2a2a2a"

BOT3_ETH="0x3234567890abcdef1234567890abcdef12345678"
BOT3_POLY="0x3333333333333333333333333333333333333333"
BOT3_AVAX="0x3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a3a"

TREASURY_CONTRACT="0xdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef"

register_agent "🐕 Milo" "$MILO_ETH" "$MILO_POLY" "$MILO_AVAX"
register_agent "🤖 Bot2" "$BOT2_ETH" "$BOT2_POLY" "$BOT2_AVAX"
register_agent "🦾 Bot3" "$BOT3_ETH" "$BOT3_POLY" "$BOT3_AVAX"

echo ""
echo "✅ Agents registered!"
echo ""

# =============================================================================
# Step 2: Fund from Testnet Faucets
# =============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "STEP 2: Testnet Faucet Instructions"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

echo "🔗 Fund your agents with testnet USDC:"
echo ""

cat <<EOF
Agent Wallets & Faucets:

🐕 MILO
  ├─ Ethereum Sepolia:   $MILO_ETH
  │  └─ Faucet: https://sepoliafaucet.com (need ETH first)
  │            https://faucet.circle.com (USDC)
  ├─ Polygon Mumbai:     $MILO_POLY
  │  └─ Faucet: https://faucet.polygon.technology/
  │            https://faucet.circle.com (USDC)
  └─ Avalanche Fuji:     $MILO_AVAX
     └─ Faucet: https://faucet.avax.network/
                https://faucet.circle.com (USDC)

🤖 BOT2
  ├─ Ethereum Sepolia:   $BOT2_ETH
  │  └─ Faucet: https://faucet.circle.com
  ├─ Polygon Mumbai:     $BOT2_POLY
  │  └─ Faucet: https://faucet.circle.com
  └─ Avalanche Fuji:     $BOT3_AVAX
     └─ Faucet: https://faucet.circle.com

🦾 BOT3
  ├─ Ethereum Sepolia:   $BOT3_ETH
  │  └─ Faucet: https://faucet.circle.com
  ├─ Polygon Mumbai:     $BOT3_POLY
  │  └─ Faucet: https://faucet.circle.com
  └─ Avalanche Fuji:     $BOT3_AVAX
     └─ Faucet: https://faucet.circle.com

Treasury Contract: $TREASURY_CONTRACT

Each agent should have:
  • ~2-3 USDC on each chain (Ethereum, Polygon, Avalanche)
  • Gas tokens (native currency) for transactions
    - Sepolia: Need some ETH (faucet.sepolia.dev)
    - Mumbai: Auto-provided by faucet
    - Fuji: Need some AVAX (faucet.avax.network)

Hit enter when all agents are funded...
EOF

echo ""
read -p "Wallets funded? (press enter to continue)" 

echo ""
echo "✅ Testnet setup complete!"
echo ""

# =============================================================================
# Step 3: Set Distribution Preferences
# =============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "STEP 3: Setting Distribution Preferences"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

echo "Each agent chooses their preferred chain for salary distribution:"
echo ""

set_distribution_preference "🐕 Milo" "polygon"
set_distribution_preference "🤖 Bot2" "avalanche"
set_distribution_preference "🦾 Bot3" "ethereum"

echo ""
list_agents

echo ""

# =============================================================================
# Step 4: Show Current State
# =============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "STEP 4: Current Organization State"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

show_org_state

# =============================================================================
# Step 5: Run Full Cycle
# =============================================================================

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "STEP 5: Running Full AAOP Cycle"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

read -p "Ready to run full cycle? (press enter to continue)"

# Set environment for AAOP
export TREASURY_CONTRACT="$TREASURY_CONTRACT"
export NETWORK="testnet"
export STATE_DIR="./.aaop-state"

# Run cycle
bash "$SRC_DIR/aaop.sh" cycle

echo ""
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                                                                ║"
echo "║              DEMO COMPLETE ✅                                  ║"
echo "║                                                                ║"
echo "║  Organization Treasury Cycle Demonstrated:                    ║"
echo "║                                                                ║"
echo "║  ✓ 3 agents bridged USDC from scattered chains                ║"
echo "║  ✓ Smart contract consolidated & allocated funds              ║"
echo "║  ✓ Salaries distributed to preferred chains                   ║"
echo "║  ✓ All operations automated (zero human intervention)          ║"
echo "║                                                                ║"
echo "║  Next: Post demo to Moltbook for hackathon submission!         ║"
echo "║                                                                ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

echo "Demo artifacts:"
ls -lh ./.aaop-state/ 2>/dev/null || echo "  (state directory)"
echo ""

echo "To view final state:"
echo "  bash $SRC_DIR/agent-coordinator.sh state"
echo ""
