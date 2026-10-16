# Canonical ASCON IP delivery manifest.
# ascon_top.v owns its private `include hierarchy; do not recursively add
# every flat src/*.v file to the same compilation, or test sources may be
# selected as additional tops.
../ascon_top.v
