// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Subset of the TapeOut processor ("circuits") contract cloned by the TapeOut factory.
/// @dev Interface shape follows the proven Stego integration (github.com/kvzuobai/stego,
///      contracts/src/interfaces/ITapeOutProcessor.sol): eval() verified callable from
///      contracts on X Layer mainnet. Inputs/outputs are bit-packed LSB-first:
///      pin i is bit i of the byte string.
interface ITapeOutProcessor {
    function eval(uint256 circuitId, bytes calldata input) external view returns (bytes memory);
    function circuitInfo(uint256 circuitId)
        external
        view
        returns (uint32 nIn, uint32 nOut, uint32 nState, uint32 gateCount);
}

/// @title TapeDraw — a verifiable raffle whose winner is decided by a TapeOut circuit.
/// @notice Players enter a round by paying a fixed OKB entry fee. When the owner draws,
///         the contract derives two input bytes from on-chain entropy, asks the configured
///         TapeOut circuit for its verdict through eval(), and maps the circuit's output
///         byte onto the entrant list. The circuit is an immutable on-chain netlist
///         (a Circuit NFT on a TapeOut processor), so the draw rule can be re-verified by
///         anyone over every possible input — it cannot be edited after tape-out.
/// @dev Phase 1 (hackathon build): the processor + circuit are owner-configurable so the
///      contract can first be wired to an already-verified live circuit and then pointed
///      at TapeDraw's own taped-out verdict circuit without redeploying.
contract TapeDraw {
    enum RoundState {
        None,
        Open,
        Drawn,
        Settled
    }

    address public owner;
    ITapeOutProcessor public processor;
    uint256 public circuitId;
    uint256 public entryFee;

    uint256 public roundId;
    RoundState public state;
    address[] public entrants;
    uint256 public pot;
    address public winner;
    uint256 public winningIndex;
    bytes public drawInput;
    bytes public drawOutput;

    event RoundOpened(uint256 indexed roundId);
    event Entered(uint256 indexed roundId, address indexed entrant, uint256 ticketIndex);
    event Drawn(
        uint256 indexed roundId,
        bytes input,
        bytes output,
        uint256 winningIndex,
        address indexed winner
    );
    event PrizeClaimed(uint256 indexed roundId, address indexed winner, uint256 amount);
    event CircuitSet(address indexed processor, uint256 indexed circuitId);
    event EntryFeeSet(uint256 entryFee);

    modifier onlyOwner() {
        require(msg.sender == owner, "TapeDraw: not owner");
        _;
    }

    constructor(address processor_, uint256 circuitId_, uint256 entryFee_) {
        require(processor_ != address(0), "TapeDraw: zero processor");
        owner = msg.sender;
        processor = ITapeOutProcessor(processor_);
        circuitId = circuitId_;
        entryFee = entryFee_;
        state = RoundState.None;
        emit CircuitSet(processor_, circuitId_);
        emit EntryFeeSet(entryFee_);
    }

    // ------------------------------------------------------------- config

    /// @notice Point the draw at a (processor, circuit) pair. Only between rounds.
    function setCircuit(address processor_, uint256 circuitId_) external onlyOwner {
        require(state == RoundState.None || state == RoundState.Settled, "TapeDraw: round live");
        require(processor_ != address(0), "TapeDraw: zero processor");
        processor = ITapeOutProcessor(processor_);
        circuitId = circuitId_;
        emit CircuitSet(processor_, circuitId_);
    }

    function setEntryFee(uint256 entryFee_) external onlyOwner {
        require(state == RoundState.None || state == RoundState.Settled, "TapeDraw: round live");
        entryFee = entryFee_;
        emit EntryFeeSet(entryFee_);
    }

    // ------------------------------------------------------------- round flow

    function openRound() external onlyOwner {
        require(state == RoundState.None || state == RoundState.Settled, "TapeDraw: round live");
        delete entrants;
        pot = 0;
        winner = address(0);
        winningIndex = 0;
        drawInput = "";
        drawOutput = "";
        roundId += 1;
        state = RoundState.Open;
        emit RoundOpened(roundId);
    }

    /// @notice Buy one ticket for the open round. One call = one ticket;
    ///         the same address may hold several tickets.
    function enter() external payable {
        require(state == RoundState.Open, "TapeDraw: round not open");
        require(msg.value == entryFee, "TapeDraw: wrong entry fee");
        entrants.push(msg.sender);
        pot += msg.value;
        emit Entered(roundId, msg.sender, entrants.length - 1);
    }

    /// @notice Draw the winner. The TapeOut circuit's eval() output decides:
    ///         winningIndex = output[0] % entrants.length.
    /// @param seedMaterial public seed mixed with block entropy; recorded in the event.
    function draw(bytes32 seedMaterial) external onlyOwner {
        require(state == RoundState.Open, "TapeDraw: round not open");
        require(entrants.length >= 2, "TapeDraw: need >= 2 entrants");

        bytes32 h = keccak256(
            abi.encodePacked(seedMaterial, blockhash(block.number - 1), roundId, address(this))
        );
        bytes memory input = new bytes(2);
        input[0] = h[0];
        input[1] = h[1];

        bytes memory output = processor.eval(circuitId, input);
        require(output.length >= 1, "TapeDraw: empty circuit output");

        drawInput = input;
        drawOutput = output;
        winningIndex = uint256(uint8(output[0])) % entrants.length;
        winner = entrants[winningIndex];
        state = RoundState.Drawn;
        emit Drawn(roundId, input, output, winningIndex, winner);
    }

    /// @notice The winner pulls the whole pot. Effects before interaction.
    function claimPrize() external {
        require(state == RoundState.Drawn, "TapeDraw: not drawn");
        require(msg.sender == winner, "TapeDraw: not the winner");
        uint256 amount = pot;
        pot = 0;
        state = RoundState.Settled;
        (bool ok, ) = winner.call{value: amount}("");
        require(ok, "TapeDraw: payout failed");
        emit PrizeClaimed(roundId, winner, amount);
    }

    // ------------------------------------------------------------- views

    function entrantsCount() external view returns (uint256) {
        return entrants.length;
    }

    function getEntrants() external view returns (address[] memory) {
        return entrants;
    }

    /// @notice Ask the configured circuit directly — the wiring proof anyone can re-run.
    function verdictFor(bytes calldata input) external view returns (bytes memory) {
        return processor.eval(circuitId, input);
    }

    /// @notice (nIn, nOut, nState, gateCount) of the configured circuit.
    function configuredCircuitInfo()
        external
        view
        returns (uint32 nIn, uint32 nOut, uint32 nState, uint32 gateCount)
    {
        return processor.circuitInfo(circuitId);
    }
}
