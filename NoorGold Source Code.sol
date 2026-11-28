
 // SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface IERC165 {
    function supportsInterface(bytes4 interfaceId) external view returns (bool);
}

interface IERC20 {
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function allowance(address owner, address spender) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

contract NoorGold is IERC20, IERC165 {

    string public name;
    string public symbol;

    uint8 public constant decimals = 18;

    uint256 public constant INITIAL_SUPPLY = 460_000 * 10**18;

    uint256 private _totalSupply;

    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;

    bytes32 public constant DEFAULT_ADMIN_ROLE = 0x00;
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant BURNER_ROLE = keccak256("BURNER_ROLE");

    mapping(bytes32 => mapping(address => bool)) private _roles;

    uint256 public adminCount;
    bool private paused;

    event RoleGranted(bytes32 indexed role, address indexed account, address indexed sender);
    event RoleRevoked(bytes32 indexed role, address indexed account, address indexed sender);

    event TokensMinted(address indexed to, uint256 amount, address indexed operator);
    event UserBurned(address indexed account, uint256 amount);
    event AdminBurned(address indexed account, uint256 amount, address indexed operator);

    event AdminAdded(address indexed account);
    event AdminRemoved(address indexed account);
    event MinterAdded(address indexed account);
    event MinterRemoved(address indexed account);
    event BurnerAdded(address indexed account);
    event BurnerRemoved(address indexed account);

    event Paused(address account);
    event Unpaused(address account);

    modifier onlyRole(bytes32 role) {
        require(_roles[role][msg.sender], "Access denied");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "Token paused");
        _;
    }

    constructor(
        string memory tokenName,
        string memory tokenSymbol
    ) {
        name = tokenName;
        symbol = tokenSymbol;

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        _grantRole(BURNER_ROLE, msg.sender);

        adminCount = 1;

        _update(address(0), msg.sender, INITIAL_SUPPLY);
    }

    // =====================================
    // ERC20 FUNCTIONS
    // =====================================

    function totalSupply() public view override returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address account) public view override returns (uint256) {
        return _balances[account];
    }

    function allowance(
        address owner,
        address spender
    ) public view override returns (uint256) {
        return _allowances[owner][spender];
    }

    function transfer(
        address to,
        uint256 amount
    ) public override returns (bool) {
        _update(msg.sender, to, amount);
        return true;
    }

    function approve(
        address spender,
        uint256 amount
    ) public override returns (bool) {
        _approve(msg.sender, spender, amount);
        return true;
    }

    function transferFrom(
        address from,
        address to,
        uint256 amount
    ) public override returns (bool) {
        _spendAllowance(from, msg.sender, amount);
        _update(from, to, amount);
        return true;
    }

    function _approve(
        address owner,
        address spender,
        uint256 amount
    ) internal {
        require(owner != address(0), "Invalid owner");
        require(spender != address(0), "Invalid spender");

        _allowances[owner][spender] = amount;

        emit Approval(owner, spender, amount);
    }

    function _spendAllowance(
        address owner,
        address spender,
        uint256 amount
    ) internal {
        uint256 currentAllowance = _allowances[owner][spender];

        if (currentAllowance != type(uint256).max) {
            require(currentAllowance >= amount, "Insufficient allowance");

            unchecked {
                _approve(owner, spender, currentAllowance - amount);
            }
        }
    }

    // =====================================
    // INTERNAL TOKEN UPDATE
    // =====================================

    function _update(
        address from,
        address to,
        uint256 amount
    ) internal whenNotPaused {

        require(
            from != address(0) || to != address(0),
            "Invalid addresses"
        );

        if (from == address(0)) {
            _totalSupply += amount;
        } else {
            require(_balances[from] >= amount, "Insufficient balance");

            unchecked {
                _balances[from] -= amount;
            }
        }

        if (to == address(0)) {
            _totalSupply -= amount;
        } else {
            _balances[to] += amount;
        }

        emit Transfer(from, to, amount);
    }

    // =====================================
    // MINT
    // =====================================

    function mint(
        address to,
        uint256 amount
    ) external onlyRole(MINTER_ROLE) {
        require(to != address(0), "Invalid address");

        _update(address(0), to, amount);

        emit TokensMinted(to, amount, msg.sender);
    }

    // =====================================
    // USER BURN
    // =====================================

    function burn(uint256 amount) external {
        _update(msg.sender, address(0), amount);

        emit UserBurned(msg.sender, amount);
    }

    // =====================================
    // ADMIN BURN
    // =====================================

    function adminBurn(
        address account,
        uint256 amount
    ) external onlyRole(BURNER_ROLE) {
        require(account != address(0), "Invalid address");

        _update(account, address(0), amount);

        emit AdminBurned(account, amount, msg.sender);
    }

    // =====================================
    // PAUSE / UNPAUSE
    // =====================================

    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(!paused, "Already paused");

        paused = true;

        emit Paused(msg.sender);
    }

    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(paused, "Not paused");

        paused = false;

        emit Unpaused(msg.sender);
    }

    // Returns the current emergency pause status
    function isPaused() external view returns (bool) {
        return paused;
    }

    // =====================================
    // ADMIN MANAGEMENT
    // =====================================

    function addAdmin(
        address account
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(account != address(0), "Invalid address");
        require(!_roles[DEFAULT_ADMIN_ROLE][account], "Already admin");

        _grantRole(DEFAULT_ADMIN_ROLE, account);
        adminCount++;

        emit AdminAdded(account);
    }

    function removeAdmin(
        address account
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_roles[DEFAULT_ADMIN_ROLE][account], "Not admin");
        require(adminCount > 1, "Cannot remove last admin");

        _revokeRole(DEFAULT_ADMIN_ROLE, account);
        adminCount--;

        emit AdminRemoved(account);
    }

    // =====================================
    // MINTER MANAGEMENT
    // =====================================

    function addMinter(
        address account
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(account != address(0), "Invalid address");
        require(!_roles[MINTER_ROLE][account], "Already minter");

        _grantRole(MINTER_ROLE, account);

        emit MinterAdded(account);
    }

    function removeMinter(
        address account
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_roles[MINTER_ROLE][account], "Not minter");

        _revokeRole(MINTER_ROLE, account);

        emit MinterRemoved(account);
    }

    // =====================================
    // BURNER MANAGEMENT
    // =====================================

    function addBurner(
        address account
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(account != address(0), "Invalid address");
        require(!_roles[BURNER_ROLE][account], "Already burner");

        _grantRole(BURNER_ROLE, account);

        emit BurnerAdded(account);
    }

    function removeBurner(
        address account
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_roles[BURNER_ROLE][account], "Not burner");

        _revokeRole(BURNER_ROLE, account);

        emit BurnerRemoved(account);
    }

    // =====================================
    // ROLE FUNCTIONS
    // =====================================

    function hasRole(
        bytes32 role,
        address account
    ) public view returns (bool) {
        return _roles[role][account];
    }

    function getRoleAdmin(bytes32) public pure returns (bytes32) {
        return DEFAULT_ADMIN_ROLE;
    }

    function _grantRole(
        bytes32 role,
        address account
    ) internal {
        if (!_roles[role][account]) {
            _roles[role][account] = true;
            emit RoleGranted(role, account, msg.sender);
        }
    }

    function _revokeRole(
        bytes32 role,
        address account
    ) internal {
        if (_roles[role][account]) {
            _roles[role][account] = false;
            emit RoleRevoked(role, account, msg.sender);
        }
    }

    // Direct role changes disabled
    function grantRole(bytes32, address) external pure {
        revert("Use management functions");
    }

    function revokeRole(bytes32, address) external pure {
        revert("Use management functions");
    }

    function renounceRole(bytes32, address) external pure {
        revert("Renounce disabled");
    }

    // =====================================
    // INTERFACE SUPPORT
    // =====================================

    function supportsInterface(
        bytes4 interfaceId
    ) external pure override returns (bool) {
        return
            interfaceId == 0x01ffc9a7 ||
            interfaceId == 0x7965db0b ||
            interfaceId == 0x36372b07;
    }
}
