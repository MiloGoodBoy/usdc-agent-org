#!/bin/bash
# Agent Coordinator - Multi-agent organization management
# Handles agent registration, preferences, and cross-agent operations

set -euo pipefail

# State file
STATE_DIR="${STATE_DIR:-./.aaop-state}"
AGENTS_DB="$STATE_DIR/agents.json"
PREFERENCES_DB="$STATE_DIR/preferences.json"
HISTORY_DB="$STATE_DIR/history.json"

# =============================================================================
# Initialization
# =============================================================================

_init_state() {
    mkdir -p "$STATE_DIR"
    
    if [ ! -f "$AGENTS_DB" ]; then
        echo "[]" > "$AGENTS_DB"
    fi
    
    if [ ! -f "$PREFERENCES_DB" ]; then
        echo "{}" > "$PREFERENCES_DB"
    fi
    
    if [ ! -f "$HISTORY_DB" ]; then
        echo "[]" > "$HISTORY_DB"
    fi
}

# =============================================================================
# Agent Registration
# =============================================================================

register_agent() {
    local agent_name="$1"
    local wallet_ethereum="${2:-}"
    local wallet_polygon="${3:-}"
    local wallet_avalanche="${4:-}"
    
    _init_state
    
    echo "✅ Registering agent: $agent_name"
    
    local agent_obj=$(cat <<EOF
{
    "name": "$agent_name",
    "wallets": {
        "ethereum": "$wallet_ethereum",
        "polygon": "$wallet_polygon",
        "avalanche": "$wallet_avalanche"
    },
    "registered_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "status": "active"
}
EOF
    )
    
    # Add to agents list
    local agents=$(cat "$AGENTS_DB")
    agents=$(echo "$agents" | jq ". += [$agent_obj]" 2>/dev/null || echo "[$agent_obj]")
    echo "$agents" > "$AGENTS_DB"
    
    echo "  Ethereum:  $wallet_ethereum"
    echo "  Polygon:   $wallet_polygon"
    echo "  Avalanche: $wallet_avalanche"
}

list_agents() {
    _init_state
    
    echo ""
    echo "🤖 Registered Agents:"
    echo "════════════════════════════════════════"
    
    cat "$AGENTS_DB" | jq -r '.[] | "\(.name) - \(.status)"'
    echo ""
}

get_agent() {
    local agent_name="$1"
    
    _init_state
    cat "$AGENTS_DB" | jq ".[] | select(.name == \"$agent_name\")"
}

# =============================================================================
# Agent Preferences
# =============================================================================

set_distribution_preference() {
    local agent_name="$1"
    local preferred_chain="$2"  # ethereum, polygon, or avalanche
    
    _init_state
    
    if ! [[ "$preferred_chain" =~ ^(ethereum|polygon|avalanche)$ ]]; then
        echo "❌ Invalid chain. Choose: ethereum, polygon, avalanche"
        return 1
    fi
    
    echo "🎯 Setting $agent_name's distribution preference to: $preferred_chain"
    
    local prefs=$(cat "$PREFERENCES_DB")
    prefs=$(echo "$prefs" | jq ".\"$agent_name\" |= . + {\"distribution_chain\": \"$preferred_chain\", \"updated_at\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}")
    echo "$prefs" > "$PREFERENCES_DB"
}

get_agent_preference() {
    local agent_name="$1"
    
    _init_state
    cat "$PREFERENCES_DB" | jq ".\"$agent_name\" // {}" 
}

# =============================================================================
# Balance & Treasury Queries
# =============================================================================

get_agent_balances() {
    local agent_name="${1:-}"
    
    _init_state
    
    echo ""
    echo "💰 Agent USDC Balances (All Chains):"
    echo "════════════════════════════════════════"
    
    if [ -z "$agent_name" ]; then
        # Show all agents
        cat "$AGENTS_DB" | jq -r '.[] | .name' | while read name; do
            _show_agent_balance "$name"
        done
    else
        _show_agent_balance "$agent_name"
    fi
    
    echo ""
}

_show_agent_balance() {
    local agent_name="$1"
    local agent=$(get_agent "$agent_name")
    
    if [ -z "$agent" ] || [ "$agent" = "null" ]; then
        echo "⚠️  Agent '$agent_name' not found"
        return 1
    fi
    
    echo ""
    echo "  $agent_name:"
    
    local eth_wallet=$(echo "$agent" | jq -r '.wallets.ethereum')
    local poly_wallet=$(echo "$agent" | jq -r '.wallets.polygon')
    local avax_wallet=$(echo "$agent" | jq -r '.wallets.avalanche')
    
    # Mock balances (in real setup, query from chain)
    echo "    Ethereum:  $eth_wallet (0 USDC)"
    echo "    Polygon:   $poly_wallet (0 USDC)"
    echo "    Avalanche: $avax_wallet (0 USDC)"
}

get_total_treasury_value() {
    _init_state
    
    echo ""
    echo "🏦 Total Treasury Value (Across All Chains):"
    echo "════════════════════════════════════════"
    
    # Mock calculation
    local total=0
    cat "$AGENTS_DB" | jq -r '.[] | .name' | while read name; do
        # In real setup, sum all balances
        echo "  $name: $0"
    done
    
    echo "  TOTAL: $total USDC"
    echo ""
}

# =============================================================================
# Transaction History
# =============================================================================

log_transaction() {
    local agent_from="$1"
    local agent_to="${2:-treasury}"
    local amount="$3"
    local chain="$4"
    local tx_hash="$5"
    
    _init_state
    
    local tx_record=$(cat <<EOF
{
    "from": "$agent_from",
    "to": "$agent_to",
    "amount": "$amount",
    "chain": "$chain",
    "tx_hash": "$tx_hash",
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
    )
    
    local history=$(cat "$HISTORY_DB")
    history=$(echo "$history" | jq ". += [$tx_record]")
    echo "$history" > "$HISTORY_DB"
}

get_transaction_history() {
    local agent_name="${1:-}"
    
    _init_state
    
    echo ""
    echo "📜 Transaction History:"
    echo "════════════════════════════════════════"
    
    if [ -z "$agent_name" ]; then
        cat "$HISTORY_DB" | jq '.[] | "\(.timestamp) | \(.from) → \(.to) | \(.amount) USDC on \(.chain)"'
    else
        cat "$HISTORY_DB" | jq ".[] | select(.from == \"$agent_name\" or .to == \"$agent_name\")"
    fi
    
    echo ""
}

# =============================================================================
# Notifications
# =============================================================================

notify_agent() {
    local agent_name="$1"
    local message="$2"
    local channel="${3:-telegram}"
    
    echo "📢 Notifying $agent_name..."
    echo "   Message: $message"
    
    if [ "$channel" = "telegram" ]; then
        # Would send via Telegram bot
        echo "   [Telegram] Notification queued"
    elif [ "$channel" = "moltbook" ]; then
        # Would post to Moltbook DM
        echo "   [Moltbook] DM queued"
    fi
}

broadcast_to_agents() {
    local message="$1"
    
    _init_state
    
    echo "📢 Broadcasting to all agents..."
    cat "$AGENTS_DB" | jq -r '.[] | .name' | while read agent_name; do
        notify_agent "$agent_name" "$message" "moltbook"
    done
}

# =============================================================================
# Organization State
# =============================================================================

show_org_state() {
    _init_state
    
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║        Autonomous Agent Organization State                      ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    
    echo "📊 Agents:"
    echo "────────────────────────────────────────────────────────────────"
    cat "$AGENTS_DB" | jq -r '.[] | "  \(.name) (\(.status))"'
    
    echo ""
    echo "🎯 Preferences:"
    echo "────────────────────────────────────────────────────────────────"
    cat "$PREFERENCES_DB" | jq -r 'to_entries[] | "  \(.key): \(.value.distribution_chain // "not set")"'
    
    echo ""
    echo "📜 Recent Transactions:"
    echo "────────────────────────────────────────────────────────────────"
    cat "$HISTORY_DB" | jq -r '.[-5:] | .[] | "  \(.timestamp) | \(.from) → \(.to) | \(.amount) on \(.chain)"'
    
    echo ""
}

export_state() {
    _init_state
    
    local export_file="aaop-state-$(date +%s).json"
    
    cat <<EOF > "$export_file"
{
    "agents": $(cat "$AGENTS_DB"),
    "preferences": $(cat "$PREFERENCES_DB"),
    "transactions": $(cat "$HISTORY_DB"),
    "exported_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
    
    echo "✅ State exported to: $export_file"
}

# =============================================================================
# CLI
# =============================================================================

case "${1:-help}" in
    register)
        register_agent "$2" "$3" "$4" "$5"
        ;;
    list)
        list_agents
        ;;
    get)
        get_agent "$2"
        ;;
    set-preference)
        set_distribution_preference "$2" "$3"
        ;;
    preference)
        get_agent_preference "$2"
        ;;
    balances)
        get_agent_balances "${2:-}"
        ;;
    treasury)
        get_total_treasury_value
        ;;
    log)
        log_transaction "$2" "$3" "$4" "$5" "$6"
        ;;
    history)
        get_transaction_history "${2:-}"
        ;;
    notify)
        notify_agent "$2" "$3" "${4:-telegram}"
        ;;
    broadcast)
        broadcast_to_agents "$2"
        ;;
    state)
        show_org_state
        ;;
    export)
        export_state
        ;;
    *)
        cat <<EOF
Agent Coordinator - Multi-Agent Organization Management

Usage:
  $0 register <name> <eth_wallet> <poly_wallet> <avax_wallet>
  $0 list
  $0 get <name>
  $0 set-preference <name> <chain>
  $0 preference <name>
  $0 balances [agent_name]
  $0 treasury
  $0 log <from> <to> <amount> <chain> <tx_hash>
  $0 history [agent_name]
  $0 notify <name> <message> [channel]
  $0 broadcast <message>
  $0 state
  $0 export

Examples:
  # Register 3 agents
  $0 register Milo 0x111... 0x222... 0x333...
  $0 register Bot2 0x444... 0x555... 0x666...
  $0 register Bot3 0x777... 0x888... 0x999...

  # Set preferences
  $0 set-preference Milo polygon
  $0 set-preference Bot2 avalanche

  # Check state
  $0 state

  # Log a transaction
  $0 log Milo treasury 1000 ethereum 0xabcd1234

  # View history
  $0 history
  $0 history Milo
EOF
        exit 1
        ;;
esac
