// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title AgentTreasury
 * @dev Smart contract for autonomous agent organization treasury management
 * 
 * This contract receives consolidated USDC from agents via CCTP, enforces
 * allocation rules, and manages multi-agent payouts.
 * 
 * AAOP Integration: Used by agent-coordinator.sh to query state and verify
 * allocation rules during Phase 2 (Allocation)
 */

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
}

contract AgentTreasury {
    
    // =======================================================================
    // State Variables
    // =======================================================================
    
    IERC20 public usdc;
    address public treasury_owner;
    
    // Treasury allocation percentages
    uint256 public operations_reserve_pct = 70;      // 70% operations
    uint256 public agent_salary_pct = 30;            // 30% salaries
    
    // Agent records
    mapping(address => AgentRecord) public agents;
    address[] public agent_list;
    
    // Withdrawal tracking
    mapping(address => uint256) public last_withdrawal;
    uint256 public withdrawal_cooldown = 1 days;
    
    // Safety limits
    uint256 public max_withdrawal_pct = 40;          // Max 40% per agent
    uint256 public min_reserve_pct = 10;             // Min 10% must stay in ops
    
    struct AgentRecord {
        address wallet;
        string name;
        bool active;
        uint256 last_claim;
        uint256 total_claimed;
    }
    
    // =======================================================================
    // Events
    // =======================================================================
    
    event USDCReceived(address indexed from, uint256 amount, string reason);
    event SalaryDistributed(address indexed agent, uint256 amount);
    event AllocationUpdated(uint256 ops_pct, uint256 salary_pct);
    event EmergencyFreeze(string reason);
    
    // =======================================================================
    // Constructor
    // =======================================================================
    
    constructor(address usdc_token) {
        usdc = IERC20(usdc_token);
        treasury_owner = msg.sender;
    }
    
    // =======================================================================
    // Treasury Operations
    // =======================================================================
    
    /**
     * @dev Register an agent in the treasury
     */
    function register_agent(
        address wallet,
        string memory name
    ) external {
        require(msg.sender == treasury_owner, "Only owner can register");
        require(wallet != address(0), "Invalid wallet");
        
        agents[wallet] = AgentRecord({
            wallet: wallet,
            name: name,
            active: true,
            last_claim: 0,
            total_claimed: 0
        });
        
        agent_list.push(wallet);
    }
    
    /**
     * @dev Receive USDC from agent (Phase 1: Collection)
     */
    function receive_from_agent(
        address agent,
        uint256 amount,
        string memory reason
    ) external {
        require(usdc.transferFrom(agent, address(this), amount), "Transfer failed");
        emit USDCReceived(agent, amount, reason);
    }
    
    /**
     * @dev Query treasury state (Phase 2: Allocation)
     */
    function get_treasury_state() external view returns (
        uint256 total_balance,
        uint256 operations_balance,
        uint256 salary_balance,
        uint256 agent_count
    ) {
        total_balance = usdc.balanceOf(address(this));
        operations_balance = (total_balance * operations_reserve_pct) / 100;
        salary_balance = (total_balance * agent_salary_pct) / 100;
        agent_count = agent_list.length;
    }
    
    /**
     * @dev Verify allocation rules (safety check)
     */
    function verify_allocation() external view returns (bool) {
        uint256 total = usdc.balanceOf(address(this));
        uint256 min_ops = (total * min_reserve_pct) / 100;
        uint256 operations = (total * operations_reserve_pct) / 100;
        
        // Check reserves are sufficient
        return operations >= min_ops;
    }
    
    /**
     * @dev Distribute salary to agent (Phase 3: Distribution)
     * 
     * Called by agent or bot to claim salary to a preferred chain
     * (actual CCTP bridge handled by aaop.sh)
     */
    function claim_salary(address agent) external returns (uint256) {
        require(agents[agent].active, "Agent not registered");
        require(block.timestamp >= last_withdrawal[agent] + withdrawal_cooldown, "Cooldown not met");
        
        // Calculate salary allocation
        uint256 total = usdc.balanceOf(address(this));
        uint256 salary_pool = (total * agent_salary_pct) / 100;
        uint256 agent_count = agent_list.length;
        uint256 salary = salary_pool / agent_count;
        
        // Safety: ensure withdrawal doesn't exceed limit
        require(salary <= (total * max_withdrawal_pct) / 100, "Withdrawal limit exceeded");
        
        // Record claim
        agents[agent].last_claim = block.timestamp;
        agents[agent].total_claimed += salary;
        last_withdrawal[agent] = block.timestamp;
        
        // Transfer USDC (to be bridged by aaop.sh via CCTP)
        require(usdc.transfer(agent, salary), "Transfer failed");
        
        emit SalaryDistributed(agent, salary);
        
        return salary;
    }
    
    /**
     * @dev Update allocation percentages (multisig in production)
     */
    function update_allocation(
        uint256 new_ops_pct,
        uint256 new_salary_pct
    ) external {
        require(msg.sender == treasury_owner, "Only owner");
        require(new_ops_pct + new_salary_pct == 100, "Must sum to 100%");
        
        operations_reserve_pct = new_ops_pct;
        agent_salary_pct = new_salary_pct;
        
        emit AllocationUpdated(new_ops_pct, new_salary_pct);
    }
    
    /**
     * @dev Emergency freeze (if variance > 5%)
     */
    function emergency_freeze(string memory reason) external {
        require(msg.sender == treasury_owner, "Only owner");
        emit EmergencyFreeze(reason);
        // In production, would set a flag to block operations
    }
    
    // =======================================================================
    // Query Functions
    // =======================================================================
    
    /**
     * @dev Get list of all registered agents
     */
    function get_agents() external view returns (address[] memory) {
        return agent_list;
    }
    
    /**
     * @dev Get agent info
     */
    function get_agent(address wallet) external view returns (AgentRecord memory) {
        return agents[wallet];
    }
    
    /**
     * @dev Calculate salary per agent
     */
    function calculate_salary() external view returns (uint256) {
        uint256 total = usdc.balanceOf(address(this));
        uint256 salary_pool = (total * agent_salary_pct) / 100;
        uint256 agent_count = agent_list.length;
        
        if (agent_count == 0) return 0;
        return salary_pool / agent_count;
    }
}

/**
 * AAOP Integration Notes:
 * 
 * 1. DEPLOYMENT
 *    Deploy with USDC token address for testnet:
 *    - Ethereum Sepolia: 0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238
 *    - Polygon Mumbai: 0x9999999262db16f3cf2575fcc61b07e9d83564e8
 *    - Avalanche Fuji: 0x5425890298aaCEB20B547143EC63F27989D20550
 * 
 * 2. AAOP PHASE 2 (Allocation)
 *    aaop.sh calls get_treasury_state() to query:
 *    - Total USDC consolidated
 *    - Operations balance (70%)
 *    - Salary pool (30%)
 *    - Number of agents
 * 
 * 3. AAOP PHASE 3 (Distribution)
 *    aaop.sh calls claim_salary() for each agent
 *    This mints USDC to the contract, which is then bridged
 *    via CCTP to agent's preferred chain
 * 
 * 4. SECURITY
 *    - Multi-sig required for allocation changes (implement in production)
 *    - Withdrawal limits (40% per agent)
 *    - Cooldown between withdrawals (1 day)
 *    - Emergency freeze capability
 * 
 * 5. FUTURE UPGRADES
 *    - Yield farming on idle reserves
 *    - Dynamic allocation based on metrics
 *    - Governance token for multi-sig
 *    - Cross-chain settlement with CCTP
 */
