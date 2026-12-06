#!/bin/sh
# build_diag.sh <program-name>
#
# Builds a diagnostic bitstream <name>.bin that boots memory/<name>.s
# (already assembled to memory/<name>{0,1,2,3}.txt) instead of the real
# program, without touching fpga_top.bin. See memory/diag.s for the idea.
set -e
name="$1"
[ -n "$name" ] || { echo "usage: $0 <program-name>" >&2; exit 1; }

wrapper="_${name}_top.sv"
cat > "$wrapper" <<EOF
\`default_nettype none
\`include "top.sv"
module fpga_top (
    input  logic clk,
    output logic LED, RGB_R, RGB_G, RGB_B
);
    logic [4:0] s_u; logic mw_u; logic [31:0] pc_u, ir_u;
    top #(.IMEM_INIT_FILE_PREFIX("memory/${name}")) top_inst (
        .clk(clk), .LED(LED), .RGB_R(RGB_R), .RGB_G(RGB_G), .RGB_B(RGB_B),
        .state(s_u), .mem_write_out(mw_u), .pc_out(pc_u), .instr_out(ir_u)
    );
endmodule
EOF

yosys -p "synth_ice40 -top fpga_top -json ${name}.json" "$wrapper" > "${name}_build.log" 2>&1
nextpnr-ice40 --up5k --package sg48 --json "${name}.json" --pcf iceBlinkPico.pcf \
    --asc "${name}.asc" >> "${name}_build.log" 2>&1
icepack "${name}.asc" "${name}.bin" >> "${name}_build.log" 2>&1
rm -f "$wrapper"
grep -E "Max frequency" "${name}_build.log" | tail -1
echo "built ${name}.bin"
