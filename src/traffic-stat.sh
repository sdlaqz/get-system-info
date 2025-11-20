#!/bin/bash
if [[ -f "/etc/deviceinfo.json" ]]; then
	iface=$(cat /etc/deviceinfo.json |grep "macAddress:" |cut -d':' -f2- |sed 's/,$//')
	netcard=$(ip link show |grep -B 1 "$iface" |head -n 1 |awk '{print $2}' |cut -d':' -f1)
fi
if [[ -z "$netcard" ]];then
	netcard=$(ls /sys/class/net/ |grep -v 'lo' |grep -v 'dummy0' |grep -v 'ip6tnl0'|head -1)
fi
#netcard=$(ip link show |grep -B 1 "$iface" |head -n 1 |awk '{print $2}' |cut -d':' -f1)
#echo $iface
#echo $netcard
if [[ -z "$iface" ]] && [[ -z "$netcard" ]];then
	current_time=$(LANG=C date '+%b %d %H:%M:%S')
	echo $current_time "network not found!!!" >>/var/log/get-system-info
else
	if [[ ! -d "/usr/share/get-system-info/" ]]; then
		mkdir -p /usr/share/get-system-info/
	fi

	read RX TX <<< $(cat /proc/net/dev |grep $netcard |awk '{print $2, $10}')
	RX_last=0
	TX_last=0
	if [[ -f "/usr/share/get-system-info/.statistics" ]]; then
		read RX_last TX_last <<< $(cat /usr/share/get-system-info/.statistics |awk '{print $1, $2}')
	fi
	RX=$(echo "$RX + $RX_last" |bc)
	TX=$(echo "$TX + $TX_last" |bc)

	echo $RX $TX >/usr/share/get-system-info/.statistics
fi
