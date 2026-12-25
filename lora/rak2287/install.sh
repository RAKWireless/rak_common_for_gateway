#!/bin/bash

# Stop on the first sign of trouble
set -e

if [ $UID != 0 ]; then
    echo "ERROR: Operation not permitted. Forgot sudo?"
    exit 1
fi

SCRIPT_DIR=$(pwd)

# Request gateway configuration data
# There are two ways to do it, manually specify everything
# or rely on the gateway EUI and retrieve settings files from remote (recommended)
echo "Gateway configuration:"

# Install LoRaWAN packet forwarder repositories
INSTALL_DIR="./"
if [ ! -d "$INSTALL_DIR" ]; then mkdir $INSTALL_DIR; fi
pushd $INSTALL_DIR

# Build LoRa gateway app

git clone -b V2.0.1 https://github.com/Lora-net/sx1302_hal.git 

sleep 1

pushd sx1302_hal
make clean
cp ../loragw_stts751.c libloragw/src/ -f
cp ../loragw_gps.c libloragw/src/ -f
cp ../loragw_hal.c libloragw/src/ -f
cp ../test_loragw_gps_uart.c libloragw/tst/test_loragw_gps.c -f
cp ../test_loragw_gps_i2c.c libloragw/tst/ -f
cp ../Makefile libloragw/ -f

#mkdir -p packet_forwarder/lora_pkt_fwd/
#cp ../reset_lgw.sh packet_forwarder/lora_pkt_fwd/reset_lgw.sh -f

cp ../lora_pkt_fwd.c packet_forwarder/src/
make
rm packet_forwarder/lora_pkt_fwd/obj/* -f
popd

if [ -d $INSTALL_DIR/packet_forwarder ]; then
    rm -rf $INSTALL_DIR/packet_forwarder/
fi
cp $INSTALL_DIR/sx1302_hal/packet_forwarder $INSTALL_DIR/ -rf
cp $INSTALL_DIR/sx1302_hal/libloragw $INSTALL_DIR/lora_gateway -rf
if [ -f $SCRIPT_DIR/../../lte/lte_test ]; then
	cp $SCRIPT_DIR/../../lte/lte_test $INSTALL_DIR/lora_gateway/
	cp $SCRIPT_DIR/reset_lgw.sh $INSTALL_DIR/lora_gateway/
fi
mv $INSTALL_DIR/packet_forwarder/lora_pkt_fwd $INSTALL_DIR/packet_forwarder/lora_pkt_fwd_bak
mkdir -p $INSTALL_DIR/packet_forwarder/lora_pkt_fwd
mv $INSTALL_DIR/packet_forwarder/lora_pkt_fwd_bak $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/lora_pkt_fwd

if [ -d global_conf ]; then
	cp global_conf $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/ -rf
	cp global_conf/global_conf.eu_863_870.json $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/global_conf.json
	sed -i "s/^.*server_address.*$/\t\"server_address\": \"127.0.0.1\",/" $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/global_conf.json
	gps_tty_path=$(sed -rn "s/.*gps_tty_path\":.*\"(.*)\",/\1/p" $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/global_conf.json)
	if [ ! -f $gps_tty_path ]; then
		# make sure this array ends with "MISSING"
		possible_devices=("/dev/ttyAMA0" "/dev/serial0" "MISSING")
		for device in "${possible_devices[@]}"; do
			if [ -f $device ]; then
				# if the device exists, update global_conf and break out of our loop
				sed -i "s|$gps_tty_path|${device}|g" $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/global_conf.json
				break
			fi
		done
		if [ $device -eq "MISSING" ]; then
			# warn the user, we couldn't work it out
			echo "WARNING: could not determine the gps device to use."
			echo "You will need to determine it yourself, and edit \"gps_tty_path\" in $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/global_conf.json"
		fi

	fi
fi

cp reset_lgw.sh $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/reset_lgw.sh
rm -f $INSTALL_DIR/packet_forwarder/lora_pkt_fwd/local_conf.json
