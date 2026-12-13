# Changelog

Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
adapted for this repository's independently versioned image tracks
(`uclibc-vN`, `freestanding-vN`, `qemu-malta-vN`). Each section is named
after the tag that published it and is dated by the day its publish run
started (the tag objects of the first four, v1 and v2 of both tracks, carry
the later date 2026-09-26); the sections are newest first by date, with the
tracks interleaved, and the track is the prefix of the section name.

## Unreleased

### Changed
- uclibc: `uclibc/audit-libs.sh`, the library audit of the image build, now
  disassembles with `-m mips:isa32`, as `isa/isa-audit` always did. The
  library objects are flagged mips2, and at that level objdump prints the
  SPECIAL2 encodings as `.word`, so `mul`, `clz` and `clo` in a library were
  counted as zero. It also reads its deny list from `isa-audit --print-deny`
  instead of keeping a shorter copy (it lacked `clo`, `tne`, `tge*`, `tlt*`
  and the `t*i` forms), so the two audits cannot disagree again. `isa-audit`
  no longer picks the allow-list mode from the name it was called by (dead:
  `isa-allowlist` passes `--allowlist`), and its header no longer says it
  does. `make test` builds one library per
  denied instruction and checks the library audit refuses each, and that the
  excused `hardcfr.o` still passes. Run against the real libraries of
  `uclibc-v4` (20 archives, its binutils 2.47 objdump): no hit, as with the
  old audit; the one instruction the old decode printed as `.word` there is
  `jr.hb` in libgcc.a `__speculation_barrier`, which is not on the deny list.
  The next uclibc build runs it too. No image change until then.
- docs: README says the digest of a tag published before `freestanding-v4`
  is in the summary of its `publish` job; the `manifest` job exists only
  since the workflow change that published `freestanding-v4`.
- comments only, no change to what is built: `qemu-kernel-malta/build.sh`
  no longer says its kernel tarball is the pin odi-oss `kernel/618/fetch.sh`
  uses (odi-oss now pins 6.18.67; this image and the uclibc headers stay on
  6.18.53). `test/run.sh` says it builds four programs, not three, and also
  checks that a non-ELF file is refused. The adjtimex patch and
  `uclibc/build.sh` now say the Linux 6.18.53 headers this image installs
  define `__NR_clock_adjtime` (o32 syscall 341 in its syscall table), where
  they hedged that 6.18 might have dropped it.
- comments only, no change to what is built: `uclibc/build.sh` no longer
  says all three target flags are baked into gcc (only `-march=mips2` is) and
  says the adjtimex patch covers a branch that headers defining
  `__NR_clock_adjtime` do not compile; the header of that patch says the same instead of
  "this device runs 2.6.30.9"; `isa/isa-audit` says `isa-allowlist` is a
  wrapper, not the same script.
- docs: README, AGENTS.md and this file brought in line with the code. The
  README `Versions` table gains `freestanding-v3`, `freestanding-v4` and
  `uclibc-v4` (digests read from the registry), the digest now comes from
  the `manifest` job summary, the build time is "about an hour" in both
  places, the release example uses `<N>`, and the claim that every row builds
  identical binaries is limited to v1 and v2 (`uclibc-v3` changed libc).
  AGENTS.md says three images, lists the qemu kernel target, tag and
  workflow input, and no longer says the target flags are baked into gcc:
  only `-march=mips2` is (`--with-arch`), the other two reach the libraries
  through `CFLAGS_FOR_TARGET`. The freestanding-v4 section is dated by the run
  that published it (2026-11-09; the first run, on 2026-11-05, was cancelled
  after hanging). No image change.
- ci: a tag now builds each architecture on a runner of that architecture
  (`ubuntu-24.04-arm` for arm64) and joins them under the version tag in a
  `manifest` job, instead of building arm64 under QEMU on the amd64 runner.
  The freestanding-v4 publish hung in its first arm64 RUN step for 5.5 h,
  twice, on the ubuntu-26.04 runner image (v3 built the same steps in about
  a minute on ubuntu-24.04), and nothing was pushed. The job summary still
  prints the digest to pin, now the digest of the multi-architecture index.
  Pull requests and pushes to main also build the freestanding image on an
  arm64 runner (`check-arm64`), so an arm64 break shows before a tag. No
  image change.
- ci: the `check` job now stops after 30 minutes. A good run takes a few
  minutes; on 2026-11-05, with snapshot.debian.org's origin down, apt waited
  in it for hours, and only GitHub's 6 h default would have ended it. No
  image change.
- `qemu-kernel-malta/config.fragment` now pins `CONFIG_SHMEM`,
  `CONFIG_TMPFS_POSIX_ACL`, `CONFIG_MTD` and `CONFIG_JFFS2_FS` explicitly
  alongside the `CONFIG_TMPFS` already there, mirroring the filesystem/mm
  symbols odi-oss's own `rootfs/skeleton/etc/fstab` depends on
  (`kernel/618/config`, odi-oss), instead of leaving them to whatever
  `malta_defconfig` happens to default to. Prompted by odi-oss v1.0.2
  through v1.0.4-rc1 shipping a flashable kernel with neither
  `CONFIG_SHMEM` nor `CONFIG_TMPFS` while this image had `CONFIG_TMPFS` on
  the whole time -- `test-qemu` never had a chance to catch the mismatch.
  **No image rebuild or new tag**: a built `.config` diffed byte-for-byte
  identical before and after (every symbol added was already selected by
  `malta_defconfig`'s own defaults), so `qemu-malta-v1` still stands and
  odi-oss's digest pin is unchanged. The value of this change is
  documentary -- an explicit line here is not left to an implicit default
  drifting out from under it unnoticed a second time.

## freestanding-v4 (2026-11-09)

### Added
- freestanding: `strace` (6.1-0.1, from the same snapshot as the rest), for
  odi-oss's `make test-rcs`, which traced rcS with an `strace` it installed
  with `apt-get` inside this image on every run. snapshot.debian.org
  answering 503/504 failed that step (and, before odi-oss bounded the
  install, hung test-qemu for 42 minutes). With it in the image the test
  downloads nothing at run time.

## uclibc-v4 (2026-10-21)

### Changed
- `bltzl` is off the ISA allow list and on the deny list of `isa-audit` and
  `isa-allowlist`, and `uclibc/audit-libs.sh` refuses it. It was listed as
  confirmed to run, from a probe that could only see SIGILL. A probe that
  checks the two things a branch-likely must do (new `isa/probes/bltzl.S`)
  shows the instruction decoding but misexecuting on the RLX5281: with both a
  negative and a non-negative operand the delay slot runs and control falls
  through (`slot=1 fell=1`), and another open implementation measured the
  same. Nothing shipped contains it (`-mno-branch-likely`, mips1 freestanding),
  so this only closes the gap where hand-written assembler in a libc or libgcc
  could have passed the gate. `test/run.sh` now asserts the refusal. The other
  branch-likely forms were never executed and stay unverified (exit 2 from
  `isa-allowlist`). README, `flags.mk` and the build comments are corrected.

- README: the uclibc-v3 digest is filled in.

## freestanding-v3 (2026-10-21)

### Changed
- `bltzl` is off the ISA allow list and on the deny list of `isa-audit` and
  `isa-allowlist` (both installed in this image). It was listed as confirmed
  to run, from a probe that could only see SIGILL; a probe that checks the
  delay slot and the branch (`isa/probes/bltzl.S`) shows it misexecuting on
  the RLX5281 with both operand signs (`slot=1 fell=1`). Same entry as
  uclibc-v4; the compiler itself is unchanged.

## uclibc-v3 (2026-10-13)

### Fixed
- uclibc: `syslog()` reconnects when the syslogd socket refuses
  (`ECONNREFUSED`, `ENOTCONN`), not only on `ECONNRESET`
  (`patches/uclibc-ng/0002-syslog-reconnect-on-econnrefused.patch`). A
  connected datagram socket reports `ECONNREFUSED` after syslogd restarts,
  so every program logging through libc lost its first line after each
  restart (busybox klogd on the ODI stick dropped the first kernel line).
  One retry per message. Changes libc code generation: needs a new
  `uclibc-v<N>` and a rebuild check in the consumers. Checked: an odi-oss
  rebuild differs only in dropbear (busybox masked by its build stamp), and
  on a stick klogd keeps the first kernel line after a syslogd restart.

### Changed
- ci: the qemu-kernel-malta boot check no longer downloads busybox.
- README: the qemu-malta-v1 digest is filled in.
- AGENTS.md has a release checklist: every change since the last tag has an
  entry, no merge debris, `Unreleased` moved into the tag section, and the
  published notes checked.

## qemu-malta-v1 (2026-09-27)

### Added
- First release: a STOCK mainline linux-6.18.53 for QEMU `-M malta`,
  `malta_defconfig` + `qemu-kernel-malta/config.fragment` (initramfs,
  devtmpfs/tmpfs, pcnet32/virtio-net, big-endian to match odi-oss's own
  rootfs binaries -- malta_defconfig defaults to little-endian, which
  would refuse to exec the first big-endian ELF), built with the same
  `gcc-mips-linux-gnu` cross toolchain as `odi-toolchain-freestanding`.
  Published stage is just `vmlinux` and the `.config` that produced it --
  no odi-oss kernel code, no odi_* driver, nothing Lexra-specific.
- Built for odi-oss's qemu full-system test harness (`make test-qemu`,
  odi-oss `docs/HACKING.md`): odi-oss boots its own rootfs unmodified on
  top of this kernel, standing in for the RTL9602C board qemu cannot
  emulate.
- Boot-tested locally: odi-oss's own prebuilt big-endian busybox as
  `rdinit`, `qemu-system-mips -M malta -m 64M`, reaches a shell and prints
  `/proc/cpuinfo` (MIPS 24Kc, the qemu malta CPU model) before a clean
  `poweroff`.

## uclibc-v2 (2026-09-25)

Pinned digest: `sha256:5305427b3e87eb2e3f2416778e68cbbb46c3f8b3dfb1317b52eedad803115910`

### Changed
- Minimal published stage: the compiler is now built in a stage that is
  never published; the final stage is `bookworm-slim` with only the host
  tools a kernel/package build calls, the runtime halves of the
  gmp/mpfr/mpc/isl `-dev` packages, and `/opt/oss` with its host programs
  stripped (`cc1`, `lto1`, `lto-dump` were 300 MB each with debug info).
  Target libraries and crt objects are untouched, so nothing linked into a
  binary changes -- confirmed byte-for-byte identical rebuilds against v1.
- `uclibc/build.sh` now sends each configure/make step to a log file and
  prints only a failing tail, since v1 clipped the CI log at the 2 MiB
  BuildKit limit before the library audit result printed.
- On a local amd64 build, the image goes from 749 MB to 196 MB compressed.

## uclibc-v1 (2026-09-25)

Pinned digest: `sha256:804c8b4b30d61c93663a6bf3986c075680bb1894d81a95d0fff4738ef4472ed1`

### Added
- First release: binutils 2.47 with the Lexra opcodes, gcc 16.2.0,
  uClibc-ng 1.0.59 at `/opt/oss`, with Linux 6.18.53 UAPI headers from a
  pinned kernel.org tarball. Moved from odi-oss `toolchain/`
  (`build-oss-toolchain.sh`, `Dockerfile.oss`, `audit-toolchain.sh` and the
  patches), unchanged in what it builds; the target-library audit now runs
  inside the image build and fails it on a trapping instruction.
- `isa/isa-audit` and `isa/isa-allowlist`, merging the odi-oss deny/allow
  lists with the floating-point check from the sfp-exporter census,
  installed in the image.
- Every source pinned by URL and SHA-256, the base image by digest, apt by
  snapshot.debian.org timestamp, and code-generating Debian packages by
  version.

## freestanding-v2 (2026-09-25)

Pinned digest: `sha256:a0342d9662553d725b29be891d5647393f76768c7cf3decb34b4f4bb2e0de611`

### Changed
- Minimal published stage: `qemu-mips-static` alone instead of the 370 MB
  `qemu-user-static` package, `python3-minimal` for the odi-ui smoke test,
  and no `xxd` or full python, none of which anything runs in the
  container.
- On a local amd64 build, the image goes from 184 MB to 89 MB compressed.
  Same compiler as v1; an odi-oss image built with it is identical file
  for file to one built with v1, and odi-sfp-exporter v1.0.3 and odi-ui
  v1.0.4 still rebuild byte-for-byte to their releases.

## freestanding-v1 (2026-09-25)

Pinned digest: `sha256:e1e6ae4da43a9246347b39a50241a2eca953e383e7c5624492d82c034ec90686`

### Added
- First release: Debian bookworm `gcc-mips-linux-gnu`, binutils and
  `qemu-user-static`, one Dockerfile replacing three near-identical ones
  (odi-oss `src/diag/Dockerfile`, sfp-exporter and odi-ui).
- `flags.mk` records the two ISA baselines and why they differ: `mips1`
  for freestanding code, which must run on the stock OEM image too, and
  `mips2` with the `teq`/branch-likely suppressions for uClibc-ng, which
  needs `ll`/`sc`.
- CI (`.github/workflows/ci.yml`) lints and self-tests on every push, and
  a `uclibc-v*` or `freestanding-v*` tag publishes to ghcr.io.
