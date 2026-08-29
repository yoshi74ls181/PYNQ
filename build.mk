# Copyright (C) 2022 Xilinx, Inc
# SPDX-License-Identifier: BSD-3-Clause

# Builds final pynq source distribution with overlays and BSPs included

VERSION := 3.0.0
SDIST := dist/pynq-$(VERSION).tar.gz

# Trimmed to the minimum needed to produce the sdist.
#
# ZCU104 removed: its part xczu7ev-ffvc1156-2-i is a Zynq UltraScale+ MPSoC
#   device. A Vivado install covering only Zynq-7000 + UltraScale+ RFSoC makes
#   Vitis HLS abort with "Part 'xczu7ev-ffvc1156-2-i' is not installed" while
#   building color_convert. Restore this line (and install MPSoC device support)
#   if you need a ZCU104 overlay.
# Pynq-Z1 removed: referenced ONLY here -- nothing else in this file depends on
#   it, so building it is pure wasted Vivado time for a non-Z1 target.
# Pynq-Z2 KEPT: not for its bitstream, but because $(LOGICTOOLS_BSP) and
#   $(BASE_BSP) below consume its logictools.xsa and base.xsa to compile the
#   MicroBlaze BSPs that ship inside the pynq package. Removing it breaks those.
#
# setup.py gates board data on len(glob("*.bit")) > 0, so omitted boards are
# skipped cleanly rather than erroring.
BITS := boards/Pynq-Z2/logictools/logictools.bit \
	boards/Pynq-Z2/base/base.bit 

LOGICTOOLS_BSP := pynq/lib/logictools/bsp_lcp_ar_mb/lscript.ld
BASE_BSP := pynq/lib/rpi/bsp_iop_rpi/lscript.ld


all: gitsubmodule $(BITS) $(BASE_BSP) $(LOGICTOOLS_BSP) $(SDIST)
	echo "Build completed: $(SDIST)"

gitsubmodule:
	git submodule update

%.bit: %.tcl 
	cd $(dir $@) ; make clean all

$(LOGICTOOLS_BSP): 
	cd boards/sw_repo ; make clean ; make XSA=../Pynq-Z2/logictools/logictools.xsa
	rm -rf boards/sw_repo/*/*/*/*/*/code
	rm -rf boards/sw_repo/*/*/*/*/*/libsrc

	cp -rf boards/sw_repo/bsp_lcp_ar_mb/lcp_ar_mb/standalone_domain/bsp pynq/lib/logictools/bsp_lcp_ar_mb

	cd pynq/lib/logictools && make && make clean
	cd boards/sw_repo && make clean

$(BASE_BSP):
	cd boards/sw_repo ; make clean ; make XSA=../Pynq-Z2/base/base.xsa
	rm -rf boards/sw_repo/*/*/*/*/*/code
	rm -rf boards/sw_repo/*/*/*/*/*/libsrc

	cp -rf boards/sw_repo/bsp_iop_arduino_mb/iop_arduino_mb/standalone_domain/bsp pynq/lib/arduino/bsp_iop_arduino
	cp -rf boards/sw_repo/bsp_iop_pmoda_mb/iop_pmoda_mb/standalone_domain/bsp pynq/lib/pmod/bsp_iop_pmod
	cp -rf boards/sw_repo/bsp_iop_rpi_mb/iop_rpi_mb/standalone_domain/bsp pynq/lib/rpi/bsp_iop_rpi

	cd pynq/lib/arduino && make && make clean
	cd pynq/lib/pmod && make && make clean
	cd boards/sw_repo && make clean

$(SDIST):
	python3 setup.py sdist

clean:
	rm -rf $(BITS) pynq/lib/*/bsp_* $(SDIST)
