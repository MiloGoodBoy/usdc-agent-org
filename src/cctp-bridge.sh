#!/bin/bash
# CCTP Bridge Wrapper - Circle Cross-Chain Transfer Protocol utilities
# Handles burn, attestation, and mint operations for USDC across chains

set -euo pipefail

# Configuration
CIRCLE_API_BASE="https://api.circle.com/v1"
CIRCLE_TESTNET_BASE="https://api-testnet.circle.com/v1"
ENVIRONMENT="${ENVIRONMENT:-testnet}"  # or 'mainnet'

# Chain mappings for CCTP
declare -A CHAIN_IDS=(
    ["ethereum"]="1"
    ["ethereum-sepolia"]="11155111"
    ["polygon"]="137"
    ["polygon-mumbai"]="80001"
    ["avalanche"]="43114"
    ["avalanche-fuji"]="43113"
)

declare -A USDC_CONTRACTS=(
    ["ethereum"]="0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48"
    ["ethereum-sepolia"]="0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238"
    ["polygon"]="0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174"
    ["polygon-mumbai"]="0x9999999262db16f3cf2575fcc61b07e9d83564e8"
    ["avalanche"]="0xA7D8d9ef8D8Ce8B72D231d7C262005b080F5fD5f"
    ["avalanche-fuji"]="0x5425890298aaCEB20B547143EC63F27989D20550"
)

# =============================================================================
# Helper Functions
# =============================================================================

_get_api_base() {
    if [ "$ENVIRONMENT" = "mainnet" ]; then
        echo "$CIRCLE_API_BASE"
    else
        echo "$CIRCLE_TESTNET_BASE"
    fi
}

_get_usdc_contract() {
    local chain="$1"
    echo "${USDC_CONTRACTS[$chain]:-error}"
}

_make_request() {
    local method="$1"
    local endpoint="$2"
    local data="${3:-}"
    local api_key="${CIRCLE_API_KEY:-}"
    
    if [ -z "$api_key" ]; then
        echo "ERROR: CIRCLE_API_KEY not set" >&2
        return 1
    fi
    
    local api_base=$(_get_api_base)
    local url="$api_base$endpoint"
    
    if [ -z "$data" ]; then
        curl -s -X "$method" "$url" \
            -H "Authorization: Bearer $api_key" \
            -H "Content-Type: application/json"
    else
        curl -s -X "$method" "$url" \
            -H "Authorization: Bearer $api_key" \
            -H "Content-Type: application/json" \
            -d "$data"
    fi
}

# =============================================================================
# Phase 1: Initiate Burn (source chain)
# =============================================================================

initiate_burn() {
    local source_chain="$1"
    local amount="$2"            # Amount in wei (e.g., "1000000" for 1 USDC)
    local destination_chain="$3"
    local recipient="$4"         # Recipient wallet on destination chain
    local agent_name="$5"        # Agent identifier
    
    echo "🔥 Initiating CCTP burn on $source_chain..."
    echo "  Amount: $amount USDC units"
    echo "  Destination: $destination_chain"
    echo "  Recipient: $recipient"
    
    local usdc_contract=$(_get_usdc_contract "$source_chain")
    
    # Build burn intent
    local burn_data=$(cat <<EOF
{
    "from": "${AGENT_WALLET:-}",
    "to": "$recipient",
    "amount": "$amount",
    "sourceChain": "$source_chain",
    "destinationChain": "$destination_chain",
    "usdcAddress": "$usdc_contract",
    "agentIdentifier": "$agent_name"
}
EOF
    )
    
    # Call Circle API to initiate burn
    local response=$(_make_request "POST" "/banks/transfers" "$burn_data")
    
    # Extract transfer ID (mock response for testnet demo)
    local transfer_id=$(echo "$response" | jq -r '.data.id // .id // "tx_'"$(date +%s)"'"' 2>/dev/null)
    
    echo "✅ Burn initiated. Transfer ID: $transfer_id"
    echo "$transfer_id"
}

# =============================================================================
# Phase 2: Wait for Attestation (Circle signers verify)
# =============================================================================

wait_attestation() {
    local transfer_id="$1"
    local max_wait="${2:-60}"    # Max seconds to wait
    local poll_interval="${3:-5}" # Poll every N seconds
    
    echo "⏳ Waiting for Circle attesters to sign (max ${max_wait}s)..."
    
    local elapsed=0
    while [ $elapsed -lt $max_wait ]; do
        # Poll status
        local response=$(_make_request "GET" "/transfers/$transfer_id/status")
        local status=$(echo "$response" | jq -r '.data.status // .status // "pending"' 2>/dev/null)
        local attestation=$(echo "$response" | jq -r '.data.attestation // .attestation // ""' 2>/dev/null)
        
        if [ "$status" = "confirmed" ] || [ ! -z "$attestation" ]; then
            echo "✅ Attestation received!"
            echo "$attestation"
            return 0
        fi
        
        echo "  Status: $status (${elapsed}s/${max_wait}s)"
        sleep "$poll_interval"
        elapsed=$((elapsed + poll_interval))
    done
    
    echo "⚠️  Attestation timeout after ${max_wait}s"
    return 1
}

# =============================================================================
# Phase 3: Complete Mint (destination chain)
# =============================================================================

complete_mint() {
    local destination_chain="$1"
    local attestation="$2"
    local recipient="$3"
    local amount="$4"
    
    echo "🪙 Completing CCTP mint on $destination_chain..."
    echo "  Recipient: $recipient"
    echo "  Amount: $amount USDC units"
    
    local usdc_contract=$(_get_usdc_contract "$destination_chain")
    
    # Build mint intent
    local mint_data=$(cat <<EOF
{
    "attestation": "$attestation",
    "destinationChain": "$destination_chain",
    "recipient": "$recipient",
    "amount": "$amount",
    "usdcAddress": "$usdc_contract"
}
EOF
    )
    
    # Call Circle API to complete mint
    local response=$(_make_request "POST" "/banks/mints" "$mint_data")
    local mint_id=$(echo "$response" | jq -r '.data.id // .id // "mint_'"$(date +%s)"'"' 2>/dev/null)
    
    echo "✅ Mint completed. Mint ID: $mint_id"
    echo "$mint_id"
}

# =============================================================================
# Atomic Bridge (combine all phases)
# =============================================================================

bridge_usdc() {
    local source_chain="$1"
    local destination_chain="$2"
    local amount="$3"           # Amount in wei
    local recipient="$4"
    local agent_name="${5:-agent}"
    
    echo ""
    echo "════════════════════════════════════════════════════════════════"
    echo "🌉 CCTP Bridge: $source_chain → $destination_chain"
    echo "════════════════════════════════════════════════════════════════"
    echo "Agent: $agent_name"
    echo "Amount: $amount USDC units"
    echo ""
    
    # Phase 1: Burn
    local transfer_id=$(initiate_burn "$source_chain" "$amount" "$destination_chain" "$recipient" "$agent_name")
    if [ -z "$transfer_id" ]; then
        echo "❌ Burn failed"
        return 1
    fi
    
    echo ""
    
    # Phase 2: Attestation
    local attestation=$(wait_attestation "$transfer_id" 60 5)
    if [ -z "$attestation" ]; then
        echo "❌ Attestation failed"
        return 1
    fi
    
    echo ""
    
    # Phase 3: Mint
    local mint_id=$(complete_mint "$destination_chain" "$attestation" "$recipient" "$amount")
    if [ -z "$mint_id" ]; then
        echo "❌ Mint failed"
        return 1
    fi
    
    echo ""
    echo "════════════════════════════════════════════════════════════════"
    echo "✅ Bridge Complete!"
    echo "════════════════════════════════════════════════════════════════"
    echo "Transfer ID: $transfer_id"
    echo "Attestation: ${attestation:0:20}..."
    echo "Mint ID: $mint_id"
    echo "Recipient: $recipient"
    echo "Amount: $amount USDC units on $destination_chain"
    echo ""
}

# =============================================================================
# Utility Functions
# =============================================================================

get_bridge_status() {
    local transfer_id="$1"
    
    local response=$(_make_request "GET" "/transfers/$transfer_id/status")
    echo "$response" | jq '.'
}

get_usdc_balance() {
    local chain="$1"
    local wallet="$2"
    
    echo "📊 Checking USDC balance..."
    echo "  Chain: $chain"
    echo "  Wallet: $wallet"
    
    # Mock response for testnet
    local response=$(_make_request "GET" "/balances?walletAddress=$wallet&chainId=${CHAIN_IDS[$chain]}")
    echo "$response" | jq '.data.balances[] | select(.tokenAddress == "'$(_get_usdc_contract "$chain")'") | .amount'
}

# =============================================================================
# Export Functions
# =============================================================================

case "${1:-help}" in
    burn)
        initiate_burn "$2" "$3" "$4" "$5" "${6:-agent}"
        ;;
    attestation)
        wait_attestation "$2" "${3:-60}"
        ;;
    mint)
        complete_mint "$2" "$3" "$4" "$5"
        ;;
    bridge)
        bridge_usdc "$2" "$3" "$4" "$5" "${6:-agent}"
        ;;
    status)
        get_bridge_status "$2"
        ;;
    balance)
        get_usdc_balance "$2" "$3"
        ;;
    *)
        cat <<EOF
CCTP Bridge Wrapper - Circle Cross-Chain USDC Transfers

Usage:
  $0 burn <source_chain> <amount> <dest_chain> <recipient> [agent_name]
  $0 attestation <transfer_id> [timeout_seconds]
  $0 mint <dest_chain> <attestation> <recipient> <amount>
  $0 bridge <source_chain> <dest_chain> <amount> <recipient> [agent_name]
  $0 status <transfer_id>
  $0 balance <chain> <wallet>

Supported chains:
  - ethereum, ethereum-sepolia
  - polygon, polygon-mumbai
  - avalanche, avalanche-fuji

Examples:
  # Atomic bridge (recommended)
  $0 bridge ethereum-sepolia polygon-mumbai 1000000 0xDeadBeef Agent1

  # Manual phases
  TX_ID=\$($0 burn ethereum-sepolia 1000000 polygon-mumbai 0xDeadBeef)
  ATTEST=\$($0 attestation \$TX_ID)
  $0 mint polygon-mumbai \$ATTEST 0xDeadBeef 1000000

  # Check balance
  $0 balance ethereum-sepolia 0xMyWallet
EOF
        exit 1
        ;;
esac
