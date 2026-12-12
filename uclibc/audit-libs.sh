#!/usr/bin/env bash
#
# Audit the built toolchain LIBRARIES, not a test program. Runs inside the
# image build, right after uclibc/build.sh, and fails the build on a hit; it
# is also installed in the image as odi-audit-libs, to run again by hand.
#
# This is the check an earlier attempt did not have. A crosstool-NG build
# with the Lexra flags applied only to the application compile still shipped
# 64 teq in libgcc.a and 95 in libc.a -- the application was clean and the
# binary SIGILLed on hardware anyway, because the runtime library sets the ISA
# floor, not the compiler flag.
#
# So: disassemble every object in every static library the toolchain will link
# into a binary, and refuse on any instruction this core traps on.
set -euo pipefail

TARGET=mips-linux-uclibc
PREFIX=${PREFIX:-/opt/oss}
SYSROOT=$PREFIX/$TARGET/sysroot
OBJDUMP=$PREFIX/bin/$TARGET-objdump

[ -x "$OBJDUMP" ] || { echo "no toolchain at $PREFIX -- build it first" >&2; exit 1; }

# The deny list is the one the binary audit uses (isa/isa-audit
# --print-deny): measured by executing each instruction on the device, plus
# the rest of its encoding class. beqzl/bnezl are assembler aliases for
# beql/bnel against $zero: omitting them once under-reported a binary by 62
# instructions. bltzl does not trap but misexecutes (the delay slot runs and
# control falls through, taken or not), so it is refused too. It sits beside
# this script in the image (odi-audit-libs, isa-audit) and in the build stage
# (/src), and in isa/ in a checkout.
here=$(cd "$(dirname "$0")" && pwd)
ISA_AUDIT=
for c in "$here/isa-audit" "$here/../isa/isa-audit"; do
	[ -f "$c" ] && { ISA_AUDIT=$c; break; }
done
[ -n "$ISA_AUDIT" ] || { echo "no isa-audit next to $0" >&2; exit 1; }
ILLEGAL=$(sh "$ISA_AUDIT" --print-deny)
[ -n "$ILLEGAL" ] || { echo "empty deny list from $ISA_AUDIT" >&2; exit 1; }

# hardcfr.o is the GCC hardened control-flow redundancy runtime, pulled in
# only by -fharden-control-flow-redundancy, which nothing here compiles with.
# Its one `teq zero,zero` is __builtin_trap(): the MIPS trap pattern is
# `teq $0,$0` whenever ISA_HAS_COND_TRAP, which mips2 satisfies, and `break`
# at mips1. The instruction is real and illegal on this core, but it is in an
# archive member the linker never pulls in -- and the binding gate is the
# audit of LINKED binaries (isa-audit), not this one.
#
# If it ever needs to go away rather than be excused, building libgcc at
# -march=mips1 turns that pattern into `break`; mips1 code runs fine on this
# core and only uClibc-ng actually needs the mips2 ll/sc.
SKIP_MEMBERS='hardcfr[.]o'

rc=0
total=0
found=0
for lib in \
	"$SYSROOT"/usr/lib/*.a "$SYSROOT"/lib/*.a \
	"$PREFIX/lib/gcc/$TARGET"/*/libgcc.a
do
	[ -f "$lib" ] || continue
	total=$((total + 1))
	# Disassemble per member so an excused one can be dropped by name.
	# -m mips:isa32, as isa-audit does: the library objects are flagged
	# mips2, and at that level objdump decodes the SPECIAL2 encodings (mul,
	# clz, clo) as .word, so they would count as zero.
	n=$("$OBJDUMP" -d -m mips:isa32 "$lib" 2>/dev/null \
	  | awk -v skip="$SKIP_MEMBERS" -F'\t' '
		/^[^ \t].*\.o:/ { member = $0; next }
		NF>=3 {
			if (skip != "" && member ~ skip) next
			gsub(/ /,"",$3); print $3
		}' \
	  | grep -cE "$ILLEGAL" || true)
	printf '  %-40s %s\n' "$(basename "$lib")" "$n"
	if [ "$n" != 0 ]; then
		found=$((found + n))
		rc=1
	fi
done

[ "$total" = 0 ] && { echo "no libraries found to audit -- is the build finished?" >&2; exit 1; }

echo
if [ "$rc" = 0 ]; then
	echo "$total libraries, zero instructions the RLX5281 traps on."
else
	echo "REFUSING: $found trapping instructions across the target libraries." >&2
	echo "The flags did not reach them." >&2
fi
exit $rc
