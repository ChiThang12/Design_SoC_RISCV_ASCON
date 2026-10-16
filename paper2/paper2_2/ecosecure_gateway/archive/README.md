# Legacy Source Policy

The original `src/`, `fpga/`, and simulation trees are retained while the new
canonical build is validated on PYNQ-Z2. After the final tree produces a
bitstream, passes board KAT, and has a reproducible regression, unused copies
may be moved here or deleted in a separate reviewed change.
