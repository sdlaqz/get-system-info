#!/bin/bash
if [[ $UID != 0 ]]
then
	echo "Please run it with the root user"
	exit;
fi
#初始化变量
deviceUid="null"
deviceName="null"
deviceType="AIO"
deviceCompany="null"
deviceModel="null"
macAddress="null"
processor="Loongson-3B6000M"
cores="4"
ram="3"
diskTotal="109"
operatingVersion="5.4.18-148-generic"
operatingSystem="kylin"
systemArchitecture="loongarch64"

cpuUsage="0.00"
memUsage="0.00"
diskUsage="0.00"
deviceHeat="40.0°C"
netCard="0"

#设备ID 设备SN号
deviceUid=$(dmidecode -t 1 |grep "Serial Number:" |awk -F':' '{print $2}' |sed "s/^[[:space:]]*//")
#设备名称 主机名hostName
deviceName=$(hostname)
#设备类型（一体机/瘦终端定制化版本统一上传AIO）
deviceType="AIO"
#设备厂商 （ZTE/H3C）
deviceCompany=$(dmidecode -t 1 |grep "Manufacturer:" |awk -F':' '{print $2}' |sed "s/^[[:space:]]*//")
#设备型号（D321）
deviceModel=$(dmidecode -t 1 |grep "Product Name:" |awk -F':' '{print $2}' |sed "s/^[[:space:]]*//")
#设备mac地址（如存在多个网卡，需提供选择网卡入口）
if test -s "/etc/.iface"; then
	mac=$(cat /etc/.iface |head -1)
else
	net_num=$(ls /sys/class/net/ |grep -v 'lo' |grep -v 'dummy0' |grep -v 'ip6tnl0' |wc -l)
	if [[ "$net_num" -gt 1 ]]; then
		PS3="Please select the network card to reported: "
		#select mac in `cat test |grep -v 'lo' |grep -v 'dummy0' |grep -v 'ip6tnl0'`
		select mac in `ls /sys/class/net/ |grep -v 'lo' |grep -v 'dummy0' |grep -v 'ip6tnl0'`
		do
			if [[ ! "$REPLY" =~ ^[0-9]+$ ]]; then
				echo $REPLY "is not num"
				continue
			fi
			if [[ "$REPLY" -lt 1 ]] || [[ "$REPLY" -gt "$net_num" ]]; then
				echo "$REPLY" "is out of range"
				continue
			fi
			#	echo $mac
			break
		done
	elif [[ "$net_num" -eq 1 ]];then
		mac=`ls /sys/class/net/ |grep -v 'lo' |grep -v 'dummy0' |grep -v 'ip6tnl0'`
	fi
	echo "$mac" >/etc/.iface
	chattr +i /etc/.iface
fi
iface=$mac
if [[ ! -z "$iface" ]]; then
	macAddress=$(cat /sys/class/net/$iface/address)
	mac_flag=1
else
	current_time=$(LANG=C date '+%b %d %H:%M:%S')
	echo "generate-upload-data " $current_time "network not found!!!" >>/var/log/get-system-info
	mac_flag=0
fi

#处理器
processor=$(lscpu |grep "Model name:" |awk -F':' '{print $2}' |sed 's/^[[:space:]]*//')
#处理器核数
cores=$(lscpu |grep "^CPU(s):" |awk -F':' '{print $2}' |sed 's/^[[:space:]]*//')
#总内存
ram_temp=$(free -g |grep "Mem:")
if [[ -z "$ram_temp" ]]; then
	ram_temp=$(free -g |grep "内存")
fi
ram=$(echo $ram_temp |awk '{print $2}')
#磁盘总空间
disk_total=0
disk_used=0
while read output
do
	disk_total_temp=$(echo $output |awk '{print $2}')
	disk_total=$(expr $disk_total + $disk_total_temp)
	disk_used_temp=$(echo $output |awk '{print $3}')
	disk_used=$(expr $disk_used + $disk_used_temp)
	#usage=$(echo $output |awk '{print $5}' |sed 's/%//g')
	#partition=$(echo $output |awk '{print $1}')
	#echo "usage:" $usage
done <<<"$(df -k -x tmpfs -x devtmpfs |grep -v "udev"|awk 'NR>1')"
diskTotal=$(echo "scale=0; $disk_total / 1024 / 1024" |bc)
#操作系统版本号（内核版本号）
operatingVersion=$(uname -r)
#操作系统类型（UOS/KYLINOS）
operatingSystem=$(cat /etc/os-release |grep "^ID=" |awk -F'=' '{print $2}')
#系统架构（x86_64,aarch64,loongarch64）
systemArchitecture=$(lscpu |grep "Architecture:" |awk -F':' '{print $2}' |sed 's/^[[:space:]]*//')

#CPU使用率
cpu_info=$(top -bn1 |grep "Cpu" |head -1)
cpu_user=$(echo $cpu_info | awk '{print $2}' |sed 's/%us,//')
cpu_sys=$(echo $cpu_info | awk '{print $4}' |sed 's/%sy,//')
cpuUsage=$(echo "$cpu_user + $cpu_sys" | bc)
#cpuUsage=$(expr $cpu_user + $cpu_sys)
#内存使用率
mem_info=$(free -g |grep "Mem:")
if [[ -z "$mem_info" ]]; then
	mem_info=$(free -g |grep "内存")
fi
mem_total=$(echo "$mem_info" |awk '{print $2}')
mem_used=$(echo "$mem_info" |awk '{print $3}')
memUsage=$(echo "scale=2; $mem_used /$mem_total * 100" |bc)
#echo "meme_total:" $mem_total
#echo "meme_used:" $mem_used
#磁盘使用率
diskUsage=$(echo "scale=2; $disk_used / $disk_total" |bc)
if [[ $diskUsage == .* ]]; then
	diskUsage="0$diskUsage"
fi
#设备温度（CPU温度为准）
deviceHeat=$(sensors |grep "Temperature:" |awk -F":" '{print $2}' |sed "s/^[[:space:]]*//" |sed "s/+*//")
#deviceHeat=$(sensors |grep "Temperature:" |awk -F":" '{print $2}' |sed "s/^[[:space:]]*//" |sed "s/+*//"|sed "s/°C*//")
#网卡流量（单位MB，每个上报周期时间内的）
if [[ "$mac_flag" -eq 1 ]];then
	if [[ ! -d "/usr/share/get-system-info/" ]]; then
		mkdir -p /usr/share/get-system-info/
	fi
	RX_start=0
	TX_start=0
	read RX_end TX_end <<< $(cat /proc/net/dev |grep $iface |awk '{print $2, $10}')
	if [[ -f "/usr/share/get-system-info/.netcard" ]]; then
		read RX_start TX_start <<< $(cat /usr/share/get-system-info/.netcard |awk '{print $1, $2}')
		chattr -i /usr/share/get-system-info/.netcard
		echo $RX_end $TX_end >/usr/share/get-system-info/.netcard 
		chattr +i /usr/share/get-system-info/.netcard
		if [[ -f "/usr/share/get-system-info/.statistics" ]]; then
			read RX_last TX_last <<< $(cat /usr/share/get-system-info/.statistics |awk '{print $1, $2}')
			rm /usr/share/get-system-info/.statistics
			RX_end=$(echo "$RX_end + $RX_last" |bc)
			TX_end=$(echo "$TX_end + $TX_last" |bc)
		fi
		RX_temp=$(echo "$RX_end - $RX_start" |bc)
		TX_temp=$(echo "$TX_end - $TX_start" |bc)
		if [[ "$RX_temp" -lt 0 ]] || [[ "$TX_temp" -lt 0 ]]; then
			RX_temp=0
			TX_temp=0
		fi
		RX=$(echo "scale=2; $RX_temp / 1024 / 1024" |bc)
		TX=$(echo "scale=2; $TX_temp / 1024 / 1024" |bc)
		netCard=$(echo "$RX + $TX" | bc)
		if [[ $netCard == .* ]]; then
			netCard="0$netCard"
		fi

		if [[ -z "$netCard" ]]; then
			netCard=0
		fi
	else
		echo $RX_end $TX_end >/usr/share/get-system-info/.netcard 
		chattr +i /usr/share/get-system-info/.netcard
		netCard=0
	fi
else
	netCard=0
fi

cat >/etc/deviceinfo.json << EOF
{
deviceUid:${deviceUid},
deviceName:${deviceName},
deviceType:${deviceType},
deviceCompany:${deviceCompany},
deviceModel:${deviceModel},
macAddress:${macAddress},
processor:${processor},
cores:${cores},
ram:${ram},
diskTotal:${diskTotal},
operatingVersion:${operatingVersion},
operatingSystem:${operatingSystem},
systemArchitecture:${systemArchitecture}
}
EOF

cat >/etc/deviceproformance.json << EOF
{
cpuUsage: ${cpuUsage}
memUsage: ${memUsage}
diskUsage: ${diskUsage}
deviceHeat: ${deviceHeat}
netCard: ${netCard}MB
}
EOF
