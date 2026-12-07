#!/bin/bash
# Batch runner for riscv-formal serv_local checks — 2 concurrent sby jobs
# (system RAM is tight; each bitwuzla job peaks ~0.5-1 GB)
cd "$(dirname "$0")" || exit 1
mkdir -p _batch
CHECKS=(
  # consistency / control checks first (fast signal)
  unique_ch0 causal_ch0 pc_fwd_ch0 pc_bwd_ch0
  # instruction checks (ISA correctness)
  insn_add_ch0 insn_addi_ch0 insn_and_ch0 insn_andi_ch0 insn_auipc_ch0
  insn_beq_ch0 insn_bge_ch0 insn_bgeu_ch0 insn_blt_ch0 insn_bltu_ch0
  insn_bne_ch0 insn_jal_ch0 insn_jalr_ch0 insn_lb_ch0 insn_lbu_ch0
  insn_lh_ch0 insn_lhu_ch0 insn_lui_ch0 insn_lw_ch0 insn_or_ch0 insn_ori_ch0
  insn_sb_ch0 insn_sh_ch0 insn_sll_ch0 insn_slli_ch0 insn_slt_ch0 insn_slti_ch0
  insn_sltiu_ch0 insn_sltu_ch0 insn_sra_ch0 insn_srai_ch0 insn_srl_ch0
  insn_srli_ch0 insn_sub_ch0 insn_sw_ch0 insn_xor_ch0 insn_xori_ch0
  # expensive last
  liveness_ch0
)
run_one() {
  local chk=$1
  sby -f "$chk.sby" > "_batch/${chk}_run.log" 2>&1
  local st
  st=$(grep -E "^SBY .*DONE" "_batch/${chk}_run.log" | tail -1)
  echo "$chk => ${st:-NO-STATUS}"
}
export -f run_one
export CHECKS
printf '%s\n' "${CHECKS[@]}" | xargs -P 2 -I {} bash -c 'run_one "$@"' _ {}
echo "BATCH-DONE"