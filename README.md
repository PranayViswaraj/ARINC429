# ARINC 429 Health-Aware Communication Controller

[![simulation](https://github.com/PranayViswaraj/ARINC429/actions/workflows/ci.yml/badge.svg)](https://github.com/PranayViswaraj/ARINC429/actions/workflows/ci.yml)

Verilog implementation of an ARINC 429 avionics communication controller, plus a framework that checks the link's health. It verifies the transmitter, receiver and controller with regression testbenches, and injects faults into the TX→RX line. It also generates a labelled dataset and trains ML classifiers to predict the link's health state.

## Features
- **RTL modules:**
  - `arinc429_tx.v` serialises the 32-bit word (Label, SDI, Data, SSM, odd parity) and handles inter-word gaps.
  - `arinc429_rx.v` synchronises with a 2-stage flip-flop, rebuilds the word, checks parity and flags errors.
  - `arinc429_controller.v` integrates TX and RX, with a loopback mode and internal/external source selection.
- **Fault injection (simulation only):** `arinc429_fault_injector.v` injects single-bit errors and timeout/truncation faults into the TX→RX wire.
- **Regression testbenches:** TX, RX and controller tests, plus a fault-injection campaign with baseline, directed, random and systematic modes. Seeds are reproducible (`+MODE`, `+SEED`, `+TESTS`).
- **ML dataset and training:**
  - The fault-injection runs export labelled CSV datasets (seeds 1, 7 and 42) in `datasets/`.
  - `ml_train_arinc429.py` trains six classifiers on behavioural features only, with group-aware splits to avoid leakage: Decision Tree, Random Forest, Logistic Regression, SVM, k-NN and MLP.
- **Waveform dashboards:** `generate_waveform_dashboard.py` builds interactive HTML waveform and error analysers (`Phase1/reports/`).

## Tech stack
Verilog-2001 · Icarus Verilog / ModelSim · Python (pandas, scikit-learn, numpy) · HTML dashboards

## Project structure
```
arinc429_tx.v / arinc429_rx.v / arinc429_controller.v   RTL
arinc429_fault_injector.v                               fault injector (testbench only)
tb_arinc429_*_review1_fix.v                             TX / RX / controller regression testbenches
tb_arinc429_fault_injection.v                           fault-injection campaign + dataset export
datasets/                                               ML datasets (seeds 1, 7, 42)
ml_train_arinc429.py                                    classifier training
generate_waveform_dashboard.py                          HTML dashboard generator
Phase1/                                                 simulation outputs, logs, reports
Phase_I_ALL_Deliverables/                               review-2 RTL, testbenches, logs, report
docs/                                                   Phase I report
PROJECT_OVERVIEW.md                                     full design and workflow notes
```

## How to run
The full regression needs only Icarus Verilog. GitHub Actions runs the same script on every push to `main` and every pull request.
```bash
./run_tests.sh                # everything
./run_tests.sh controller     # one test: tx, rx, controller, fault-baseline, fault-directed, fault-random
```

Or run the steps by hand:
```bash
# Regression tests
iverilog -g2001 -o tx.vvp  arinc429_tx.v tb_arinc429_tx_review1_fix.v && vvp tx.vvp
iverilog -g2001 -o rx.vvp  arinc429_rx.v tb_arinc429_rx_review1_fix.v && vvp rx.vvp
iverilog -g2001 -o ctl.vvp arinc429_tx.v arinc429_rx.v arinc429_controller.v tb_arinc429_controller_review1_fix.v && vvp ctl.vvp

# Fault-injection campaign (MODE 0 baseline, 1 random, 2 directed)
iverilog -g2001 -o fi.vvp arinc429_tx.v arinc429_rx.v arinc429_controller.v arinc429_fault_injector.v tb_arinc429_fault_injection.v
vvp fi.vvp +MODE=1 +SEED=42 +TESTS=12

# Train the classifiers
python3 ml_train_arinc429.py datasets/arinc429_ml_dataset_seed1.csv
```
`Phase_I_ALL_Deliverables/review2_phase1_fixed/run_iverilog_recheck.sh` contains the full re-verification run used for review 2.

## Notes
- ARINC 429 word: 32 bits at 100 kbps, odd parity, 4-bit inter-word gap.
- The fault injector is for simulation only and does not synthesise.
- See `PROJECT_OVERVIEW.md` and `FINAL_DELIVERABLES.txt` for the test list and deliverables.
