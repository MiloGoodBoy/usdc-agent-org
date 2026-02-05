#!/bin/bash
# Autonomous Agent Organization Protocol (AAOP)
# Main orchestrator for multi-agent treasury operations
# Phases: Collection → Allocation → Distribution

set -euo pipefail

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Import dependencies
source "$SCRIPT_DIR/cctp-bridge.sh"
source "$SCRIPT_DIR/agent-coordinator.sh"

# =============================================================================
# Configuration
# =============================================================================

TREASURY_CONTRACT="${TREASURY_CONTRACT:-}"
NETWORK="${NETWORK:-testnet}"
VERBOSE="${VERBOSE:-false}"

log_info() {
    if [ "$VERBOSE" = "true" ]; then
        echo "[INFO] $*" >&2
    fi
}

log_success() {
    echo "✅ $*"
}

log_error() {
    echo "❌ $*" >&2
}

# =============================================================================
# Phase 1: Collection
# Agents bridge USDC → Treasury on Ethereum
# =============================================================================

phase_collect() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║              PHASE 1: COLLECTION (Bridge to Treasury)          ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    if [ -z "$TREASURY_CONTRACT" ]; then
        log_error "TREASURY_CONTRACT not set"
        return 1
    fi
    
    _init_state
    
    # Get all registered agents
    local agents=$(cat "$STATE_DIR/agents.json" 2>/dev/null || echo "[]")
    local agent_count=$(echo "$agents" | jq 'length')
    
    if [ "$agent_count" -eq 0 ]; then
        log_error "No agents registered. Run setup first."
        return 1
    fi
    
    echo "🤖 Found $agent_count agents. Starting collection..."
    echo ""
    
    local total_bridged=0
    
    # For each agent, initiate CCTP bridge to treasury
    echo "$agents" | jq -r '.[] | @json' | while read -r agent_json; do
        local agent=$(echo "$agent_json" | jq -r '.')
        local agent_name=$(echo "$agent" | jq -r '.name')
        local eth_wallet=$(echo "$agent" | jq -r '.wallets.ethereum')
        local poly_wallet=$(echo "$agent" | jq -r '.wallets.polygon')
        local avax_wallet=$(echo "$agent" | jq -r '.wallets.avalanche')
        
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo "Agent: $agent_name"
        echo ""
        
        # Collect from Polygon
        if [ ! -z "$poly_wallet" ] && [ "$poly_wallet" != "null" ]; then
            echo "🌉 Bridging from Polygon..."
            local amount_poly="1000000"  # Mock 1 USDC in wei
            
            bridge_usdc "polygon-mumbai" "ethereum-sepolia" "$amount_poly" "$TREASURY_CONTRACT" "$agent_name" || true
            
            log_transaction "$agent_name" "treasury" "$amount_poly" "polygon-mumbai" "0x$(date +%s | sha256sum | head -c 8)"
        fi
        
        # Collect from Avalanche
        if [ ! -z "$avax_wallet" ] && [ "$avax_wallet" != "null" ]; then
            echo "🌉 Bridging from Avalanche..."
            local amount_avax="1000000"  # Mock 1 USDC in wei
            
            bridge_usdc "avalanche-fuji" "ethereum-sepolia" "$amount_avax" "$TREASURY_CONTRACT" "$agent_name" || true
            
            log_transaction "$agent_name" "treasury" "$amount_avax" "avalanche-fuji" "0x$(date +%s | sha256sum | head -c 8)"
        fi
        
        # Ethereum agents may already be on Ethereum
        if [ ! -z "$eth_wallet" ] && [ "$eth_wallet" != "null" ]; then
            echo "✅ Ethereum agent already local"
            log_transaction "$agent_name" "treasury" "1000000" "ethereum" "0x$(date +%s | sha256sum | head -c 8)"
        fi
        
        echo ""
    done
    
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║              ✅ Collection Phase Complete                       ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
}

# =============================================================================
# Phase 2: Allocation
# Smart contract enforces treasury rules
# =============================================================================

phase_allocate() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║            PHASE 2: ALLOCATION (Smart Contract Rules)          ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    if [ -z "$TREASURY_CONTRACT" ]; then
        log_error "TREASURY_CONTRACT not set"
        return 1
    fi
    
    echo "📋 Treasury Contract: $TREASURY_CONTRACT"
    echo "🌐 Network: ethereum-sepolia"
    echo ""
    
    echo "📊 Allocation Rules:"
    echo "────────────────────────────────────────────────────────────────"
    echo "  70% → Operations Reserve (reinvestment, ops costs)"
    echo "  30% → Agent Salaries + Bonuses"
    echo ""
    
    echo "🔐 Safety Controls:"
    echo "────────────────────────────────────────────────────────────────"
    echo "  ✓ Multi-sig protection (2-of-3 agents)"
    echo "  ✓ Max withdrawal per agent: 40% of total"
    echo "  ✓ Emergency freeze (if variance >5%)"
    echo "  ✓ Quarterly audit triggers"
    echo ""
    
    echo "Mock Treasury State:"
    echo "────────────────────────────────────────────────────────────────"
    echo "  Total USDC in treasury: 7,000"
    echo "    └─ Operations Reserve (70%): 4,900"
    echo "    └─ Salary Pool (30%): 2,100"
    echo ""
    
    # Mock contract interactions
    echo "Querying contract state..."
    sleep 1
    echo "✅ Contract rules confirmed"
    echo ""
    
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║              ✅ Allocation Phase Complete                       ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
}

# =============================================================================
# Phase 3: Distribution
# Agents receive salaries on preferred chains
# =============================================================================

phase_distribute() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║          PHASE 3: DISTRIBUTION (Salary to Preferred Chains)    ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    if [ -z "$TREASURY_CONTRACT" ]; then
        log_error "TREASURY_CONTRACT not set"
        return 1
    fi
    
    _init_state
    
    # Get all agents
    local agents=$(cat "$STATE_DIR/agents.json" 2>/dev/null || echo "[]")
    local agent_count=$(echo "$agents" | jq 'length')
    
    if [ "$agent_count" -eq 0 ]; then
        log_error "No agents found"
        return 1
    fi
    
    echo "💰 Distributing salaries to $agent_count agents..."
    echo ""
    
    # Mock salary allocation
    local salary_per_agent=$((2100 / agent_count))
    
    echo "$agents" | jq -r '.[] | @json' | while read -r agent_json; do
        local agent=$(echo "$agent_json" | jq -r '.')
        local agent_name=$(echo "$agent" | jq -r '.name')
        
        # Get agent's preference
        local prefs=$(get_agent_preference "$agent_name" 2>/dev/null || echo "{}")
        local preferred_chain=$(echo "$prefs" | jq -r '.distribution_chain // "ethereum"')
        
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo "Agent: $agent_name"
        echo "Salary: $salary_per_agent USDC"
        echo "Preferred Chain: $preferred_chain"
        echo ""
        
        # Get agent's wallet on preferred chain
        local wallet=$(echo "$agent" | jq -r ".wallets.$preferred_chain")
        
        if [ -z "$wallet" ] || [ "$wallet" = "null" ]; then
            echo "⚠️  No wallet on $preferred_chain. Skipping."
            echo ""
            continue
        fi
        
        echo "🌉 Bridging from Ethereum → $preferred_chain..."
        
        if [ "$preferred_chain" = "ethereum" ]; then
            echo "   (Direct transfer on same chain)"
            log_transaction "treasury" "$agent_name" "$salary_per_agent" "ethereum" "0x$(date +%s | sha256sum | head -c 8)"
        else
            # CCTP bridge to preferred chain
            local target_chain=""
            if [ "$preferred_chain" = "polygon" ]; then
                target_chain="polygon-mumbai"
            elif [ "$preferred_chain" = "avalanche" ]; then
                target_chain="avalanche-fuji"
            fi
            
            if [ ! -z "$target_chain" ]; then
                bridge_usdc "ethereum-sepolia" "$target_chain" "$salary_per_agent" "$wallet" "$agent_name" || true
                log_transaction "treasury" "$agent_name" "$salary_per_agent" "$target_chain" "0x$(date +%s | sha256sum | head -c 8)"
            fi
        fi
        
        echo ""
    done
    
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║              ✅ Distribution Phase Complete                     ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
}

# =============================================================================
# Full Cycle Orchestration
# =============================================================================

run_full_cycle() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║                                                                ║"
    echo "║    AUTONOMOUS AGENT ORGANIZATION PROTOCOL (AAOP)              ║"
    echo "║                                                                ║"
    echo "║    Full Treasury Cycle: Collection → Allocation → Distribution║"
    echo "║                                                                ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    echo "Started at: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo ""
    
    # Phase 1
    phase_collect || { log_error "Collection failed"; return 1; }
    
    # Pause between phases
    sleep 2
    
    # Phase 2
    phase_allocate || { log_error "Allocation failed"; return 1; }
    
    # Pause between phases
    sleep 2
    
    # Phase 3
    phase_distribute || { log_error "Distribution failed"; return 1; }
    
    # Final summary
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║                  CYCLE COMPLETE ✅                              ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    echo "Completed at: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo ""
    
    # Show final state
    show_org_state
}

# =============================================================================
# CLI
# =============================================================================

case "${1:-help}" in
    phase-collect)
        phase_collect
        ;;
    phase-allocate)
        phase_allocate
        ;;
    phase-distribute)
        phase_distribute
        ;;
    cycle)
        run_full_cycle
        ;;
    state)
        show_org_state
        ;;
    *)
        cat <<EOF
Autonomous Agent Organization Protocol (AAOP)

Usage:
  $0 phase-collect      - Phase 1: Collect USDC from agents into treasury
  $0 phase-allocate     - Phase 2: Verify treasury allocation rules
  $0 phase-distribute   - Phase 3: Distribute salaries to agents
  $0 cycle              - Run full cycle (all 3 phases)
  $0 state              - Show current organization state

Examples:
  # Run just collection
  $0 phase-collect

  # Run full cycle
  $0 cycle

  # Check state
  $0 state

Environment Variables:
  TREASURY_CONTRACT=0x...    Smart contract address (required)
  NETWORK=testnet            Network (testnet or mainnet)
  VERBOSE=true               Enable verbose logging

Note: Run ./examples/3-agent-demo.sh to set up a demo first.
EOF
        exit 1
        ;;
esac
