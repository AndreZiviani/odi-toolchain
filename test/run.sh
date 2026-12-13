#!/bin/sh
# Self-test for the freestanding image and the ISA audit, run inside the
# image (make test). Builds four tiny programs and checks that the audit
# says what it must about each: clean at mips1, a trap at mips32 (mul),
# unverified at mips32r2 (seb), and refused on bltzl (the device probe). Then
# checks that a file that is not an ELF is refused, and runs the clean
# program under qemu.
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT INT TERM
CC=mips-linux-gnu-gcc
F="-mabi=32 -EB -msoft-float -G0 -fno-pic -mno-abicalls -ffreestanding -fno-builtin -fno-stack-protector -Os"
L="-nostdlib -nostartfiles -static -Wl,-e,_start -Wl,--build-id=none"
# shellcheck disable=SC2086 # F and L are deliberate word lists
{
	$CC -march=mips1    $F $L -o "$out/ok"  start.S ok.c
	$CC -march=mips32   $F $L -o "$out/mul" start.S mul.c
	$CC -march=mips32r2 $F $L -o "$out/seb" start.S seb.c
	# bltzl decodes but misexecutes on the device (isa/probes/bltzl.S), so
	# the gate must refuse it from both sides.
	$CC -march=mips2    $F $L -o "$out/bltzl" ../isa/probes/bltzl.S
}
fail=0
expect() {
	want=$1; shift
	set +e; "$@" >"$out/log" 2>&1; got=$?; set -e
	if [ "$got" = "$want" ]; then
		echo "ok    exit $got: $*"
	else
		echo "FAIL  exit $got, want $want: $*"; sed 's/^/      /' "$out/log"; fail=1
	fi
}
expect 0 isa-audit     "$out/ok"
expect 0 isa-allowlist "$out/ok"
expect 1 isa-audit     "$out/mul"
expect 1 isa-allowlist "$out/mul"
expect 0 isa-audit     "$out/seb"
expect 2 isa-allowlist "$out/seb"
expect 1 isa-audit     "$out/bltzl"
expect 1 isa-allowlist "$out/bltzl"
expect 1 isa-audit     run.sh
expect 0 qemu-mips-static "$out/ok"

# The library audit (uclibc/audit-libs.sh) against a throwaway PREFIX whose
# objdump is the Debian one, and one static library per instruction. Each
# object is assembled at -march=mips2, as the uClibc objects are: objdump
# then decodes mul, clz and clo as .word unless the audit passes -m mips:isa32.
# The list is every mnemonic the deny list of isa-audit names.
prefix=$out/prefix
lib=$prefix/mips-linux-uclibc/sysroot/usr/lib
mkdir -p "$prefix/bin" "$lib"
ln -s "$(command -v mips-linux-gnu-objdump)" "$prefix/bin/mips-linux-uclibc-objdump"
asm() {	# asm <name> <instruction>: a library of one object holding it
	printf '\t.set noreorder\n\t.set mips32\n\t.text\nf:\t%s\n\tnop\n1:\tjr $31\n\tnop\n' "$2" >"$out/$1.S"
	$CC -march=mips2 -c "$out/$1.S" -o "$out/$1.o"
	rm -f "$lib/lib$1.a"
	mips-linux-gnu-ar rc "$lib/lib$1.a" "$out/$1.o"
}
audit_libs() { # the arguments only name the case in the log
	PREFIX=$prefix bash ../uclibc/audit-libs.sh; }
for insn in 'mul $2,$3,$4' 'clz $2,$3' 'clo $2,$3' 'teq $2,$3' 'tne $2,$3' \
	'tge $2,$3' 'tgeu $2,$3' 'tlt $2,$3' 'tltu $2,$3' 'teqi $2,1' \
	'tnei $2,1' 'tgei $2,1' 'tgeiu $2,1' 'tlti $2,1' 'tltiu $2,1' \
	'beql $2,$3,1f' 'bnel $2,$3,1f' 'beqzl $2,1f' 'bnezl $2,1f' 'bltzl $2,1f'; do
	name=${insn%% *}
	asm "$name" "$insn"
	expect 1 audit_libs "$insn"
	rm -f "$lib/lib$name.a"
done
asm clean 'addu $2,$3,$4'
expect 0 audit_libs
rm -f "$lib/libclean.a"
# hardcfr.o is excused by name: its teq is a trap that is never linked in.
asm hardcfr 'teq $0,$0'
expect 0 audit_libs
[ "$fail" = 0 ] && echo "selftest: all passed"
exit $fail
